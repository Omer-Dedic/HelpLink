import 'package:flutter/material.dart';

import '../services/morse_alarm_service.dart';
import '../theme/app_theme.dart';

/// Zvučni i svjetlosni SOS signal (... --- ...).
/// Ekran blica bijelo/crno, LED lampa blica, zvuk je na maksimalnoj jačini.
class MorseAlarmScreen extends StatefulWidget {
  const MorseAlarmScreen({super.key});

  @override
  State<MorseAlarmScreen> createState() => _MorseAlarmScreenState();
}

class _MorseAlarmScreenState extends State<MorseAlarmScreen> {
  final _alarm = MorseAlarmService.instance;
  bool _sound = true;
  bool _torch = true;

  @override
  void initState() {
    super.initState();
    _alarm.start(sound: _sound, torch: _torch);
  }

  @override
  void dispose() {
    _alarm.stop();
    super.dispose();
  }

  Future<void> _restart() async {
    await _alarm.stop();
    await _alarm.start(sound: _sound, torch: _torch);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _alarm,
      builder: (context, _) {
        final on = _alarm.lightOn;
        final fg = on ? Colors.black : Colors.white;
        return Scaffold(
          backgroundColor: on ? Colors.white : Colors.black,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text('SOS  ··· ‒‒‒ ···',
                      style: TextStyle(color: fg, fontSize: 30, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Signal za spasioce: zvuk maksimalne jačine i blicanje lampe u SOS ritmu. '
                    'Ekran treperi - ne gledajte u njega ako ste osjetljivi na bljeskanje.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: fg.withValues(alpha: 0.7)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilterChip(
                        label: const Text('Zvuk'),
                        selected: _sound,
                        onSelected: (v) {
                          setState(() => _sound = v);
                          _restart();
                        },
                      ),
                      const SizedBox(width: 10),
                      FilterChip(
                        label: const Text('Lampa'),
                        selected: _torch,
                        onSelected: (v) {
                          setState(() => _torch = v);
                          _restart();
                        },
                      ),
                    ],
                  ),
                  const Spacer(),
                  Icon(Icons.flashlight_on, size: 120, color: on ? context.palette.emergency : Colors.white24),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 72,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.palette.emergency,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(36)),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('ZAUSTAVI ALARM',
                          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
