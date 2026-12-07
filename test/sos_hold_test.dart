import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:help_link_designed/screens/home_screen.dart';
import 'package:help_link_designed/services/app_settings.dart';

Future<void> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    home: HomeScreen(onOpenProfile: () {}, onOpenSafety: () {}),
  ));
  await tester.pump();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PrefKeys.contacts: '[{"name":"Mama","phone":"+38761000000"}]',
    });
    await AppSettings.instance.load();
  });

  testWidgets('Kratak dodir ne šalje SOS, samo prikazuje uputu', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('SOS'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Držite dugme pritisnuto da biste poslali SOS.'), findsOneWidget);
    expect(find.text('OTKAŽI'), findsNothing);
  });

  testWidgets('Držanje pokreće odbrojavanje koje se može otkazati', (tester) async {
    await _pumpHome(tester);
    final gesture = await tester.startGesture(tester.getCenter(find.text('SOS')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await gesture.up();
    await tester.pump();
    expect(find.text('OTKAŽI'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('OTKAŽI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('OTKAŽI'), findsNothing);
    expect(find.text('Slanje SOS-a je otkazano.'), findsOneWidget);

    // Nakon otkazivanja ništa se ne šalje ni kasnije.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('SOS'), findsOneWidget);
  });

  test('Uvod se preskače za postojeće korisnice sa kontaktima', () async {
    expect(AppSettings.instance.onboardingDone, isTrue);
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.load();
    expect(AppSettings.instance.onboardingDone, isFalse);
    await AppSettings.instance.completeOnboarding();
    await AppSettings.instance.load();
    expect(AppSettings.instance.onboardingDone, isTrue);
  });
}
