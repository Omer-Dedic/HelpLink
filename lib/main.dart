import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/blog_screen.dart';
import 'screens/fall_countdown_screen.dart';
import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/safety_screen.dart';
import 'services/app_settings.dart';
import 'services/background_service.dart';
import 'services/dead_mans_switch_service.dart';
import 'services/fall_detection_service.dart';
import 'services/notification_service.dart';
import 'services/offline_map_service.dart';
import 'services/secret_trigger_service.dart';
import 'services/sos_service.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await AppSettings.instance.load();
  await NotificationService.init();
  BackgroundServiceManager.init();
  await OfflineMapService.initCache();
  await DeadMansSwitchService.instance.load();
  await SosService.instance.refresh();
  SosService.instance.startPolling();
  ProtectionController.instance.init();
  unawaited(NotificationService.syncMedicalCard(AppSettings.instance.medical));

  runApp(const MyApp());
}

/// Povezuje senzore i tajni okidač sa SOS logikom, bez obzira na otvoreni ekran.
class ProtectionController with WidgetsBindingObserver {
  ProtectionController._();
  static final ProtectionController instance = ProtectionController._();

  bool _countdownOpen = false;
  bool _initialized = false;

  void init() {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);
    FallDetectionService.instance.onDetected = _onFallDetected;
    SecretTriggerService.instance.onTriggered = _onSecretTrigger;
    AppSettings.instance.addListener(apply);
    apply();
  }

  /// Uključuje/isključuje funkcije prema postavkama.
  void apply() {
    final s = AppSettings.instance;
    if (s.fallDetection) {
      FallDetectionService.instance.stop();
      FallDetectionService.instance.start(s.fallSensitivity);
    } else {
      FallDetectionService.instance.stop();
    }
    if (s.secretTrigger) {
      SecretTriggerService.instance.start();
    } else {
      SecretTriggerService.instance.stop();
    }
    BackgroundServiceManager.sync();
  }

  void openFallCountdown(String reason, {bool test = false}) {
    if (_countdownOpen) return;
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    _countdownOpen = true;
    if (!test) {
      NotificationService.showFallAlert(FallCountdownScreen.seconds);
    }
    nav
        .push(MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => FallCountdownScreen(reason: reason, test: test),
        ))
        .whenComplete(() => _countdownOpen = false);
  }

  void _onFallDetected(String reason) => openFallCountdown(reason);

  Future<void> _onSecretTrigger() async {
    // Diskretna potvrda vibracijom - bez zvuka i bez prikaza na ekranu.
    HapticFeedback.heavyImpact();
    final outcome = await SosService.instance.trigger(
      reason: SosReason.silentTrigger,
      silent: true,
    );
    if (outcome == SosOutcome.sent) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Npr. na iOS-u je aplikacija mogla biti zamrznuta dok je tajmer istekao.
      () async {
        if (!await BackgroundServiceManager.isRunning) {
          await BackgroundDuties.run();
        }
        await DeadMansSwitchService.instance.load();
        await SosService.instance.refresh();
      }();
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'HelpLink',
      // Sistemski font (SF Pro na iOS-u, Roboto na Androidu) i tamni način prema postavkama telefona.
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      // Aplikacija je na bosanskom, pa i sistemski tekstovi (kopiraj/zalijepi, kalendar,
      // čitač ekrana) trebaju biti na bosanskom.
      locale: const Locale('bs'),
      supportedLocales: const [Locale('bs')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _StartGate(),
    );
  }
}

/// Prikazuje uvod pri prvom pokretanju, a zatim glavnu aplikaciju.
class _StartGate extends StatefulWidget {
  const _StartGate();

  @override
  State<_StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<_StartGate> {
  bool _done = AppSettings.instance.onboardingDone;

  @override
  Widget build(BuildContext context) {
    if (_done) return const RootShell();
    return OnboardingScreen(onDone: () => setState(() => _done = true));
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Dozvole se traže u uvodu i u kontekstu (npr. pri slanju SOS-a), ne ovdje.
    BackgroundServiceManager.sync();
  }

  void _goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenProfile: () => _goTo(4), onOpenSafety: () => _goTo(1)),
      const SafetyScreen(),
      const MapScreen(),
      const BlogScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.sos_outlined), selectedIcon: Icon(Icons.sos), label: 'SOS'),
          NavigationDestination(
              icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Zaštita'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mape'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Blog'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
