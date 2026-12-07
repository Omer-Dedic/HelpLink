import 'dart:async';

import 'package:flutter/services.dart';
import 'package:volume_controller/volume_controller.dart';

/// Tajni okidač: 5 pritisaka tipke za pojačavanje/smanjivanje zvuka
/// u roku od 4 sekunde šalje tihi SOS - bez gledanja u ekran.
///
/// Izvori događaja:
///  * HardwareKeyboard - tipke za zvuk dok je aplikacija na ekranu (Android)
///  * VolumeController - promjena jačine zvuka i dok je aplikacija u pozadini
///    ili je ekran zaključan (dok proces radi, uz foreground servis)
/// Jedan fizički pritisak može izazvati oba događaja, zato se događaji
/// unutar 150 ms broje kao jedan.
class SecretTriggerService {
  SecretTriggerService._();
  static final SecretTriggerService instance = SecretTriggerService._();

  static const requiredPresses = 5;
  static const window = Duration(seconds: 4);
  static const _dedupe = Duration(milliseconds: 150);

  void Function()? onTriggered;

  final List<DateTime> _presses = [];
  DateTime _lastEvent = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<double>? _volumeSub;
  bool _running = false;

  bool get isRunning => _running;

  void start() {
    if (_running) return;
    _running = true;
    HardwareKeyboard.instance.addHandler(_onKey);
    try {
      VolumeController.instance.showSystemUI = true;
      _volumeSub = VolumeController.instance.addListener(
        (_) => _register(),
        fetchInitialVolume: false,
      );
    } catch (_) {}
  }

  void stop() {
    if (!_running) return;
    _running = false;
    HardwareKeyboard.instance.removeHandler(_onKey);
    _volumeSub?.cancel();
    _volumeSub = null;
    _presses.clear();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.audioVolumeUp ||
            event.logicalKey == LogicalKeyboardKey.audioVolumeDown)) {
      _register();
    }
    // false = sistem i dalje mijenja jačinu zvuka (ništa ne odaje okidač)
    return false;
  }

  void _register() {
    final now = DateTime.now();
    if (now.difference(_lastEvent) < _dedupe) return;
    _lastEvent = now;
    _presses.add(now);
    _presses.removeWhere((t) => now.difference(t) > window);
    if (_presses.length >= requiredPresses) {
      _presses.clear();
      onTriggered?.call();
    }
  }
}
