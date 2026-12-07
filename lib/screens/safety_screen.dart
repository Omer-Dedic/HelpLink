import 'package:flutter/material.dart';

import '../main.dart' show ProtectionController;
import '../services/app_settings.dart';
import '../services/dead_mans_switch_service.dart';
import '../services/notification_service.dart';
import '../services/sms_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'morse_alarm_screen.dart';

class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final s = AppSettings.instance;
        return LargeTitlePage(
          title: 'Zaštita',
          subtitle: 'Funkcije koje rade i kada ne možete pozvati pomoć.',
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.list(
                children: [
                  const _DeadMansSwitchCard(),
                  _FallDetectionCard(settings: s),
                  _ToggleCard(
                    icon: Icons.volume_up_outlined,
                    title: 'Tajni okidač',
                    summary: '5 brzih pritisaka tipke za zvuk šalje tihi SOS.',
                    value: s.secretTrigger,
                    onChanged: (v) => s.setBool(PrefKeys.secretTrigger, v),
                    details: [
                      'Pritisnite tipku za pojačavanje ili smanjivanje zvuka 5 puta brzo zaredom (unutar 4 s).',
                      'Tihi SOS sa lokacijom se šalje bez alarma i bez gledanja u ekran - potvrda je kratka vibracija.',
                      'Ako je zvuk na maksimumu, koristite tipku za smanjivanje.',
                      'Najpouzdanije radi dok je HelpLink otvoren; u pozadini rad zavisi od uređaja - isprobajte unaprijed.',
                      if (context.isCupertino)
                        'iOS: radi dok je aplikacija otvorena, a poruka se mora potvrditi u aplikaciji Poruke.',
                    ],
                  ),
                  _ToggleCard(
                    icon: Icons.share_location_outlined,
                    title: 'Kontinuirano SMS praćenje',
                    summary: SmsService.supportsSilentSms
                        ? 'Nakon SOS-a nova lokacija svakih 5 min dok se krećete.'
                        : 'Nije dostupno na iOS-u.',
                    value: s.smsTracking && SmsService.supportsSilentSms,
                    onChanged: SmsService.supportsSilentSms
                        ? (v) => s.setBool(PrefKeys.smsTracking, v)
                        : null,
                    details: [
                      SmsService.supportsSilentSms
                          ? 'Nakon slanja SOS-a, dok ga ne deaktivirate, aplikacija svakih 5 minuta šalje novu lokaciju ako ste se pomjerili više od 30 m.'
                          : 'Apple ne dozvoljava aplikacijama automatsko slanje SMS-a, pa praćenje na iOS-u nije moguće.',
                    ],
                  ),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle(icon: Icons.campaign_outlined, title: 'Zvučni i svjetlosni SOS'),
                        const SizedBox(height: 6),
                        Text(
                          'Glasan alarm i blicanje lampe u Morse SOS ritmu (··· ‒‒‒ ···) za spasioce u mraku ili ruševinama.',
                          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: context.palette.emergency,
                              foregroundColor: context.palette.onEmergency,
                            ),
                            icon: const Icon(Icons.campaign),
                            label: const Text('Pokreni SOS alarm'),
                            onPressed: () => Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => const MorseAlarmScreen())),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Otvara detaljno objašnjenje u donjem listu (umjesto dugog teksta u kartici).
void _showHowItWorks(BuildContext context, String title, List<String> points) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.text.titleLarge),
            const SizedBox(height: 12),
            for (final p in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 10),
                      child: Icon(Icons.circle, size: 6, color: context.colors.primary),
                    ),
                    Expanded(child: Text(p, style: context.text.bodyLarge)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _HowItWorksButton extends StatelessWidget {
  final String title;
  final List<String> points;
  const _HowItWorksButton({required this.title, required this.points});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
        icon: const Icon(Icons.info_outline, size: 18),
        label: const Text('Kako radi?'),
        onPressed: () => _showHowItWorks(context, title, points),
      ),
    );
  }
}

/// Kartica sa prekidačem, kratkim opisom i linkom "Kako radi?".
class _ToggleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String summary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final List<String> details;

  const _ToggleCard({
    required this.icon,
    required this.title,
    required this.summary,
    required this.value,
    required this.onChanged,
    required this.details,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            icon: icon,
            title: title,
            trailing: AppSwitch(value: value, onChanged: onChanged, semanticLabel: title),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36, top: 2),
            child: Text(summary,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: _HowItWorksButton(title: title, points: details),
          ),
        ],
      ),
    );
  }
}

class _FallDetectionCard extends StatelessWidget {
  final AppSettings settings;
  const _FallDetectionCard({required this.settings});

