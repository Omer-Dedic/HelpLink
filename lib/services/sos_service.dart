import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'background_service.dart';
import 'location_service.dart';
import 'sms_service.dart';

enum SosReason { manual, fall, silentTrigger, deadMansSwitch, duress }

enum SosOutcome { sent, noContacts, failed }

/// Tekstovi poruka. Automatske poruke su bez dijakritika da bi stale u 1 SMS.
class SosMessages {
  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _location(GeoPoint? p) {
    if (p == null) return 'Lokacija trenutno nije dostupna.';
    final suffix = p.isFresh ? '' : ' (posljednja poznata, ${_time(p.time)})';
    return 'Lokacija: ${p.mapsLink}$suffix';
  }

  static String manual(String userMessage, GeoPoint? p) {
    final text = userMessage.trim().isEmpty ? 'SOS! Trebam pomoc.' : userMessage.trim();
    if (p == null) return '$text\n\nLokacija trenutno nije dostupna.';
    final suffix = p.isFresh ? '' : '\n(posljednja poznata lokacija, ${_time(p.time)})';
    return '$text\n\nMoja lokacija:\n${p.mapsLink}$suffix';
  }

  static String auto(SosReason reason, GeoPoint? p) {
    final what = switch (reason) {
      SosReason.fall => 'Detektovan pad ili udarac, osoba se ne javlja.',
      SosReason.silentTrigger => 'Tihi SOS signal - osoba je mozda u opasnosti.',
      SosReason.deadMansSwitch =>
        'Istekao sigurnosni tajmer, osoba nije potvrdila da je OK.',
      SosReason.duress => 'Hitno! Osoba je mozda prisiljena da otkaze uzbunu.',
      SosReason.manual => 'Trebam pomoc!',
    };
    return SmsService.ascii('SOS HelpLink: $what ${_location(p)}');
  }

  static String tracking(GeoPoint p, int n) => SmsService.ascii(
      'HelpLink SOS azuriranje #$n (${_time(p.time)}): ${p.mapsLink}');

  static String stopped() =>
      'HelpLink: SOS je deaktiviran. Osoba je potvrdila da je sigurna.';
}

/// Stanje SOS-a u SharedPreferences - dijele ga UI i pozadinski servis.
class SosState {
  static const hiddenKey = 'sos_hidden';

  static Future<void> activate(SharedPreferences prefs,
      {required bool silent, GeoPoint? point, bool hidden = false}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final alreadyActive = prefs.getBool(PrefKeys.sosActive) ?? false;
    await prefs.setBool(PrefKeys.sosActive, true);
    await prefs.setBool(PrefKeys.sosSilent, silent);
    await prefs.setBool(hiddenKey, hidden);
    if (!alreadyActive) {
      await prefs.setInt(PrefKeys.sosStartedAt, now);
      await prefs.setInt(PrefKeys.sosUpdateCount, 0);
    }
    await prefs.setInt(PrefKeys.sosLastCheck, now);
    if (point != null && point.isFresh) {
      await prefs.setDouble(PrefKeys.sosLastSentLat, point.lat);
      await prefs.setDouble(PrefKeys.sosLastSentLng, point.lng);
    }
  }

  static Future<void> clear(SharedPreferences prefs) async {
    await prefs.setBool(PrefKeys.sosActive, false);
    await prefs.setBool(PrefKeys.sosSilent, false);
    await prefs.setBool(hiddenKey, false);
    await prefs.remove(PrefKeys.sosLastSentLat);
    await prefs.remove(PrefKeys.sosLastSentLng);
    await prefs.setInt(PrefKeys.sosUpdateCount, 0);
  }
}

class SosService extends ChangeNotifier {
  SosService._();
  static final SosService instance = SosService._();

  bool active = false;
  bool silent = false;
  bool hidden = false;
  int updates = 0;
  DateTime? startedAt;
  Timer? _poll;
  bool _busy = false;

  /// Da li UI treba prikazati da je SOS aktivan (ne prikazuje se nakon PIN-a pod prisilom).
  bool get visibleActive => active && !hidden;

  void startPolling() {
    _poll ??= Timer.periodic(const Duration(seconds: 10), (_) => refresh());
  }

  Future<void> refresh() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    active = prefs.getBool(PrefKeys.sosActive) ?? false;
    silent = prefs.getBool(PrefKeys.sosSilent) ?? false;
    hidden = prefs.getBool(SosState.hiddenKey) ?? false;
    updates = prefs.getInt(PrefKeys.sosUpdateCount) ?? 0;
    final started = prefs.getInt(PrefKeys.sosStartedAt);
    startedAt = started != null ? DateTime.fromMillisecondsSinceEpoch(started) : null;
    notifyListeners();
  }

  /// Šalje SOS svim kontaktima i (ako je uključeno) pokreće SMS praćenje.
  Future<SosOutcome> trigger({
    required SosReason reason,
    bool silent = false,
    bool hidden = false,
    List<String>? phonesOverride,
  }) async {
    if (_busy) return SosOutcome.failed;
    _busy = true;
    try {
      final settings = AppSettings.instance;
      final phones = (phonesOverride != null && phonesOverride.isNotEmpty)
          ? phonesOverride
          : settings.phones;
      if (phones.isEmpty) return SosOutcome.noContacts;

      final point = await LocationService.getPosition(
        timeout: Duration(seconds: reason == SosReason.manual ? 12 : 20),
        requestPermission: reason == SosReason.manual,
      );
      final message = reason == SosReason.manual
          ? SosMessages.manual(settings.sosMessage, point)
          : SosMessages.auto(reason, point);

      final sent = await SmsService.sendToAll(phones, message);
      if (sent == 0) return SosOutcome.failed;

      final prefs = await SharedPreferences.getInstance();
      await SosState.activate(prefs, silent: silent, point: point, hidden: hidden);
      await refresh();
      await BackgroundServiceManager.sync();
      return SosOutcome.sent;
    } finally {
      _busy = false;
    }
  }

  /// Deaktivira SOS. Ako je [covert] = true (PIN pod prisilom), UI izgleda
  /// kao da je SOS ugašen, ali praćenje se nastavlja i kontakti dobijaju upozorenje.
  Future<void> deactivate({bool covert = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (covert) {
      await SosState.activate(prefs, silent: true, hidden: true);
      final phones = AppSettings.instance.phones;
      final point = await LocationService.getPosition(timeout: const Duration(seconds: 10));
      await SmsService.sendToAll(phones, SosMessages.auto(SosReason.duress, point));
      await refresh();
      return;
    }
    final wasActive = prefs.getBool(PrefKeys.sosActive) ?? false;
    await SosState.clear(prefs);
    if (wasActive && SmsService.supportsSilentSms) {
      await SmsService.sendToAll(AppSettings.instance.phones, SosMessages.stopped());
    }
    await refresh();
    await BackgroundServiceManager.sync();
  }
}
