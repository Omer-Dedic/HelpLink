import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

import '../services/app_settings.dart';
import 'common.dart';

const int maxEmergencyContacts = 5;

/// Dodaje novi ili uređuje postojeći hitni kontakt ([index]).
/// Koriste ga Profil i uvod (onboarding).
Future<void> editEmergencyContact(BuildContext context, {int? index}) async {
  final settings = AppSettings.instance;
  final existing = index != null ? settings.contacts[index] : null;
  final result = await showDialog<EmergencyContact>(
    context: context,
    builder: (context) => _ContactDialog(existing: existing),
  );
  if (result == null) return;
  final list = List.of(settings.contacts);
  if (index != null) {
    list[index] = result;
  } else {
    list.add(result);
  }
  await settings.saveContacts(list);
}

/// Briše kontakt i nudi poništavanje (SnackBar sa akcijom "Poništi").
Future<void> deleteEmergencyContact(BuildContext context, int index) async {
  final settings = AppSettings.instance;
  final list = List.of(settings.contacts);
  final removed = list.removeAt(index);
  await settings.saveContacts(list);
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text('Kontakt "${removed.name}" je obrisan.'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Poništi',
        onPressed: () {
          final restored = List.of(AppSettings.instance.contacts);
          restored.insert(index.clamp(0, restored.length), removed);
          AppSettings.instance.saveContacts(restored);
        },
      ),
    ),
  );
}

class _ContactDialog extends StatefulWidget {
  final EmergencyContact? existing;
  const _ContactDialog({this.existing});

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  String? _phoneError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Sistemski birač kontakata (Android: Kontakti, iOS: CNContactPicker).
  /// Ne traži dozvolu za čitanje imenika - aplikacija vidi samo odabrani broj.
  Future<void> _pick() async {
    try {
      final c = await FlutterNativeContactPicker().selectPhoneNumber();
      if (c == null || !mounted) return;
      final phone = c.selectedPhoneNumber ?? (c.phoneNumbers?.isNotEmpty == true ? c.phoneNumbers!.first : '');
      setState(() {
        if ((c.fullName ?? '').isNotEmpty) _name.text = c.fullName!;
        if (phone.isNotEmpty) _phone.text = phone;
        _phoneError = null;
      });
    } catch (_) {
      if (mounted) showFeedback(context, 'Imenik nije dostupan. Unesite broj ručno.', isError: true);
    }
  }

  void _save() {
    final phone = _phone.text.trim();
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 6) {
      setState(() => _phoneError = 'Unesite ispravan broj telefona');
      return;
    }
    final name = _name.text.trim();
    Navigator.pop(
      context,
      EmergencyContact(name: name.isEmpty ? 'Kontakt' : name, phone: phone),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Novi hitni kontakt' : 'Uredi kontakt'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.contacts_outlined),
            label: const Text('Odaberi iz imenika'),
            onPressed: _pick,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: appInput('Ime', Icons.person_outline),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()/-]'))],
            onChanged: (_) {
              if (_phoneError != null) setState(() => _phoneError = null);
            },
            onSubmitted: (_) => _save(),
            decoration: appInput('Broj telefona', Icons.phone_outlined, hint: '+38761...')
                .copyWith(errorText: _phoneError),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Otkaži')),
        FilledButton(onPressed: _save, child: const Text('Sačuvaj')),
      ],
    );
  }
}