  @override
  Widget build(BuildContext context) {
    final s = settings;
    const title = 'Detekcija pada i udarca';
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            icon: Icons.personal_injury_outlined,
            title: title,
            trailing: AppSwitch(
              value: s.fallDetection,
              semanticLabel: title,
              onChanged: (v) async {
                // Obavještenje o padu se prikazuje i na zaključanom ekranu.
                if (v) await NotificationService.requestPermission();
                await s.setBool(PrefKeys.fallDetection, v);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36, top: 2),
            child: Text('Nakon pada 15 s odbrojavanja, zatim se lokacija šalje kontaktima.',
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          ),
          if (s.fallDetection) ...[
            const SizedBox(height: 12),
            Text('Osjetljivost', style: context.text.labelLarge),
            const SizedBox(height: 6),
            AppSegmented<int>(
              segments: const {0: 'Niska', 1: 'Srednja', 2: 'Visoka'},
              selected: s.fallSensitivity,
              onChanged: s.setFallSensitivity,
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            children: [
              const _HowItWorksButton(title: title, points: [
                'Akcelerometar i žiroskop prepoznaju pad ili nagli udarac.',
                'Pokreće se odbrojavanje od 15 s uz vibraciju i zvuk.',
                'Ako ga ne otkažete, lokacija se automatski šalje vašim kontaktima.',
                'Veća osjetljivost reaguje i na slabije udarce, ali češće lažno.',
              ]),
              TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('Testiraj (bez slanja)'),
                onPressed: () => ProtectionController.instance.openFallCountdown('Detektovan pad', test: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeadMansSwitchCard extends StatefulWidget {
  const _DeadMansSwitchCard();

  @override
  State<_DeadMansSwitchCard> createState() => _DeadMansSwitchCardState();
}

class _DeadMansSwitchCardState extends State<_DeadMansSwitchCard> {
  static const presets = [15, 30, 60, 120, 240];
  int _minutes = 60;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    final dms = DeadMansSwitchService.instance;
    _minutes = dms.durationMinutes;
    _selected.addAll(dms.selectedPhones);
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String _label(int m) => m < 60 ? '$m min' : '${m ~/ 60} h';

  Future<void> _customDuration() async {
    final c = TextEditingController();
    final v = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Trajanje tajmera'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: appInput('Minute (1-1440)', Icons.timer_outlined),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
          TextButton(
              onPressed: () => Navigator.pop(context, int.tryParse(c.text.trim())),
              child: const Text('Postavi')),
        ],
      ),
    );
    c.dispose();
    if (v != null && v >= 1 && v <= 24 * 60) setState(() => _minutes = v);
  }

  Future<void> _arm() async {
    final settings = AppSettings.instance;
    if (settings.phones.isEmpty) {
      showFeedback(context, 'Prvo dodajte hitne kontakte u Profilu.', isError: true);
      return;
    }
    if (!settings.hasPin) {
      final pin = await askNewPin(context, title: 'Postavite PIN za tajmer');
      if (pin == null) return;
      await settings.setPin(pin);
    }
    // Podsjetnik 5 min prije isteka dolazi kao obavještenje.
    await NotificationService.requestPermission();
    final phones = _selected.where(settings.phones.contains).toList();
    await DeadMansSwitchService.instance.arm(_minutes, phones);
  }

  Future<void> _disarm() async {
    final check = await askPin(context, title: 'PIN - sigurna sam');
    if (check == null) return;
    await DeadMansSwitchService.instance.disarm(duress: check == PinCheck.duress);
    if (mounted) showFeedback(context, 'Tajmer je zaustavljen.');
  }

  Future<void> _extend() async {
    final check = await askPin(context, title: 'PIN za produženje');
    if (check == null) return;
    if (check == PinCheck.duress) {
      await DeadMansSwitchService.instance.disarm(duress: true);
      if (mounted) showFeedback(context, 'Tajmer je zaustavljen.');
      return;
    }
    await DeadMansSwitchService.instance.extend(_minutes);
    if (mounted) showFeedback(context, 'Tajmer je produžen za ${_label(_minutes)}.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([DeadMansSwitchService.instance, AppSettings.instance]),
      builder: (context, _) {
        final dms = DeadMansSwitchService.instance;
        final contacts = AppSettings.instance.contacts;
        final palette = context.palette;
        final armed = dms.isArmed;
        final fg = armed ? palette.onEmergencyContainer : null;
        return SectionCard(
          color: armed ? palette.emergencyContainer : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(icon: Icons.timer_outlined, title: 'Sigurnosni tajmer', iconColor: fg),
              const SizedBox(height: 6),
              if (armed) ...[
                Center(
                  child: Semantics(
                    liveRegion: true,
                    label: 'Preostalo vrijeme ${_fmt(dms.remaining)}',
                    excludeSemantics: true,
                    child: Text(_fmt(dms.remaining),
                        style: context.text.displayMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: fg,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                ),
                Center(
                  child: Text('Ako do isteka ne unesete PIN, lokacija se šalje kontaktima.',
                      textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: fg)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.success,
                          foregroundColor: palette.onSuccess,
                        ),
                        onPressed: _disarm,
                        child: const Text('Sigurna sam'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: fg, side: BorderSide(color: fg!)),
                        onPressed: _extend,
                        child: Text('Produži ${_label(_minutes)}'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Text(
                    'Pokrenite prije rizične situacije (sastanak, put kući). Ako ne potvrdite PIN-om da ste dobro, '
                    'posljednja poznata lokacija se šalje kontaktima.',
                    style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Trajanje', style: context.text.labelLarge),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final p in presets)
                      ChoiceChip(
                        label: Text(_label(p)),
                        selected: _minutes == p,
                        onSelected: (_) => setState(() => _minutes = p),
                      ),
                    ChoiceChip(
                      label: Text(presets.contains(_minutes) ? 'Drugo...' : '$_minutes min'),
                      selected: !presets.contains(_minutes),
                      onSelected: (_) => _customDuration(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Kome poslati', style: context.text.labelLarge),
                Text('Ništa odabrano = svim kontaktima',
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                const SizedBox(height: 6),
                if (contacts.isEmpty)
                  Text('Nema kontakata - dodajte ih u Profilu.',
                      style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant))
                else
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in contacts)
                        FilterChip(
                          label: Text(c.name),
                          selected: _selected.contains(c.phone),
                          onSelected: (v) => setState(() {
                            v ? _selected.add(c.phone) : _selected.remove(c.phone);
                          }),
                        ),
                    ],
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: Text('Pokreni tajmer (${_label(_minutes)})'),
                    onPressed: _arm,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
