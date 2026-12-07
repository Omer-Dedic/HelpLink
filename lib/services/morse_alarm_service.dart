import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:torch_light/torch_light.dart';
import 'package:volume_controller/volume_controller.dart';

/// Generator zvuka (WAV u memoriji) - nisu potrebni audio fajlovi.
class ToneGenerator {
  static const sampleRate = 22050;
  static const frequency = 2900.0; // frekvencija koju zvučnici telefona najglasnije reprodukuju

  /// [segments]: lista (zvuk uključen?, trajanje u ms)
  static Uint8List buildWav(List<(bool, int)> segments) {
    final totalMs = segments.fold<int>(0, (s, e) => s + e.$2);
    final totalSamples = (sampleRate * totalMs / 1000).round();
    final pcm = Int16List(totalSamples);
    var index = 0;
    const fade = 110; // ~5 ms bez "klikova"
    for (final (on, ms) in segments) {
      final n = (sampleRate * ms / 1000).round();
      for (var i = 0; i < n && index < totalSamples; i++, index++) {
        if (!on) continue;
        final t = index / sampleRate;
        // Sinus blago "odsječen" -> oštriji, glasniji zvuk alarma
        var v = sin(2 * pi * frequency * t) * 1.6;
        v = v.clamp(-1.0, 1.0).toDouble();
        var env = 1.0;
        if (i < fade) env = i / fade;
        if (n - i < fade) env = (n - i) / fade;
        pcm[index] = (v * env * 32000).round();
      }
    }
    return _wrapWav(pcm);
  }

  static Uint8List beep(int ms) => buildWav([(true, ms)]);

  static Uint8List _wrapWav(Int16List pcm) {
    final dataBytes = pcm.lengthInBytes;
    final header = ByteData(44);
    void str(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        header.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    header.setUint32(4, 36 + dataBytes, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, 1, Endian.little); // mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    str(36, 'data');
    header.setUint32(40, dataBytes, Endian.little);

    final out = BytesBuilder();
    out.add(header.buffer.asUint8List());
    out.add(pcm.buffer.asUint8List(pcm.offsetInBytes, dataBytes));
    return out.toBytes();
  }
}

/// SOS u Morseovom kodu ( ... --- ... ) - zvuk maksimalne jačine + blicanje
/// LED lampe i ekrana, za privlačenje pažnje spasilaca u mraku ili ruševinama.
class MorseAlarmService extends ChangeNotifier {
  MorseAlarmService._();
  static final MorseAlarmService instance = MorseAlarmService._();

  static const int dot = 200;
  static const int dash = dot * 3;
  static const int gap = dot;
  static const int letterGap = dot * 3;
  static const int wordGap = dot * 7;

  static List<(bool, int)> get sosPattern {
    List<(bool, int)> letter(List<int> marks) {
      final out = <(bool, int)>[];
      for (var i = 0; i < marks.length; i++) {
        out.add((true, marks[i]));
        if (i < marks.length - 1) out.add((false, gap));
      }
      return out;
    }

    return [
      ...letter([dot, dot, dot]),
      (false, letterGap),
      ...letter([dash, dash, dash]),
      (false, letterGap),
      ...letter([dot, dot, dot]),
      (false, wordGap),
    ];
  }

  bool active = false;
  bool lightOn = false;
  bool useSound = true;
  bool useTorch = true;

  AudioPlayer? _player;
  bool _torchAvailable = false;
  double? _previousVolume;
  int _session = 0;

  Future<void> start({bool sound = true, bool torch = true}) async {
    if (active) return;
    active = true;
    useSound = sound;
    useTorch = torch;
    final session = ++_session;
    notifyListeners();

    if (useTorch) {
      try {
        _torchAvailable = await TorchLight.isTorchAvailable();
      } catch (_) {
        _torchAvailable = false;
      }
    }

    if (useSound) {
      try {
        _previousVolume = await VolumeController.instance.getVolume();
        VolumeController.instance.showSystemUI = false;
        await VolumeController.instance.setVolume(1.0);
        VolumeController.instance.showSystemUI = true;
      } catch (_) {}
      try {
        _player = AudioPlayer();
        await _player!.setReleaseMode(ReleaseMode.stop);
        await _player!.setVolume(1.0);
        await _player!.setSource(BytesSource(ToneGenerator.buildWav(sosPattern), mimeType: 'audio/wav'));
      } catch (_) {
        _player = null;
      }
    }

    _runLoop(session);
  }

  Future<void> _runLoop(int session) async {
    final pattern = sosPattern;
    while (active && session == _session) {
      // Zvuk ciklusa kreće ispočetka -> svjetlo i zvuk ostaju usklađeni.
      final player = _player;
      if (player != null) {
        try {
          await player.stop();
          await player.resume();
        } catch (_) {}
      }
      for (final (on, ms) in pattern) {
        if (!active || session != _session) break;
        await _setLight(on);
        await Future<void>.delayed(Duration(milliseconds: ms));
      }
    }
    await _setLight(false);
  }

  Future<void> _setLight(bool on) async {
    if (lightOn == on) return;
    lightOn = on;
    notifyListeners();
    if (!_torchAvailable) return;
    try {
      if (on) {
        await TorchLight.enableTorch();
      } else {
        await TorchLight.disableTorch();
      }
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!active) return;
    active = false;
    _session++;
    notifyListeners();
    try {
      await _player?.stop();
      await _player?.dispose();
    } catch (_) {}
    _player = null;
    await _setLight(false);
    try {
      await TorchLight.disableTorch();
    } catch (_) {}
    if (_previousVolume != null) {
      try {
        VolumeController.instance.showSystemUI = false;
        await VolumeController.instance.setVolume(_previousVolume!);
        VolumeController.instance.showSystemUI = true;
      } catch (_) {}
      _previousVolume = null;
    }
  }
}

/// Kratki zvučni signal za odbrojavanje kod detekcije pada.
class Beeper {
  static AudioPlayer? _player;
  static Uint8List? _beep;

  static Future<void> beep() async {
    try {
      _beep ??= ToneGenerator.beep(180);
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.play(BytesSource(_beep!, mimeType: 'audio/wav'), volume: 1.0);
    } catch (_) {}
  }

  static Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}
