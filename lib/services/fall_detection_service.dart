import 'dart:async';
import 'dart:math';

import 'package:sensors_plus/sensors_plus.dart';

/// Detekcija pada i naglog udarca pomoću akcelerometra i žiroskopa.
///
/// Algoritam:
///  1. Pad: kratka faza slobodnog pada (ukupno ubrzanje < 0,45 g)
///     nakon koje u roku od 1 s slijedi udarac iznad praga.
///  2. Udarac uz rotaciju: udarac iznad praga dok žiroskop bilježi naglo
///     okretanje telefona (> 3 rad/s) - tipično za pad iz ruke/džepa ili sudar.
///  3. Jak udarac: ubrzanje iznad visokog praga bez obzira na prethodne faze.
class FallDetectionService {
  FallDetectionService._();
  static final FallDetectionService instance = FallDetectionService._();

  /// Pozvano kada je detektovan pad/udarac. Argument je opis događaja.
  void Function(String reason)? onDetected;

  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  DateTime? _freeFallStart;
  DateTime? _freeFallEnd;
  double _gyroPeak = 0;
  DateTime _gyroPeakAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastTrigger = DateTime.fromMillisecondsSinceEpoch(0);

  double _impactG = 2.6;
  double _hardImpactG = 5.0;

  bool get isRunning => _accSub != null;

  /// [sensitivity]: 0 = niska, 1 = srednja, 2 = visoka
  void start(int sensitivity) {
    switch (sensitivity) {
      case 0:
        _impactG = 3.2;
        _hardImpactG = 6.0;
        break;
      case 2:
        _impactG = 2.2;
        _hardImpactG = 4.0;
        break;
      default:
        _impactG = 2.6;
        _hardImpactG = 5.0;
    }
    if (isRunning) return;
    _accSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(_onAccelerometer, onError: (_) {});
    _gyroSub = gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(_onGyroscope, onError: (_) {});
  }

  void stop() {
    _accSub?.cancel();
    _gyroSub?.cancel();
    _accSub = null;
    _gyroSub = null;
    _freeFallStart = null;
    _freeFallEnd = null;
  }

  void _onGyroscope(GyroscopeEvent e) {
    final now = DateTime.now();
    final magnitude = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (magnitude > _gyroPeak || now.difference(_gyroPeakAt).inMilliseconds > 800) {
      _gyroPeak = magnitude;
      _gyroPeakAt = now;
    }
  }

  void _onAccelerometer(AccelerometerEvent e) {
    final now = DateTime.now();
    final g = sqrt(e.x * e.x + e.y * e.y + e.z * e.z) / 9.80665;

    if (g < 0.45) {
      _freeFallStart ??= now;
      _freeFallEnd = now;
    } else if (_freeFallEnd != null && now.difference(_freeFallEnd!).inMilliseconds > 1200) {
      _freeFallStart = null;
      _freeFallEnd = null;
    }

    final recentFreeFall = _freeFallStart != null &&
        _freeFallEnd != null &&
        _freeFallEnd!.difference(_freeFallStart!).inMilliseconds >= 60 &&
        now.difference(_freeFallEnd!).inMilliseconds <= 1000;
    final recentRotation =
        now.difference(_gyroPeakAt).inMilliseconds < 800 && _gyroPeak > 3.0;

    String? reason;
    if (g >= _impactG && recentFreeFall) {
      reason = 'Detektovan pad';
    } else if (g >= _impactG && recentRotation) {
      reason = 'Detektovan udarac uz naglo okretanje';
    } else if (g >= _hardImpactG) {
      reason = 'Detektovan snažan udarac';
    }

    if (reason != null && now.difference(_lastTrigger).inSeconds > 30) {
      _lastTrigger = now;
      _freeFallStart = null;
      _freeFallEnd = null;
      onDetected?.call(reason);
    }
  }
}
