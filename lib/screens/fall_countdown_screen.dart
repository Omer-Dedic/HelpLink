import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/morse_alarm_service.dart';
import '../services/notification_service.dart';
import '../services/sos_service.dart';
import '../theme/app_theme.dart';

/// Odbrojavanje od 15 sekundi nakon detekcije pada/udarca.
/// Ako korisnica ne otkaže, SOS se automatski šalje sa lokacijom.
class FallCountdownScreen extends StatefulWidget {
  static const int seconds = 15;

  final String reason;
  final bool test;

  const FallCountdownScreen({super.key, required this.reason, this.test = false});

  @override
  State<FallCountdownScreen> createState() => _FallCountdownScreenState();
}

class _FallCountdownScreenState extends State<FallCountdownScreen> {
  int _left = FallCountdownScreen.seconds;
  Timer? _timer;
  bool _sending = false;
  String? _result;
  bool _resultIsError = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.vibrate();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    setState(() => _left--);
    HapticFeedback.heavyImpact();
    Beeper.beep();
    if (_left <= 0) _send();
  }

  Future<void> _send() async {
    _timer?.cancel();
    if (_sending || _result != null) return;
    setState(() => _sending = true);
    await NotificationService.cancelFallAlert();

    if (widget.test) {
      setState(() {
        _sending = false;
        _result = 'Test završen. U stvarnoj situaciji SOS bi sada bio poslan vašim kontaktima.';
      });
      return;
    }

    final outcome = await SosService.instance.trigger(reason: SosReason.fall);
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (outcome) {
        case SosOutcome.sent:
          _result = 'SOS je poslan. Kontakti su dobili vašu lokaciju.';
          break;
        case SosOutcome.noContacts:
          _result = 'Nema unesenih kontakata. Pozovite 122 (policija) ili 124 (hitna) ako trebate pomoć.';
          _resultIsError = true;
          break;
        case SosOutcome.failed:
          _result = 'Slanje nije uspjelo. Pozovite 122 ili 124.';
          _resultIsError = true;
          break;
      }
    });
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    await NotificationService.cancelFallAlert();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = _result != null;
    return PopScope(
      canPop: done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !done) _cancel();
      },
      child: Scaffold(
        backgroundColor: done
            ? (_resultIsError ? const Color(0xFF424242) : context.palette.success)
            : context.palette.emergency,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                Icon(done ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                    color: Colors.white, size: 64),
                const SizedBox(height: 12),
                Text(
                  widget.test ? 'TEST: ${widget.reason}' : widget.reason,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (!done)
                  const Text(
                    'Ako ste dobro, otkažite. U suprotnom vaša lokacija se šalje kontaktima.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                const Spacer(),
                if (_sending)
                  const CircularProgressIndicator(color: Colors.white)
                else if (done)
                  Text(_result!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 20))
                else
                  Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 6),
                    ),
                    alignment: Alignment.center,
                    child: Semantics(
                      liveRegion: true,
                      label: 'Slanje za $_left sekundi',
                      excludeSemantics: true,
                      child: Text('$_left',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 90, fontWeight: FontWeight.bold)),
                    ),
                  ),
                const Spacer(),
                if (!done && !_sending) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 72,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(36)),
                      ),
                      onPressed: _cancel,
                      child: Text('DOBRO SAM - OTKAŽI',
                          style: TextStyle(
                              color: context.palette.emergency, fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white, width: 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                      ),
                      onPressed: _send,
                      child: const Text('TREBAM POMOĆ - POŠALJI ODMAH',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
                if (done)
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Zatvori', style: TextStyle(color: Colors.black87, fontSize: 18)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
