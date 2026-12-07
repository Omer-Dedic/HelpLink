import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'location_service.dart';
import 'notification_service.dart';
import 'sms_service.dart';
import 'sos_service.dart';

/// Zadaci koji moraju raditi i kada je aplikacija u pozadini:
///  * Dead man's switch (istek tajmera -> slanje lokacije)
///  * Kontinuirano SMS praćenje (svakih 5 min ako se osoba kreće)
///
/// Na Androidu ih izvršava foreground servis (radi i kada je ekran zaključan
/// i kada se aplikacija skloni iz liste nedavnih). Na iOS-u ih izvršava
/// tajmer dok je aplikacija otvorena.
class BackgroundDuties {
  static const trackingInterval = Duration(minutes: 5);
  static const minMoveMeters = 30.0;
  static const dmsWarningBefore = Duration(minutes: 5);

  static bool _busy = false;

  static Future<void> run() async {
    if (_busy) return;
    _busy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      await _checkDeadMansSwitch(prefs);
      await _checkTracking(prefs);
    } catch (e) {
      debugPrint('BackgroundDuties greška: $e');
    } finally {
      _busy = false;
    }
  }

  static Future<void> _checkDeadMansSwitch(SharedPreferences prefs) async {
    final deadline = prefs.getInt(PrefKeys.dmsDeadline) ?? 0;
    if (deadline <= 0) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final remaining = deadline - now;

    if (remaining > 0) {
      final warned = prefs.getBool(PrefKeys.dmsWarned) ?? false;
      if (!warned && remaining <= dmsWarningBefore.inMilliseconds) {
        await prefs.setBool(PrefKeys.dmsWarned, true);
        await NotificationService.showDmsWarning((remaining / 60000).ceil());
      }
      return;
    }

    // Tajmer je istekao - prvo ga gasimo da se poruka ne pošalje dvaput.
    await prefs.setInt(PrefKeys.dmsDeadline, 0);
    await prefs.setBool(PrefKeys.dmsWarned, false);
    await NotificationService.cancelDmsWarning();

    final selected = prefs.getStringList(PrefKeys.dmsPhones) ?? const <String>[];
    final targets = selected.isNotEmpty
        ? selected
        : AppSettings.readContacts(prefs).map((c) => c.phone).toList();
    if (targets.isEmpty) return;

    final point = await LocationService.getPosition(timeout: const Duration(seconds: 20));
    final sent =
        await SmsService.sendToAll(targets, SosMessages.auto(SosReason.deadMansSwitch, point));
    if (sent > 0) {
      await SosState.activate(prefs, silent: true, point: point);
      await NotificationService.showInfo(
        'Sigurnosni tajmer je istekao',
        'Lokacija je poslana odabranim kontaktima.',
      );
    } else {
      // Bez sačuvane posljednje lokacije SMS praćenje ponovo šalje za 5 min.
      await SosState.activate(prefs, silent: true);
      await NotificationService.showInfo(
        'Sigurnosni tajmer je istekao - SMS nije poslan',
        'Nema signala ili SMS dozvole. Pokušavamo ponovo za 5 min. Ako trebate pomoć, zovite 122.',
      );
    }
  }

  static Future<void> _checkTracking(SharedPreferences prefs) async {
    if (!(prefs.getBool(PrefKeys.sosActive) ?? false)) return;
    if (!(prefs.getBool(PrefKeys.smsTracking) ?? true)) return;
    if (!SmsService.supportsSilentSms) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final lastCheck = prefs.getInt(PrefKeys.sosLastCheck) ?? 0;
    if (now - lastCheck < trackingInterval.inMilliseconds) return;
    await prefs.setInt(PrefKeys.sosLastCheck, now);

    final point = await LocationService.getPosition(timeout: const Duration(seconds: 30));
    if (point == null || !point.isFresh) return;

    final lastLat = prefs.getDouble(PrefKeys.sosLastSentLat);
    final lastLng = prefs.getDouble(PrefKeys.sosLastSentLng);
    if (lastLat != null && lastLng != null) {
      final moved = LocationService.distance(lastLat, lastLng, point.lat, point.lng);
      if (moved < minMoveMeters) return; // osoba miruje - ne šaljemo istu lokaciju
    }

    final phones = AppSettings.readContacts(prefs).map((c) => c.phone).toList();
    if (phones.isEmpty) return;
    final n = (prefs.getInt(PrefKeys.sosUpdateCount) ?? 0) + 1;
    final sent = await SmsService.sendToAll(phones, SosMessages.tracking(point, n));
    if (sent > 0) {
      await prefs.setInt(PrefKeys.sosUpdateCount, n);
      await prefs.setDouble(PrefKeys.sosLastSentLat, point.lat);
      await prefs.setDouble(PrefKeys.sosLastSentLng, point.lng);
    }
  }
}

// ---------------------------------------------------------------------------
// Android foreground servis
// ---------------------------------------------------------------------------

@pragma('vm:entry-point')
void helpLinkServiceCallback() {
  FlutterForegroundTask.setTaskHandler(HelpLinkTaskHandler());
}

class HelpLinkTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    await BackgroundDuties.run();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    BackgroundDuties.run();
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

class BackgroundServiceManager {
  static Timer? _fallbackTimer;

  static void init() {
    if (Platform.isAndroid) {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'helplink_protection',
          channelName: 'Zaštita u pozadini',
          channelDescription: 'Omogućava rad zaštitnih funkcija dok je ekran zaključan.',
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
          showNotification: false,
          playSound: false,
        ),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(20000),
          allowWakeLock: true,
          allowWifiLock: false,
        ),
      );
    }

    // Rezervni tajmer u glavnom izolatu: na iOS-u uvijek, na Androidu samo
    // kada foreground servis nije pokrenut (npr. odbijena dozvola).
    _fallbackTimer ??= Timer.periodic(const Duration(seconds: 20), (_) async {
      if (Platform.isAndroid && await isRunning) return;
      await BackgroundDuties.run();
    });
  }

  static Future<bool> get isRunning async {
    if (!Platform.isAndroid) return false;
    try {
      return await FlutterForegroundTask.isRunningService;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _needed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return (prefs.getBool(PrefKeys.sosActive) ?? false) ||
        (prefs.getInt(PrefKeys.dmsDeadline) ?? 0) > 0 ||
        (prefs.getBool(PrefKeys.fallDetection) ?? false) ||
        (prefs.getBool(PrefKeys.secretTrigger) ?? false);
  }

  /// Pokreće ili gasi servis u skladu s uključenim funkcijama.
  static Future<void> sync() async {
    if (!Platform.isAndroid) return;
    try {
      final needed = await _needed();
      final running = await isRunning;
      if (needed && !running) {
        await FlutterForegroundTask.startService(
          serviceId: 4711,
          serviceTypes: [ForegroundServiceTypes.location],
          notificationTitle: 'HelpLink',
          notificationText: 'Zaštita je aktivna',
          callback: helpLinkServiceCallback,
        );
      } else if (!needed && running) {
        await FlutterForegroundTask.stopService();
      }
    } catch (e) {
      debugPrint('Foreground servis nije pokrenut: $e');
    }
  }

  static Future<void> requestBatteryExemption() async {
    if (!Platform.isAndroid) return;
    try {
      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
    } catch (_) {}
  }
}
