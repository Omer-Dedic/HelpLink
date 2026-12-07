import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_settings.dart';
import '../services/location_service.dart';
import '../services/permissions_service.dart';
import '../services/sms_service.dart';
import '../services/sos_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'medical_card_screen.dart';
import 'morse_alarm_screen.dart';

enum SOSStatus { idle, countdown, loading, success, error }

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSafety;

  const HomeScreen({super.key, required this.onOpenProfile, required this.onOpenSafety});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  /// Koliko dugo treba držati dugme (sprječava slučajno slanje iz džepa/torbe).
  static const holdDuration = Duration(milliseconds: 1500);

  /// Odbrojavanje nakon držanja, tokom kojeg se slanje može otkazati.
  static const countdownSeconds = 3;

  SOSStatus _buttonStatus = SOSStatus.idle;
  GeoPoint? _location;
  bool _locating = true;
  Timer? _resetTimer;
  Timer? _countdownTimer;
  int _countdownLeft = countdownSeconds;
  bool _holding = false;
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: holdDuration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _startCountdown();
        });

  @override
  void initState() {
    super.initState();
    _updateLocationDisplay();
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _countdownTimer?.cancel();
    _hold.dispose();
    super.dispose();
  }

  // ---------------- Držanje i odbrojavanje ----------------

  void _onPointerDown(PointerDownEvent _) {
    if (_buttonStatus == SOSStatus.countdown) {
      _cancelCountdown();
      return;
    }
    if (_buttonStatus != SOSStatus.idle) return;
    _holding = true;
    HapticFeedback.selectionClick();
    _hold.forward(from: 0);
  }

  void _onPointerUp(PointerEvent _) {
    // Samo prst koji je započeo držanje (ne dodir kojim je otkazano odbrojavanje).
    if (!_holding) return;
    _holding = false;
    if (_buttonStatus != SOSStatus.idle || _hold.isCompleted) return;
    final shortTap = _hold.value < 0.3;
    _hold.reverse();
    if (shortTap) _showHoldHint();
  }

  void _showHoldHint() {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(
      content: Text('Držite dugme pritisnuto da biste poslali SOS.'),
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ));
  }

  void _startCountdown() {
    _hold.reset();
    if (_buttonStatus != SOSStatus.idle) return;
    if (AppSettings.instance.phones.isEmpty) {
      _showNoContacts();
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _buttonStatus = SOSStatus.countdown;
      _countdownLeft = countdownSeconds;
    });
    SemanticsService.sendAnnouncement(View.of(context),
        'SOS se šalje za $countdownSeconds sekunde. Dodirnite za otkazivanje.', TextDirection.ltr);
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdownLeft <= 1) {
        t.cancel();
        _handleSOS();
        return;
      }
      HapticFeedback.heavyImpact();
      setState(() => _countdownLeft--);
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    HapticFeedback.lightImpact();
    setState(() => _buttonStatus = SOSStatus.idle);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(
      content: Text('Slanje SOS-a je otkazano.'),
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ));
  }

  Future<void> _updateLocationDisplay() async {
    setState(() => _locating = true);
    final p = await LocationService.getPosition(requestPermission: true);
    if (!mounted) return;
    setState(() {
      _location = p;
      _locating = false;
    });
  }

  Future<void> _handleSOS() async {
    if (_buttonStatus != SOSStatus.idle && _buttonStatus != SOSStatus.countdown) return;
    if (AppSettings.instance.phones.isEmpty) {
      setState(() => _buttonStatus = SOSStatus.idle);
      _showNoContacts();
      return;
    }
    setState(() => _buttonStatus = SOSStatus.loading);
    // SMS dozvola se traži tek kada je zaista potrebna (Android).
    if (!await PermissionsService.requestSms()) {
      final permanent = await PermissionsService.isSmsPermanentlyDenied();
      if (!mounted) return;
      setState(() => _buttonStatus = SOSStatus.idle);
      showFeedback(
          context,
          permanent
              ? 'HelpLink nema dozvolu za slanje SMS-a. Uključite je u postavkama telefona.'
              : 'Bez SMS dozvole SOS poruka ne može biti poslana.',
          isError: true);
      if (permanent) PermissionsService.openSettings();
      return;
    }
    if (!mounted) return;
    final outcome = await SosService.instance.trigger(reason: SosReason.manual);
    if (!mounted) return;
    switch (outcome) {
      case SosOutcome.sent:
        _setButtonState(SOSStatus.success);
        _updateLocationDisplay();
        break;
      case SosOutcome.noContacts:
        setState(() => _buttonStatus = SOSStatus.idle);
        _showNoContacts();
        break;
      case SosOutcome.failed:
        _setButtonState(SOSStatus.error);
        showFeedback(context, "Poruka nije poslana. Provjerite SMS dozvolu i signal.",
            isError: true);
        break;
    }
  }

  void _showNoContacts() {
    widget.onOpenProfile();
    showFeedback(context, 'Prvo dodajte bar jedan hitni kontakt.', isError: true);
  }

  void _setButtonState(SOSStatus status) {
    setState(() => _buttonStatus = status);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _buttonStatus = SOSStatus.idle);
    });
  }

  Future<void> _deactivate() async {
    final pin = await askPin(context, title: 'PIN za deaktivaciju SOS-a');
    if (pin == null || !mounted) return;
    if (pin == PinCheck.notSet) {
      final ok = await confirmAction(
        context,
        title: 'Deaktivirati SOS?',
        message: 'Kontakti će dobiti poruku da ste sigurni. Savjet: postavite PIN u Profilu '
            'kako niko drugi ne bi mogao ugasiti SOS.',
        confirmLabel: 'Deaktiviraj',
      );
      if (!ok) return;
    }
    await SosService.instance.deactivate(covert: pin == PinCheck.duress);
    if (mounted) showFeedback(context, 'SOS je deaktiviran.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Dugme se smanjuje na malim ekranima; uz veliki tekst sadržaj se skrola.
            final size = (constraints.maxWidth * 0.68)
                .clamp(160.0, 250.0)
                .clamp(160.0, (constraints.maxHeight * 0.42).clamp(160.0, 250.0));
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 16),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 8),
                      _buildSosStatus(),
                      _buildNoContactsBanner(),
                      const Spacer(),
                      _buildSosButton(size),
                      const SizedBox(height: 8),
                      Text(
                        _buttonStatus == SOSStatus.countdown
                            ? 'Dodirnite dugme za otkazivanje'
                            : 'Držite dugme pritisnuto za slanje SMS-a s lokacijom',
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      _buildLocationStatus(),
                      const Spacer(),
                      const SizedBox(height: 16),
                      _buildQuickActions(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        header: true,
        label: 'HelpLink',
        excludeSemantics: true,
        child: dark
            // Logo ima bijelu pozadinu, pa u tamnom načinu koristimo tekstualni znak.
            ? Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Help', style: TextStyle(color: context.colors.onSurface)),
                  const TextSpan(text: 'Link', style: TextStyle(color: Color(0xFFFF8A80))),
                ]),
                style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              )
            : Image.asset('assets/LogoHelpLink.png', height: 56),
      ),
    );
  }

  Widget _buildLocationStatus() {
    final p = _location;
    final (IconData icon, String text, Color color) = _locating
        ? (Icons.location_searching, 'Tražim lokaciju...', context.colors.onSurfaceVariant)
        : p == null
            ? (Icons.location_disabled, 'Lokacija nije dostupna - uključite GPS', context.colors.error)
            : p.isFresh
                ? (
                    Icons.location_on,
                    p.accuracy != null ? 'Lokacija spremna (±${p.accuracy!.round()} m)' : 'Lokacija spremna',
                    context.palette.success
                  )
                : (Icons.history, 'Koristi se posljednja poznata lokacija', context.colors.onSurfaceVariant);
    return Semantics(
      liveRegion: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _locating ? null : _updateLocationDisplay,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(child: Text(text, style: context.text.bodyMedium?.copyWith(color: color))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoContactsBanner() {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        if (AppSettings.instance.phones.isNotEmpty) return const SizedBox.shrink();
        final fg = context.colors.onTertiaryContainer;
        return Card(
          color: context.colors.tertiaryContainer,
          margin: const EdgeInsets.only(top: 4),
          child: ListTile(
            leading: Icon(Icons.person_add_alt_1, color: fg),
            title: Text('Dodajte hitni kontakt', style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            subtitle: Text('Bez kontakata SOS poruka nema kome otići.', style: TextStyle(color: fg)),
            trailing: Icon(Icons.chevron_right, color: fg),
            onTap: widget.onOpenProfile,
          ),
        );
      },
    );
  }

  Widget _buildSosStatus() {
    return ListenableBuilder(
      listenable: SosService.instance,
      builder: (context, _) {
        final sos = SosService.instance;
        if (!sos.visibleActive) return const SizedBox.shrink();
        if (sos.silent) {
          // Diskretan prikaz za tihi SOS
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _deactivate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.circle, size: 8, color: context.palette.success),
                  const SizedBox(width: 6),
                  Text('Dijeljenje aktivno (${sos.updates})',
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                ],
              ),
            ),
          );
        }
        final tracking = AppSettings.instance.smsTracking && SmsService.supportsSilentSms;
        final fg = context.palette.onEmergencyContainer;
        return Semantics(
          liveRegion: true,
          child: Card(
            color: context.palette.emergencyContainer,
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.campaign, color: fg),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SOS je aktivan',
                            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: fg)),
                        Text(
                          tracking
                              ? 'Lokacija se šalje svakih 5 min dok se krećete • ažuriranja: ${sos.updates}'
                              : 'Kontakti su obaviješteni',
                          style: context.text.bodySmall?.copyWith(color: fg),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: fg),
                    onPressed: _deactivate,
                    child: const Text('Deaktiviraj'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: context.colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 76),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: context.colors.primary),
                        const SizedBox(height: 4),
                        Text(label, textAlign: TextAlign.center, maxLines: 2, style: context.text.labelMedium),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          action(Icons.local_police_outlined, 'Pozovi 122', () => launchUrl(Uri.parse('tel:122'))),
          action(Icons.campaign_outlined, 'SOS alarm', () {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MorseAlarmScreen()));
          }),
          action(Icons.timer_outlined, 'Sigurnosni tajmer', widget.onOpenSafety),
          action(Icons.medical_information_outlined, 'Medicinska kartica', () {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MedicalCardScreen()));
          }),
        ],
      ),
    );
  }

  Widget _buildSosButton(double size) {
    final palette = context.palette;
    final color = switch (_buttonStatus) {
      SOSStatus.success => palette.success,
      SOSStatus.countdown => Color.lerp(palette.emergency, Colors.black, 0.25)!,
      _ => palette.emergency,
    };
    final semanticsLabel = switch (_buttonStatus) {
      SOSStatus.idle => 'Pošalji SOS poruku sa lokacijom svim hitnim kontaktima',
      SOSStatus.countdown => 'SOS se šalje za $_countdownLeft. Dodirnite za otkazivanje',
      SOSStatus.loading => 'Slanje SOS poruke',
      SOSStatus.success => 'SOS poruka je poslana',
      SOSStatus.error => 'Slanje nije uspjelo',
    };
    return Semantics(
      button: true,
      liveRegion: _buttonStatus != SOSStatus.idle,
      label: semanticsLabel,
      // Čitači ekrana: dvostruki dodir pokreće odbrojavanje koje se može otkazati.
      onTap: switch (_buttonStatus) {
        SOSStatus.idle => _startCountdown,
        SOSStatus.countdown => _cancelCountdown,
        _ => null,
      },
      excludeSemantics: true,
      child: Listener(
        onPointerDown: _onPointerDown,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerUp,
        child: SizedBox(
          width: size + 24,
          height: size + 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _hold,
                builder: (context, _) => SizedBox(
                  width: size + 20,
                  height: size + 20,
                  child: CircularProgressIndicator(
                    value: _buttonStatus == SOSStatus.countdown
                        ? _countdownLeft / countdownSeconds
                        : _hold.value,
                    strokeWidth: 8,
                    color: Color.lerp(palette.emergency, Colors.black, 0.35),
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _hold,
                builder: (context, child) => Transform.scale(
                  scale: 1 - _hold.value * 0.05,
                  child: child,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        spreadRadius: 10,
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Center(
                    child: FittedBox(
                      child: Padding(padding: const EdgeInsets.all(24), child: _buildButtonContent()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButtonContent() {
    switch (_buttonStatus) {
      case SOSStatus.countdown:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$_countdownLeft',
                style: const TextStyle(color: Colors.white, fontSize: 88, fontWeight: FontWeight.bold)),
            const Text('OTKAŽI',
                style: TextStyle(
                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          ],
        );
      case SOSStatus.loading:
        return const CircularProgressIndicator(color: Colors.white);
      case SOSStatus.success:
        return const Icon(Icons.check, color: Colors.white, size: 100);
      case SOSStatus.error:
        return const Icon(Icons.close, color: Colors.white, size: 100);
      default:
        return const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('SOS',
                style: TextStyle(
                    color: Colors.white, fontSize: 56, fontWeight: FontWeight.bold, letterSpacing: 2)),
            Text('DRŽI ZA SLANJE',
                style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          ],
        );
    }
  }
}
