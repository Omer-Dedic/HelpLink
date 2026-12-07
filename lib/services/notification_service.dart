import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'app_settings.dart';

/// Lokalne notifikacije: medicinska kartica na zaključanom ekranu,
/// upozorenje Dead man's switch-a i upozorenje o detektovanom padu.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const int medicalId = 900;
  static const int dmsWarningId = 901;
  static const int fallId = 902;
  static const int infoId = 903;

  static Future<void> init() async {
    if (_initialized) return;
    const android = AndroidInitializationSettings('@mipmap/launcher_icon');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: darwin),
      );
      _initialized = true;
    } catch (_) {}
  }

  /// Traži dozvolu za obavještenja. Vraća true ako je dozvola data.
  static Future<bool> requestPermission() async {
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true, badge: false) ?? false;
      }
    } catch (_) {}
    return false;
  }

  // ---------------- Medicinska kartica ----------------

  static String medicalSummary(MedicalInfo m) {
    final lines = <String>[
      if (m.fullName.isNotEmpty) 'Ime: ${m.fullName}',
      if (m.bloodType.isNotEmpty) 'Krvna grupa: ${m.bloodType}',
      if (m.allergies.isNotEmpty) 'Alergije: ${m.allergies}',
      if (m.chronicConditions.isNotEmpty) 'Hronične bolesti: ${m.chronicConditions}',
      if (m.medications.isNotEmpty) 'Terapija: ${m.medications}',
      if (m.notes.isNotEmpty) 'Napomena: ${m.notes}',
      if (m.iceContact.isNotEmpty) 'Kontakt u nuždi: ${m.iceContact}',
    ];
    return lines.isEmpty ? 'Nema unesenih podataka.' : lines.join('\n');
  }

  static Future<void> showMedicalCard(MedicalInfo m) async {
    await init();
    final body = medicalSummary(m);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'medical_card',
        'Medicinska kartica',
        channelDescription: 'Ključne medicinske informacije vidljive na zaključanom ekranu',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        ongoing: true,
        autoCancel: false,
        showWhen: false,
        playSound: false,
        enableVibration: false,
        onlyAlertOnce: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.status,
        styleInformation: BigTextStyleInformation(body),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: false,
        presentBanner: false,
        presentSound: false,
        presentList: true,
      ),
    );
    try {
      await _plugin.show(
        id: medicalId,
        title: 'Medicinska kartica (ICE)',
        body: body,
        notificationDetails: details,
      );
    } catch (_) {}
  }

  static Future<void> hideMedicalCard() async {
    await init();
    try {
      await _plugin.cancel(id: medicalId);
    } catch (_) {}
  }

  static Future<void> syncMedicalCard(MedicalInfo m) async {
    if (m.showOnLockScreen && !m.isEmpty) {
      await showMedicalCard(m);
    } else {
      await hideMedicalCard();
    }
  }

  // ---------------- Upozorenja ----------------

  static NotificationDetails _alertDetails(String channelId, String channelName) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          autoCancel: true,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
      );

  static Future<void> showDmsWarning(int minutesLeft) async {
    await init();
    try {
      await _plugin.show(
        id: dmsWarningId,
        title: 'Potvrdi da si dobro',
        body: 'Sigurnosni tajmer ističe za $minutesLeft min. Otvori HelpLink i unesi PIN.',
        notificationDetails: _alertDetails('dms_warning', 'Sigurnosni tajmer'),
      );
    } catch (_) {}
  }

  static Future<void> cancelDmsWarning() async {
    await init();
    try {
      await _plugin.cancel(id: dmsWarningId);
    } catch (_) {}
  }

  static Future<void> showFallAlert(int seconds) async {
    await init();
    try {
      await _plugin.show(
        id: fallId,
        title: 'Detektovan pad ili udarac',
        body: 'SOS se šalje za $seconds s. Otvori aplikaciju da otkažeš.',
        notificationDetails: _alertDetails('fall_alert', 'Detekcija pada'),
      );
    } catch (_) {}
  }

  static Future<void> cancelFallAlert() async {
    await init();
    try {
      await _plugin.cancel(id: fallId);
    } catch (_) {}
  }

  static Future<void> showInfo(String title, String body) async {
    await init();
    try {
      await _plugin.show(
        id: infoId,
        title: title,
        body: body,
        notificationDetails: _alertDetails('helplink_info', 'Obavještenja'),
      );
    } catch (_) {}
  }
}
