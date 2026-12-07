import 'package:flutter/services.dart';

/// Rezultat slanja jedne poruke.
enum SmsResult {
  /// Mreža je potvrdila slanje svih dijelova poruke.
  sent,

  /// Poruka je predana sistemu, ali potvrda nije stigla na vrijeme.
  queued,

  /// Nema SEND_SMS dozvole (u pozadini se ne može tražiti).
  noPermission,

  /// Slanje nije uspjelo (nema signala, avionski način, neispravan broj...).
  failed,
}

/// Slanje SMS-a preko application contexta. Za razliku od pluginova koji
/// traže Activity, radi i u foreground servisu (posebnom Flutter engine-u).
class HelplinkSms {
  static const MethodChannel _channel = MethodChannel('ba.helplink/sms');

  static Future<SmsResult> send(String phone, String message,
      {Duration timeout = const Duration(seconds: 20)}) async {
    try {
      final code = await _channel.invokeMethod<String>('send', {
        'phone': phone,
        'message': message,
        'timeoutMs': timeout.inMilliseconds,
      });
      return switch (code) {
        'sent' => SmsResult.sent,
        'queued' => SmsResult.queued,
        'no_permission' => SmsResult.noPermission,
        _ => SmsResult.failed,
      };
    } on PlatformException {
      return SmsResult.failed;
    } on MissingPluginException {
      return SmsResult.failed;
    }
  }
}
