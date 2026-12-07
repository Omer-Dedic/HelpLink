import 'package:flutter_test/flutter_test.dart';

import 'package:help_link_designed/data/blog_articles.dart';
import 'package:help_link_designed/services/location_service.dart';
import 'package:help_link_designed/services/morse_alarm_service.dart';
import 'package:help_link_designed/services/sms_service.dart';
import 'package:help_link_designed/services/sos_service.dart';

void main() {
  test('SOS Morse obrazac traje 6,8 s (··· ‒‒‒ ···)', () {
    final total = MorseAlarmService.sosPattern.fold<int>(0, (s, e) => s + e.$2);
    expect(total, 6800);
    expect(MorseAlarmService.sosPattern.where((e) => e.$1).length, 9);
  });

  test('Generator zvuka pravi ispravan WAV', () {
    final wav = ToneGenerator.beep(100);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(wav.length, 44 + (ToneGenerator.sampleRate * 0.1).round() * 2);
  });

  test('Automatske poruke su bez dijakritika i staju u jedan SMS', () {
    final p = GeoPoint(43.856300, 18.413100, DateTime(2026, 1, 1, 12, 30));
    for (final reason in SosReason.values) {
      final msg = SosMessages.auto(reason, p);
      expect(msg, isNot(matches(RegExp('[čćđšžČĆĐŠŽ]'))));
      expect(msg.length, lessThanOrEqualTo(160), reason: msg);
    }
    expect(SmsService.ascii('Čuvaj se, đače'), 'Cuvaj se, djace');
  });

  test('Članci bloga imaju jedinstvene ID-eve i poznate kategorije', () {
    final ids = blogArticles.map((a) => a.id).toSet();
    expect(ids.length, blogArticles.length);
    for (final a in blogArticles) {
      expect(blogCategories.contains(a.category), isTrue, reason: a.id);
    }
  });

  test('Naziv smjera', () {
    expect(LocationService.bearingName(0), 'sjever');
    expect(LocationService.bearingName(90), 'istok');
    expect(LocationService.bearingName(-135), 'jugozapad');
  });
}
