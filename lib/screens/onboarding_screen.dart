import 'dart:io';

import 'package:flutter/material.dart';

import '../services/app_settings.dart';
import '../services/background_service.dart';
import '../services/permissions_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/contact_dialog.dart';

/// Uvod pri prvom pokretanju: objašnjenje, kontakti, PIN i dozvole (svaka uz razlog).
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _count = 4;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await AppSettings.instance.completeOnboarding();
    await BackgroundServiceManager.sync();
    widget.onDone();
  }

  void _next() {
    if (_page == _count - 1) {
      _finish();
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _count - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: last
                    ? const SizedBox(height: 48)
                    : TextButton(
                        onPressed: _finish,
                        child: const Text('Preskoči'),
                      ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: const [
                  _WelcomePage(),
                  _ContactsPage(),
                  _PinPage(),
                  _PermissionsPage(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  Semantics(
                    label: 'Korak ${_page + 1} od $_count',
                    child: Row(
                      children: [
                        for (var i = 0; i < _count; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(right: 6),
                            width: i == _page ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page ? context.colors.primary : context.colors.outlineVariant,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(140, 52)),
                    onPressed: _next,
                    child: Text(last ? 'Počni koristiti' : 'Dalje',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zajednički izgled jedne stranice uvoda.
class _Page extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final List<Widget> children;

  const _Page({required this.icon, required this.title, required this.text, this.children = const []});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: context.colors.primaryContainer,
          child: Icon(icon, size: 44, color: context.colors.onPrimaryContainer),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(title,
              textAlign: TextAlign.center,
              style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 12),
        Text(text,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 24),
        ...children,
      ],
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return const _Page(
      icon: Icons.shield_outlined,
      title: 'Dobrodošli u HelpLink',
      text: 'HelpLink šalje vašu lokaciju osobama od povjerenja kada vam treba pomoć - '
          'jednim pokretom, automatski nakon pada ili kada istekne sigurnosni tajmer.\n\n'
          'Za par minuta podesićemo sve što je potrebno.',
    );
  }
}

class _ContactsPage extends StatelessWidget {
  const _ContactsPage();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final contacts = AppSettings.instance.contacts;
        return _Page(
          icon: Icons.contacts_outlined,
          title: 'Hitni kontakti',
          text: 'Dodajte do $maxEmergencyContacts osoba od povjerenja. One dobijaju SMS sa vašom lokacijom kada pošaljete SOS.',
          children: [
            for (var i = 0; i < contacts.length; i++)
              SectionCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person),
                  title: Text(contacts[i].name),
                  subtitle: Text(contacts[i].phone),
                  onTap: () => editEmergencyContact(context, index: i),
                  trailing: IconButton(
                    tooltip: 'Obriši kontakt',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => deleteEmergencyContact(context, i),
                  ),
                ),
              ),
            if (contacts.length < maxEmergencyContacts)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(contacts.isEmpty ? 'Dodaj prvi kontakt' : 'Dodaj još jedan kontakt'),
                onPressed: () => editEmergencyContact(context),
              ),
          ],
        );
      },
    );
  }
}

class _PinPage extends StatelessWidget {
  const _PinPage();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final hasPin = AppSettings.instance.hasPin;
        return _Page(
          icon: Icons.lock_outline,
          title: 'Sigurnosni PIN',
          text: 'PIN sprječava da neko drugi ugasi vaš SOS ili sigurnosni tajmer. '
              'Kasnije u Profilu možete dodati i PIN pod prisilom.',
          children: [
            if (hasPin)
              const _StatusRow(text: 'PIN je postavljen')
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                icon: const Icon(Icons.pin_outlined),
                label: const Text('Postavi PIN'),
                onPressed: () async {
                  final pin = await askNewPin(context, title: 'Postavi PIN');
                  if (pin != null) await AppSettings.instance.setPin(pin);
                },
              ),
          ],
        );
      },
    );
  }
}

class _PermissionsPage extends StatefulWidget {
  const _PermissionsPage();

  @override
  State<_PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<_PermissionsPage> {
  bool? _sms;
  bool? _location;
  bool? _notifications;
  bool _battery = false;

  @override
  void initState() {
    super.initState();
    PermissionsService.hasSms().then((v) {
      if (mounted && v) setState(() => _sms = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _Page(
      icon: Icons.verified_user_outlined,
      title: 'Dozvole',
      text: 'HelpLink traži samo ono što mu treba za vašu sigurnost. Svaku dozvolu možete kasnije promijeniti u postavkama telefona.',
      children: [
        if (PermissionsService.needsSms)
          _PermissionTile(
            icon: Icons.sms_outlined,
            title: 'SMS poruke',
            reason: 'Za slanje SOS poruke kontaktima bez otvaranja druge aplikacije.',
            granted: _sms,
            onRequest: () async {
              final v = await PermissionsService.requestSms();
              if (mounted) setState(() => _sms = v);
            },
          ),
        _PermissionTile(
          icon: Icons.location_on_outlined,
          title: 'Lokacija',
          reason: 'Da bi kontakti znali gdje ste i da bi mapa pokazala najbližu pomoć.',
          granted: _location,
          onRequest: () async {
            final v = await PermissionsService.requestLocation();
            if (mounted) setState(() => _location = v);
          },
        ),
        _PermissionTile(
          icon: Icons.notifications_outlined,
          title: 'Obavještenja',
          reason: 'Za upozorenje prije isteka tajmera, odbrojavanje nakon pada i medicinsku karticu.',
          granted: _notifications,
          onRequest: () async {
            final v = await PermissionsService.requestNotifications();
            if (mounted) setState(() => _notifications = v);
          },
        ),
        if (Platform.isAndroid)
          _PermissionTile(
            icon: Icons.battery_saver_outlined,
            title: 'Rad u pozadini',
            reason: 'Da tajmer, praćenje i detekcija pada rade i dok je ekran zaključan.',
            granted: _battery ? true : null,
            onRequest: () async {
              await BackgroundServiceManager.requestBatteryExemption();
              if (mounted) setState(() => _battery = true);
            },
          ),
      ],
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String reason;

  /// null = još nije traženo, true = dato, false = odbijeno.
  final bool? granted;
  final VoidCallback onRequest;

  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.reason,
    required this.granted,
    required this.onRequest,
  });

  @override
  Widget build(BuildContext context) {
    final Widget trailing = switch (granted) {
      true => Icon(Icons.check_circle, color: context.palette.success, semanticLabel: 'Dozvoljeno'),
      false => TextButton(
          onPressed: PermissionsService.openSettings,
          child: const Text('Postavke'),
        ),
      null => FilledButton.tonal(onPressed: onRequest, child: const Text('Dozvoli')),
    };
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Icon(icon, color: context.colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(granted == false ? 'Odbijeno - uključite u postavkama telefona.' : reason,
                    style: context.text.bodyMedium?.copyWith(
                        color: granted == false ? context.colors.error : context.colors.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String text;
  const _StatusRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.check_circle, color: context.palette.success),
        const SizedBox(width: 8),
        Text(text, style: context.text.titleMedium),
      ],
    );
  }
}
