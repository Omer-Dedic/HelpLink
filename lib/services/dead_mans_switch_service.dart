import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'background_service.dart';
import 'notification_service.dart';
import 'sos_service.dart';

/// Dead man's switch: korisnica postavi tajmer. Ako do isteka ne unese PIN,
/// posljednja poznata lokacija se automatski šalje odabranim kontaktima.
/// Samo provjeravanje isteka radi u [BackgroundDuties] (foreground servis).
class DeadMansSwitchService extends ChangeNotifier {
  DeadMansSwitchService._();
  static final DeadMansSwitchService instance = DeadMansSwitchService._();

  DateTime? deadline;
  int durationMinutes = 60;
  List<String> selectedPhones = [];
  Timer? _ticker;

  bool get isArmed => deadline != null && deadline!.isAfter(DateTime.now());

  Duration get remaining {
    if (deadline == null) return Duration.zero;
    final r = deadline!.difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final ms = prefs.getInt(PrefKeys.dmsDeadline) ?? 0;
    deadline = ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
    durationMinutes = prefs.getInt(PrefKeys.dmsDurationMin) ?? 60;
    selectedPhones = prefs.getStringList(PrefKeys.dmsPhones) ?? [];
    _updateTicker();
    notifyListeners();
  }

  void _updateTicker() {
    if (deadline != null) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) async {
        if (deadline != null && !deadline!.isAfter(DateTime.now())) {
          // Istekao. Ako radi foreground servis, on šalje poruku (da se ne
          // pošalje dvaput); inače je šaljemo odavde.
          if (!await BackgroundServiceManager.isRunning) {
            await BackgroundDuties.run();
          }
          await load();
          await SosService.instance.refresh();
        }
        notifyListeners();
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> arm(int minutes, List<String> phones) async {
    final prefs = await SharedPreferences.getInstance();
    durationMinutes = minutes;
    selectedPhones = phones;
    deadline = DateTime.now().add(Duration(minutes: minutes));
    await prefs.setInt(PrefKeys.dmsDurationMin, minutes);
    await prefs.setStringList(PrefKeys.dmsPhones, phones);
    await prefs.setBool(PrefKeys.dmsWarned, false);
    await prefs.setInt(PrefKeys.dmsDeadline, deadline!.millisecondsSinceEpoch);
    _updateTicker();
    notifyListeners();
    await BackgroundServiceManager.sync();
  }

  /// Produžava tajmer za [minutes] od sadašnjeg trenutka (nakon ispravnog PIN-a).
  Future<void> extend(int minutes) async {
    await arm(minutes, selectedPhones);
    await NotificationService.cancelDmsWarning();
  }

  /// Gasi tajmer. Ako je unesen PIN pod prisilom ([duress]), tajmer se
  /// naizgled gasi, ali kontakti odmah dobijaju tihi SOS sa lokacijom.
  Future<void> disarm({bool duress = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(PrefKeys.dmsDeadline, 0);
    await prefs.setBool(PrefKeys.dmsWarned, false);
    deadline = null;
    _updateTicker();
    notifyListeners();
    await NotificationService.cancelDmsWarning();
    if (duress) {
      await SosService.instance.trigger(
        reason: SosReason.duress,
        silent: true,
        hidden: true,
        phonesOverride: selectedPhones,
      );
    }
    await BackgroundServiceManager.sync();
  }
}
