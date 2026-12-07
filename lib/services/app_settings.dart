import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ključevi koje dijele glavni dio aplikacije i pozadinski servis.
class PrefKeys {
  static const contacts = 'contacts_json';
  static const legacyNumber = 'sos_number';
  static const sosMessage = 'sos_message';
  static const pinHash = 'pin_hash';
  static const duressPinHash = 'duress_pin_hash';
  static const fallDetection = 'fall_detection_enabled';
  static const fallSensitivity = 'fall_sensitivity';
  static const secretTrigger = 'secret_trigger_enabled';
  static const smsTracking = 'sms_tracking_enabled';
  static const medical = 'medical_json';

  // Stanje SOS-a (dijeli se između izolata)
  static const sosActive = 'sos_active';
  static const sosSilent = 'sos_silent';
  static const sosStartedAt = 'sos_started_at';
  static const sosLastCheck = 'sos_last_check';
  static const sosLastSentLat = 'sos_last_sent_lat';
  static const sosLastSentLng = 'sos_last_sent_lng';
  static const sosUpdateCount = 'sos_update_count';

  // Dead man's switch
  static const dmsDeadline = 'dms_deadline_ms';
  static const dmsDurationMin = 'dms_duration_min';
  static const dmsPhones = 'dms_phones';
  static const dmsWarned = 'dms_warned';

  // Posljednja poznata lokacija
  static const lastLat = 'last_lat';
  static const lastLng = 'last_lng';
  static const lastTime = 'last_time_ms';

  // Blog
  static const savedArticles = 'saved_articles';

  // Uvod (onboarding)
  static const onboardingDone = 'onboarding_done';
}

class EmergencyContact {
  final String name;
  final String phone;

  const EmergencyContact({required this.name, required this.phone});

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};

  factory EmergencyContact.fromJson(Map<String, dynamic> j) => EmergencyContact(
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
      );
}

class MedicalInfo {
  final String fullName;
  final String bloodType;
  final String allergies;
  final String chronicConditions;
  final String medications;
  final String notes;
  final String iceContact;
  final bool showOnLockScreen;

  const MedicalInfo({
    this.fullName = '',
    this.bloodType = '',
    this.allergies = '',
    this.chronicConditions = '',
    this.medications = '',
    this.notes = '',
    this.iceContact = '',
    this.showOnLockScreen = false,
  });

