import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_settings.dart';
import '../theme/app_theme.dart';

// ---------------------------------------------------------------------------
// Povratne informacije
// ---------------------------------------------------------------------------

/// Uspjeh -> nenametljiv SnackBar. Greška -> sistemski (adaptivni) dijalog,
/// jer korisnica mora primijetiti i razumjeti šta nije uspjelo.
Future<void> showFeedback(BuildContext context, String message, {bool isError = false}) async {
  if (!isError) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
    return;
  }
  await showAdaptiveDialog<void>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: const Text('Nije uspjelo'),
      content: Text(message),
      actions: [
        adaptiveAction(context, label: 'U redu', isDefault: true, onPressed: () => Navigator.pop(context)),
      ],
    ),
  );
}

/// Potvrda sa sistemskim izgledom (Material na Androidu, Cupertino na iOS-u).
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = 'Otkaži',
  bool destructive = false,
}) async {
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        adaptiveAction(context, label: cancelLabel, onPressed: () => Navigator.pop(context, false)),
        adaptiveAction(context,
            label: confirmLabel,
            destructive: destructive,
            isDefault: !destructive,
            onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return ok ?? false;
}

/// Dugme u dijalogu: CupertinoDialogAction na iOS-u, TextButton na Androidu.
Widget adaptiveAction(
  BuildContext context, {
  required String label,
  required VoidCallback onPressed,
  bool destructive = false,
  bool isDefault = false,
}) {
  if (context.isCupertino) {
    return CupertinoDialogAction(
      onPressed: onPressed,
      isDestructiveAction: destructive,
      isDefaultAction: isDefault,
      child: Text(label),
    );
  }
  return TextButton(
    onPressed: onPressed,
    style: destructive ? TextButton.styleFrom(foregroundColor: context.colors.error) : null,
    child: Text(label),
  );
}

// ---------------------------------------------------------------------------
// Raspored
// ---------------------------------------------------------------------------

/// Glavni ekran kartice: veliki naslov koji se pri skrolanju sažme
/// (M3 "large top app bar" / iOS "large title").
class LargeTitlePage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> slivers;

  const LargeTitlePage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.slivers,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(title),
            actions: actions,
            centerTitle: false,
          ),
          if (subtitle != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Text(subtitle!,
                    style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
              ),
            ),
          ...slivers,
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

/// Grupa sadržaja (kartica). Na iOS-u izgleda kao "inset grouped" lista.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      child: Padding(padding: padding, child: child),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final Color? iconColor;

  const SectionTitle({super.key, required this.icon, required this.title, this.trailing, this.iconColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: iconColor ?? context.colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Polje za unos sa labelom (labela ostaje vidljiva i dok se kuca).
InputDecoration appInput(String label, IconData icon, {String? hint}) => InputDecoration(
      prefixIcon: Icon(icon),
      labelText: label,
      hintText: hint,
    );

// ---------------------------------------------------------------------------
// Adaptivne kontrole
// ---------------------------------------------------------------------------

/// Prekidač: CupertinoSwitch na iOS-u, Material 3 Switch na Androidu.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const AppSwitch({super.key, required this.value, required this.onChanged, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: context.isCupertino ? context.colors.primary : null,
      ),
    );
  }
}

/// Segmentirani izbor: CupertinoSlidingSegmentedControl na iOS-u,
/// SegmentedButton na Androidu.
class AppSegmented<T extends Object> extends StatelessWidget {
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  const AppSegmented({super.key, required this.segments, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) {
      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<T>(
          groupValue: selected,
          children: {
            for (final e in segments.entries)
              e.key: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(e.value),
              ),
          },
          onValueChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      );
    }
    return SegmentedButton<T>(
      segments: [
        for (final e in segments.entries) ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {selected},
      onSelectionChanged: (v) => onChanged(v.first),
    );
  }
}

/// Polje za PIN unutar adaptivnog dijaloga (CupertinoTextField na iOS-u,
/// jer Cupertino dijalog nema Material pozadinu za TextField).
class _PinField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  const _PinField({required this.controller, required this.label, this.autofocus = false, this.onSubmitted});

  @override
  Widget build(BuildContext context) {
    final formatters = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(8),
    ];
    if (context.isCupertino) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: CupertinoTextField(
          controller: controller,
          placeholder: label,
          autofocus: autofocus,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: formatters,
          onSubmitted: onSubmitted,
          textAlign: TextAlign.center,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: formatters,
        onSubmitted: onSubmitted,
        decoration: appInput(label, Icons.lock_outline),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String? error;
  const _ErrorText(this.error);

  @override
  Widget build(BuildContext context) {
    if (error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Text(error!, style: TextStyle(color: context.colors.error)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PIN dijalozi
// ---------------------------------------------------------------------------

/// Traži postojeći PIN. Vraća [PinCheck.ok] ili [PinCheck.duress] kad je PIN
/// prihvaćen, [PinCheck.notSet] ako PIN nije postavljen, ili null ako je
/// korisnica odustala.
Future<PinCheck?> askPin(BuildContext context, {String title = 'Unesi PIN'}) async {
  if (!AppSettings.instance.hasPin) return PinCheck.notSet;
  return showAdaptiveDialog<PinCheck>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _PinDialog(title: title),
  );
}

class _PinDialog extends StatefulWidget {
  final String title;
  const _PinDialog({required this.title});

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  String? _error;

  Future<void> _submit() async {
    final result = await AppSettings.instance.checkPin(_controller.text.trim());
    if (!mounted) return;
    if (result == PinCheck.wrong) {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = 'Pogrešan PIN';
        _controller.clear();
      });
      return;
    }
    Navigator.pop(context, result);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog.adaptive(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PinField(controller: _controller, label: 'PIN', autofocus: true, onSubmitted: (_) => _submit()),
          _ErrorText(_error),
        ],
      ),
      actions: [
        adaptiveAction(context, label: 'Otkaži', onPressed: () => Navigator.pop(context)),
        adaptiveAction(context, label: 'Potvrdi', isDefault: true, onPressed: _submit),
      ],
    );
  }
}

/// Unos novog PIN-a (dva puta). Vraća PIN ili null.
Future<String?> askNewPin(BuildContext context, {String title = 'Novi PIN'}) {
  return showAdaptiveDialog<String>(
    context: context,
    builder: (context) => _NewPinDialog(title: title),
  );
}

class _NewPinDialog extends StatefulWidget {
  final String title;
  const _NewPinDialog({required this.title});

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _submit() {
    final a = _a.text.trim();
    if (a.length < 4) {
      setState(() => _error = 'PIN mora imati najmanje 4 cifre');
      return;
    }
    if (a != _b.text.trim()) {
      setState(() => _error = 'PIN-ovi se ne podudaraju');
      return;
    }
    Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog.adaptive(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PinField(controller: _a, label: 'PIN (4-8 cifara)', autofocus: true),
          _PinField(controller: _b, label: 'Ponovi PIN', onSubmitted: (_) => _submit()),
          _ErrorText(_error),
        ],
      ),
      actions: [
        adaptiveAction(context, label: 'Otkaži', onPressed: () => Navigator.pop(context)),
        adaptiveAction(context, label: 'Sačuvaj', isDefault: true, onPressed: _submit),
      ],
    );
  }
}
