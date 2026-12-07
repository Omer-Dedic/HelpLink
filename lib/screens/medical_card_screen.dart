import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_settings.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Prikaz medicinske kartice - čitljiv za spasioce.
class MedicalCardScreen extends StatelessWidget {
  const MedicalCardScreen({super.key});

  void _edit(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MedicalEditScreen()));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final m = AppSettings.instance.medical;
        Widget row(String label, String value, {bool big = false}) {
          if (value.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Semantics(
              label: '$label: $value',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.toUpperCase(),
                      style: context.text.labelSmall?.copyWith(
                          color: context.colors.primary, fontWeight: FontWeight.bold, letterSpacing: 1)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: big
                          ? context.text.displaySmall?.copyWith(fontWeight: FontWeight.bold)
                          : context.text.titleMedium),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Medicinska kartica'),
            actions: [
              if (!m.isEmpty)
                IconButton(tooltip: 'Uredi karticu', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context)),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SectionCard(
                child: m.isEmpty
                    ? Column(
                        children: [
                          Icon(Icons.medical_information_outlined, size: 56, color: context.colors.primary),
                          const SizedBox(height: 10),
                          Text('Kartica je prazna', style: context.text.titleLarge),
                          const SizedBox(height: 6),
                          Text(
                            'Unesite krvnu grupu, alergije, hronične bolesti i terapiju kako bi spasioci imali ključne informacije.',
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(onPressed: () => _edit(context), child: const Text('Popuni karticu')),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.local_hospital, color: context.palette.emergency, size: 28),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text('ICE - U SLUČAJU NUŽDE',
                                    style: context.text.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.bold, color: context.palette.emergency)),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          row('Ime i prezime', m.fullName),
                          row('Krvna grupa', m.bloodType, big: true),
                          row('Alergije', m.allergies),
                          row('Hronične bolesti', m.chronicConditions),
                          row('Terapija / lijekovi', m.medications),
                          row('Napomena', m.notes),
                          row('Kontakt u nuždi', m.iceContact),
                        ],
                      ),
              ),
              if (context.isCupertino)
                const _IosMedicalIdCard()
              else
                SectionCard(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(
                        icon: Icons.lock_outline,
                        title: 'Prikaži na zaključanom ekranu',
                        trailing: AppSwitch(
                          value: m.showOnLockScreen,
                          semanticLabel: 'Prikaži na zaključanom ekranu',
                          onChanged: m.isEmpty
                              ? null
                              : (v) async {
                                  final updated = m.copyWith(showOnLockScreen: v);
                                  await AppSettings.instance.saveMedical(updated);
                                  await NotificationService.requestPermission();
                                  await NotificationService.syncMedicalCard(updated);
                                },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(36, 2, 8, 8),
                        child: Text(
                          'Kartica je stalna notifikacija vidljiva bez otključavanja. U postavkama obavještenja '
                          'dozvolite prikaz sadržaja na zaključanom ekranu.\n\n'
                          'Savjet: popunite i "Informacije za hitne slučajeve" u postavkama telefona '
                          '(Sigurnost i hitni slučajevi) - spasioci ih znaju pronaći.',
                          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// iOS ne dozvoljava stalne notifikacije, pa umjesto toga upućujemo na
/// Medical ID u aplikaciji Zdravlje - vidljiv je sa zaključanog ekrana (Hitno -> Medical ID).
class _IosMedicalIdCard extends StatelessWidget {
  const _IosMedicalIdCard();

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(icon: Icons.favorite_border, title: 'Medical ID na zaključanom ekranu'),
          Padding(
            padding: const EdgeInsets.fromLTRB(36, 4, 0, 12),
            child: Text(
              'Na iPhoneu spasioci vide Medical ID sa zaključanog ekrana (Hitno -> Medical ID). '
              'Prepišite ove podatke u aplikaciju Zdravlje i uključite "Prikaži kada je zaključano".',
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Otvori Zdravlje'),
              onPressed: () async {
                final ok = await launchUrl(Uri.parse('x-apple-health://'));
                if (!ok && context.mounted) {
                  showFeedback(context, 'Otvorite aplikaciju Zdravlje -> profil -> Medical ID.', isError: true);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class MedicalEditScreen extends StatefulWidget {
  const MedicalEditScreen({super.key});

  @override
  State<MedicalEditScreen> createState() => _MedicalEditScreenState();
}

class _MedicalEditScreenState extends State<MedicalEditScreen> {
  static const bloodTypes = ['', '0+', '0-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'Nepoznato'];

  late final TextEditingController _name;
  late final TextEditingController _allergies;
  late final TextEditingController _chronic;
  late final TextEditingController _meds;
  late final TextEditingController _notes;
  late final TextEditingController _ice;
  late String _blood;

  @override
  void initState() {
    super.initState();
    final m = AppSettings.instance.medical;
    _name = TextEditingController(text: m.fullName);
    _allergies = TextEditingController(text: m.allergies);
    _chronic = TextEditingController(text: m.chronicConditions);
    _meds = TextEditingController(text: m.medications);
    _notes = TextEditingController(text: m.notes);
    _ice = TextEditingController(text: m.iceContact);
    _blood = bloodTypes.contains(m.bloodType) ? m.bloodType : '';
  }

  @override
  void dispose() {
    for (final c in [_name, _allergies, _chronic, _meds, _notes, _ice]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final old = AppSettings.instance.medical;
    final info = MedicalInfo(
      fullName: _name.text.trim(),
      bloodType: _blood,
      allergies: _allergies.text.trim(),
      chronicConditions: _chronic.text.trim(),
      medications: _meds.text.trim(),
      notes: _notes.text.trim(),
      iceContact: _ice.text.trim(),
      showOnLockScreen: old.showOnLockScreen,
    );
    await AppSettings.instance.saveMedical(info);
    await NotificationService.syncMedicalCard(info);
    if (!mounted) return;
    showFeedback(context, 'Medicinska kartica je sačuvana.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, IconData icon, {String? hint, int lines = 1}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            minLines: 1,
            maxLines: lines,
            textCapitalization: TextCapitalization.sentences,
            decoration: appInput(label, icon, hint: hint),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Uredi karticu'),
        actions: [TextButton(onPressed: _save, child: const Text('Sačuvaj'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          field(_name, 'Ime i prezime', Icons.badge_outlined),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _blood,
              decoration: appInput('Krvna grupa', Icons.bloodtype_outlined),
              items: bloodTypes
                  .map((b) => DropdownMenuItem(value: b, child: Text(b.isEmpty ? 'Nije odabrano' : b)))
                  .toList(),
              onChanged: (v) => setState(() => _blood = v ?? ''),
            ),
          ),
          field(_allergies, 'Alergije', Icons.warning_amber_outlined, hint: 'npr. penicilin', lines: 3),
          field(_chronic, 'Hronične bolesti', Icons.monitor_heart_outlined, hint: 'npr. dijabetes', lines: 3),
          field(_meds, 'Terapija i lijekovi', Icons.medication_outlined, lines: 3),
          field(_notes, 'Napomena', Icons.notes, hint: 'trudnoća, implantati...', lines: 3),
          field(_ice, 'Kontakt u nuždi', Icons.contact_phone_outlined, hint: 'ime i broj'),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Sačuvaj')),
        ],
      ),
    );
  }
}
