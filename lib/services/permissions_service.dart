import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import 'location_service.dart';
import 'notification_service.dart';

/// Dozvole se traže u kontekstu (kad su potrebne), nikad sve odjednom pri pokretanju.
class PermissionsService {
  /// SMS je potreban samo na Androidu (iOS otvara aplikaciju Poruke).
  static bool get needsSms => Platform.isAndroid;

  static Future<bool> hasSms() async {
    if (!needsSms) return true;
    return Permission.sms.isGranted;
  }

  /// Traži SMS dozvolu. Vraća true ako je data (ili nije potrebna).
  static Future<bool> requestSms() async {
    if (!needsSms) return true;
    final status = await Permission.sms.request();
    return status.isGranted;
  }

  static Future<bool> isSmsPermanentlyDenied() async {
    if (!needsSms) return false;
    return Permission.sms.isPermanentlyDenied;
  }

  static Future<bool> requestLocation() => LocationService.ensurePermission(request: true);

  static Future<bool> requestNotifications() => NotificationService.requestPermission();

  static Future<bool> openSettings() => openAppSettings();
}
