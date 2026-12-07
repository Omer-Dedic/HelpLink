import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:help_link_designed/screens/blog_screen.dart';
import 'package:help_link_designed/screens/home_screen.dart';
import 'package:help_link_designed/screens/medical_card_screen.dart';
import 'package:help_link_designed/screens/onboarding_screen.dart';
import 'package:help_link_designed/screens/profile_screen.dart';
import 'package:help_link_designed/screens/safety_screen.dart';
import 'package:help_link_designed/services/app_settings.dart';
import 'package:help_link_designed/theme/app_theme.dart';

/// WCAG kontrast između dvije boje.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

final screens = <String, Widget Function()>{
  'SOS': () => HomeScreen(onOpenProfile: () {}, onOpenSafety: () {}),
  'Zaštita': () => const SafetyScreen(),
  'Blog': () => const BlogScreen(),
  'Profil': () => const ProfileScreen(),
  'Medicinska kartica': () => const MedicalCardScreen(),
  'Uvod': () => OnboardingScreen(onDone: () {}),
};

Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  TargetPlatform platform = TargetPlatform.android,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final theme = (brightness == Brightness.light ? AppTheme.light() : AppTheme.dark()).copyWith(platform: platform);
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    home: MediaQuery.withClampedTextScaling(
      minScaleFactor: textScale,
      maxScaleFactor: textScale,
      child: screen,
    ),
  ));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PrefKeys.contacts: '[{"name":"Mama","phone":"+38761000000"}]',
      PrefKeys.fallDetection: true,
    });
    await AppSettings.instance.load();
  });

  group('Kontrast (WCAG AA 4,5:1)', () {
    for (final (name, theme) in [('svijetla', AppTheme.light()), ('tamna', AppTheme.dark())]) {
      test('$name tema', () {
        final p = theme.extension<AppPalette>()!;
        final c = theme.colorScheme;
        expect(contrast(p.onEmergency, p.emergency), greaterThanOrEqualTo(4.5));
        expect(contrast(p.onSuccess, p.success), greaterThanOrEqualTo(4.5));
        expect(contrast(p.onEmergencyContainer, p.emergencyContainer), greaterThanOrEqualTo(4.5));
        expect(contrast(c.onSurfaceVariant, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.primary, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.onSurface, c.surfaceContainerLow), greaterThanOrEqualTo(4.5));
      });
    }
  });

  for (final entry in screens.entries) {
    group(entry.key, () {
      testWidgets('svijetla tema', (t) async {
        await pumpScreen(t, entry.value());
        expect(t.takeException(), isNull);
      });
      testWidgets('tamna tema', (t) async {
        await pumpScreen(t, entry.value(), brightness: Brightness.dark);
        expect(t.takeException(), isNull);
      });
      testWidgets('iOS', (t) async {
        await pumpScreen(t, entry.value(), platform: TargetPlatform.iOS);
        expect(t.takeException(), isNull);
      });
      testWidgets('veliki tekst (200%) na malom ekranu', (t) async {
        await pumpScreen(t, entry.value(), textScale: 2, size: const Size(320, 568));
        expect(t.takeException(), isNull);
      });
    });
  }

  testWidgets('Na iOS-u se koriste Cupertino kontrole', (t) async {
    await pumpScreen(t, const SafetyScreen(), platform: TargetPlatform.iOS, size: const Size(390, 2400));
    // Switch.adaptive na iOS-u sam iscrtava Cupertino prekidač (bez CupertinoSwitch widgeta).
    expect(find.byType(Switch), findsWidgets);
    expect(find.byType(CupertinoSlidingSegmentedControl<int>), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsNothing);
  });

  testWidgets('Na Androidu se koriste Material 3 kontrole', (t) async {
    await pumpScreen(t, const SafetyScreen(), size: const Size(390, 2400));
    expect(find.byType(SegmentedButton<int>), findsOneWidget);
    expect(find.byType(CupertinoSlidingSegmentedControl<int>), findsNothing);
  });

  testWidgets('Medicinska kartica na iOS-u upućuje na Medical ID', (t) async {
    await AppSettings.instance.saveMedical(const MedicalInfo(bloodType: 'A+'));
    await pumpScreen(t, const MedicalCardScreen(), platform: TargetPlatform.iOS);
    expect(find.text('Otvori Zdravlje'), findsOneWidget);
    expect(find.text('Prikaži na zaključanom ekranu'), findsNothing);
  });
}