  bool get isEmpty =>
      fullName.isEmpty &&
      bloodType.isEmpty &&
      allergies.isEmpty &&
      chronicConditions.isEmpty &&
      medications.isEmpty &&
      notes.isEmpty &&
      iceContact.isEmpty;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'bloodType': bloodType,
        'allergies': allergies,
        'chronicConditions': chronicConditions,
        'medications': medications,
        'notes': notes,
        'iceContact': iceContact,
        'showOnLockScreen': showOnLockScreen,
      };

  factory MedicalInfo.fromJson(Map<String, dynamic> j) => MedicalInfo(
        fullName: (j['fullName'] ?? '') as String,
        bloodType: (j['bloodType'] ?? '') as String,
        allergies: (j['allergies'] ?? '') as String,
        chronicConditions: (j['chronicConditions'] ?? '') as String,
        medications: (j['medications'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        iceContact: (j['iceContact'] ?? '') as String,
        showOnLockScreen: (j['showOnLockScreen'] ?? false) as bool,
      );

  MedicalInfo copyWith({bool? showOnLockScreen}) => MedicalInfo(
        fullName: fullName,
        bloodType: bloodType,
        allergies: allergies,
        chronicConditions: chronicConditions,
        medications: medications,
        notes: notes,
        iceContact: iceContact,
        showOnLockScreen: showOnLockScreen ?? this.showOnLockScreen,
      );
}

enum PinCheck { ok, duress, wrong, notSet }

/// Osjetljivost detekcije pada: 0 = niska, 1 = srednja, 2 = visoka.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  List<EmergencyContact> contacts = [];
  String sosMessage = '';
  bool hasPin = false;
  bool hasDuressPin = false;
  bool fallDetection = false;
  int fallSensitivity = 1;
  bool secretTrigger = false;
  bool smsTracking = true;
  MedicalInfo medical = const MedicalInfo();
  bool onboardingDone = false;

  List<String> get phones =>
      contacts.map((c) => c.phone.trim()).where((p) => p.isNotEmpty).toList();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    contacts = readContacts(prefs);
    sosMessage = prefs.getString(PrefKeys.sosMessage) ?? '';
    hasPin = (prefs.getString(PrefKeys.pinHash) ?? '').isNotEmpty;
    hasDuressPin = (prefs.getString(PrefKeys.duressPinHash) ?? '').isNotEmpty;
    fallDetection = prefs.getBool(PrefKeys.fallDetection) ?? false;
    fallSensitivity = prefs.getInt(PrefKeys.fallSensitivity) ?? 1;
    secretTrigger = prefs.getBool(PrefKeys.secretTrigger) ?? false;
    smsTracking = prefs.getBool(PrefKeys.smsTracking) ?? true;
    // Postojeće korisnice (već imaju kontakte) ne trebaju uvod.
    onboardingDone = prefs.getBool(PrefKeys.onboardingDone) ?? contacts.isNotEmpty;
    final medJson = prefs.getString(PrefKeys.medical);
    if (medJson != null && medJson.isNotEmpty) {
      try {
        medical = MedicalInfo.fromJson(jsonDecode(medJson) as Map<String, dynamic>);
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Čita kontakte, uz migraciju starog formata (jedan broj).
  static List<EmergencyContact> readContacts(SharedPreferences prefs) {
    final raw = prefs.getString(PrefKeys.contacts);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        return list
            .map((e) => EmergencyContact.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    final legacy = prefs.getString(PrefKeys.legacyNumber) ?? '';
    if (legacy.trim().isNotEmpty) {
      return [EmergencyContact(name: 'Hitni kontakt', phone: legacy.trim())];
    }
    return [];
  }

  Future<void> saveContacts(List<EmergencyContact> list) async {
    final prefs = await SharedPreferences.getInstance();
    contacts = List.of(list);
    await prefs.setString(
        PrefKeys.contacts, jsonEncode(contacts.map((c) => c.toJson()).toList()));
    // Kompatibilnost sa starom verzijom aplikacije.
    await prefs.setString(
        PrefKeys.legacyNumber, contacts.isNotEmpty ? contacts.first.phone : '');
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrefKeys.onboardingDone, true);
    onboardingDone = true;
    notifyListeners();
  }

  Future<void> saveMessage(String message) async {
    final prefs = await SharedPreferences.getInstance();
    sosMessage = message.trim();
    await prefs.setString(PrefKeys.sosMessage, sosMessage);
    notifyListeners();
  }

  Future<void> setBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    switch (key) {
      case PrefKeys.fallDetection:
        fallDetection = value;
        break;
      case PrefKeys.secretTrigger:
        secretTrigger = value;
        break;
      case PrefKeys.smsTracking:
        smsTracking = value;
        break;
    }
    notifyListeners();
  }

  Future<void> setFallSensitivity(int value) async {
    final prefs = await SharedPreferences.getInstance();
    fallSensitivity = value < 0 ? 0 : (value > 2 ? 2 : value);
    await prefs.setInt(PrefKeys.fallSensitivity, fallSensitivity);
    notifyListeners();
  }

  Future<void> saveMedical(MedicalInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    medical = info;
    await prefs.setString(PrefKeys.medical, jsonEncode(info.toJson()));
    notifyListeners();
  }

  // ---------------- PIN ----------------

  static String _hash(String pin) =>
      sha256.convert(utf8.encode('helplink::$pin::v1')).toString();

  Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.pinHash, _hash(pin));
    hasPin = true;
    notifyListeners();
  }

  Future<void> setDuressPin(String? pin) async {
    final prefs = await SharedPreferences.getInstance();
    if (pin == null || pin.isEmpty) {
      await prefs.remove(PrefKeys.duressPinHash);
      hasDuressPin = false;
    } else {
      await prefs.setString(PrefKeys.duressPinHash, _hash(pin));
      hasDuressPin = true;
    }
    notifyListeners();
  }

  Future<PinCheck> checkPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(PrefKeys.pinHash) ?? '';
    if (stored.isEmpty) return PinCheck.notSet;
    final h = _hash(pin);
    if (h == stored) return PinCheck.ok;
    final duress = prefs.getString(PrefKeys.duressPinHash) ?? '';
    if (duress.isNotEmpty && h == duress) return PinCheck.duress;
    return PinCheck.wrong;
  }
}
