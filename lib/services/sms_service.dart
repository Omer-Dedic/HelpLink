import 'dart:io';

import 'package:helplink_sms/helplink_sms.dart';
import 'package:url_launcher/url_launcher.dart';

/// Slanje SMS poruka.
/// Android: tiho slanje preko lokalnog plugina helplink_sms, koji radi i u
/// foreground servisu (bez Activity-ja) i dijeli duge poruke na dijelove.
/// iOS: Apple ne dozvoljava tiho slanje, pa se otvara SMS aplikacija sa
/// pripremljenom porukom (radi samo dok je aplikacija otvorena).
class SmsService {
  static bool get supportsSilentSms => Platform.isAndroid;

  /// Vraća broj kontakata kojima je poruka poslana (ili predana sistemu).
  static Future<int> sendToAll(List<String> phones, String message) async {
    final targets = phones.map((p) => p.trim()).where((p) => p.isNotEmpty).toSet().toList();
    if (targets.isEmpty) return 0;

    if (Platform.isAndroid) {
      var ok = 0;
      for (final phone in targets) {
        final result = await HelplinkSms.send(phone, message);
        if (result == SmsResult.sent || result == SmsResult.queued) ok++;
      }
      return ok;
    }

    if (Platform.isIOS) {
      final body = Uri.encodeComponent(message).replaceAll('+', '%20');
      final Uri uri = targets.length == 1
          ? Uri.parse('sms:${targets.first}&body=$body')
          : Uri.parse('sms:/open?addresses=${targets.join(',')}&body=$body');
      try {
        if (await launchUrl(uri)) return targets.length;
      } catch (_) {}
      return 0;
    }
    return 0;
  }

  /// Uklanja dijakritike kako bi automatske poruke stale u jedan SMS (GSM-7).
  static String ascii(String s) {
    const map = {
      'č': 'c', 'ć': 'c', 'đ': 'dj', 'š': 's', 'ž': 'z',
      'Č': 'C', 'Ć': 'C', 'Đ': 'Dj', 'Š': 'S', 'Ž': 'Z',
    };
    final b = StringBuffer();
    for (final ch in s.split('')) {
      b.write(map[ch] ?? ch);
    }
    return b.toString();
  }
}
