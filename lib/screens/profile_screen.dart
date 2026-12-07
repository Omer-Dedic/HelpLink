import 'dart:io';

import 'package:flutter/material.dart';

import '../services/app_settings.dart';
import '../services/background_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/contact_dialog.dart';
import 'medical_card_screen.dart';

enum _DuressChoice { change, remove }

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const maxContacts = maxEmergencyContacts;

  Future<void> _editMessage(BuildContext context) async {
    final c = TextEditingController(text: AppSettings.instance.sosMessage);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('SOS poruka'),
        content: TextField(
          controller: c,
          maxLines: 3,
          maxLength: 120,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: appInput('Tekst poruke', Icons.sms_outlined, hint: 'npr. Trebam pomoć, nazovi policiju!'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('Sačuvaj')),
        ],
      ),
    );
    c.dispose();
    if (result != null) {
      await AppSettings.instance.saveMessage(result);
      if (context.mounted) showFeedback(context, 'SOS poruka je sačuvana.');
    }
  }

  Future<void> _changePin(BuildContext context) async {
    final settings = AppSettings.instance;
    if (settings.hasPin) {
      final check = await askPin(context, title: 'Trenutni PIN');
      if (check != PinCheck.ok || !context.mounted) return;
    }
    final pin = await askNewPin(context, title: settings.hasPin ? 'Promijeni PIN' : 'Postavi PIN');
    if (pin == null) return;
    await settings.setPin(pin);
    if (context.mounted) showFeedback(context, 'PIN je sačuvan.');
  }

  Future<void> _changeDuressPin(BuildContext context) async {
    final settings = AppSettings.instance;
    if (!settings.hasPin) {
      showFeedback(context, 'Prvo postavite glavni PIN.', isError: true);
      return;
    }
    final check = await askPin(context, title: 'Potvrdi glavnim PIN-om');
    if (check != PinCheck.ok || !context.mounted) return;
    if (settings.hasDuressPin) {
      final choice = await showAdaptiveDialog<_DuressChoice>(
        context: context,
        builder: (c) => AlertDialog.adaptive(
          title: const Text('PIN pod prisilom'),
          content: const Text('Želite li promijeniti ili ukloniti PIN pod prisilom?'),
          actions: [
            adaptiveAction(c, label: 'Otkaži', onPressed: () => Navigator.pop(c)),
            adaptiveAction(c,
                label: 'Ukloni', destructive: true, onPressed: () => Navigator.pop(c, _DuressChoice.remove)),
            adaptiveAction(c,
                label: 'Promijeni', isDefault: true, onPressed: () => Navigator.pop(c, _DuressChoice.change)),
          ],
        ),
      );
      if (choice == null || !context.mounted) return;
      if (choice == _DuressChoice.remove) {
        await settings.setDuressPin(null);
        if (context.mounted) showFeedback(context, 'PIN pod prisilom je uklonjen.');
        return;
      }
    }
    final pin = await askNewPin(context, title: 'PIN pod prisilom');
    if (pin == null || !context.mounted) return;
    if ((await settings.checkPin(pin)) == PinCheck.ok) {
      if (context.mounted) {
        showFeedback(context, 'PIN pod prisilom mora biti različit od glavnog PIN-a.', isError: true);
      }
      return;
    }
    await settings.setDuressPin(pin);
    if (context.mounted) showFeedback(context, 'PIN pod prisilom je sačuvan.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final s = AppSettings.instance;
        final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
        Widget done(bool ok) => ok
            ? Icon(Icons.check_circle, color: context.palette.success, semanticLabel: 'Postavljeno')
            : const Icon(Icons.chevron_right);
        return LargeTitlePage(
          title: 'Profil',
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.list(
                children: [
                  SectionCard(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionTitle(
                          icon: Icons.contacts_outlined,
                          title: 'Hitni kontakti (${s.contacts.length}/$maxContacts)',
                          trailing: s.contacts.length < maxContacts
                              ? IconButton(
                                  tooltip: 'Dodaj kontakt',
                                  icon: const Icon(Icons.person_add_alt_1),
                                  color: context.colors.primary,
                                  onPressed: () => editEmergencyContact(context),
                                )
                              : null,
                        ),
                        if (s.contacts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(36, 4, 8, 8),
                            child: Text('Dodajte osobe od povjerenja koje će primiti SOS poruke.', style: muted),
                          ),
                        for (var i = 0; i < s.contacts.length; i++)
                          Dismissible(
                            key: ValueKey('contact-$i-${s.contacts[i].phone}'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              decoration: BoxDecoration(
                                color: context.colors.error,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.delete_outline, color: context.colors.onError),
                            ),
                            onDismissed: (_) => deleteEmergencyContact(context, i),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: context.colors.primaryContainer,
                                foregroundColor: context.colors.onPrimaryContainer,
                                child: Text(s.contacts[i].name.isNotEmpty
                                    ? s.contacts[i].name.characters.first.toUpperCase()
                                    : '?'),
                              ),
                              title: Text(s.contacts[i].name),
                              subtitle: Text(s.contacts[i].phone),
                              onTap: () => editEmergencyContact(context, index: i),
                              trailing: IconButton(
                                tooltip: 'Obriši kontakt',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => deleteEmergencyContact(context, i),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.sms_outlined),
                      title: const Text('SOS poruka'),
                      subtitle: Text(s.sosMessage.isEmpty ? 'SOS! Trebam pomoć. (zadano)' : s.sosMessage),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _editMessage(context),
                    ),
                  ),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.lock_outline),
                          title: Text(s.hasPin ? 'Promijeni PIN' : 'Postavi PIN'),
                          subtitle: const Text('Potreban za gašenje SOS-a i sigurnosnog tajmera.'),
                          trailing: done(s.hasPin),
                          onTap: () => _changePin(context),
                        ),
                        const Divider(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.privacy_tip_outlined),
                          title: const Text('PIN pod prisilom'),
                          subtitle: const Text(
                              'Ako vas neko natjera da ugasite uzbunu, unesite ovaj PIN: aplikacija izgleda kao da je ugašena, '
                              'a kontakti tiho dobijaju upozorenje i vašu lokaciju.'),
                          trailing: done(s.hasDuressPin),
                          onTap: () => _changeDuressPin(context),
                        ),
                      ],
                    ),
                  ),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.medical_information_outlined),
                      title: const Text('Medicinska kartica'),
                      subtitle: Text(s.medical.isEmpty
                          ? 'Nije popunjena'
                          : (s.medical.showOnLockScreen && Platform.isAndroid
                              ? 'Prikazuje se na zaključanom ekranu'
                              : 'Popunjena')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => const MedicalCardScreen())),
                    ),
                  ),
                  if (Platform.isAndroid)
                    SectionCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.battery_saver_outlined),
                        title: const Text('Dozvoli rad u pozadini'),
                        subtitle: const Text(
                            'Isključuje optimizaciju baterije kako bi tajmer, praćenje i detekcija pada radili i dok je ekran zaključan.'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: BackgroundServiceManager.requestBatteryExemption,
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
