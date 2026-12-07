import 'package:flutter/material.dart';

/// Boje koje nisu dio Material ColorScheme-a.
///
/// Pravilo: **crvena samo za hitnoću** (SOS, alarm, odbrojavanje, aktivni SOS).
/// Sve ostalo (ikone, naslovi, obična dugmad) koristi `colorScheme.primary`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  /// Puna boja za SOS dugme, odbrojavanje i alarm.
  final Color emergency;
  final Color onEmergency;

  /// Blaga pozadina za obavijest "SOS je aktivan" i aktivni tajmer.
  final Color emergencyContainer;
  final Color onEmergencyContainer;

  final Color success;
  final Color onSuccess;

  const AppPalette({
    required this.emergency,
    required this.onEmergency,
    required this.emergencyContainer,
    required this.onEmergencyContainer,
    required this.success,
    required this.onSuccess,
  });

  // Kontrast (WCAG AA): bijeli tekst na #C62828 ≈ 5,6:1, #2E7D32 ≈ 5,1:1.
  static const light = AppPalette(
    emergency: Color(0xFFC62828),
    onEmergency: Colors.white,
    emergencyContainer: Color(0xFFFFDAD6),
    onEmergencyContainer: Color(0xFF410002),
    success: Color(0xFF2E7D32),
    onSuccess: Colors.white,
  );

  static const dark = AppPalette(
    emergency: Color(0xFFC62828),
    onEmergency: Colors.white,
    emergencyContainer: Color(0xFF5C1414),
    onEmergencyContainer: Color(0xFFFFDAD6),
    success: Color(0xFF2E7D32),
    onSuccess: Colors.white,
  );

  @override
  AppPalette copyWith({
    Color? emergency,
    Color? onEmergency,
    Color? emergencyContainer,
    Color? onEmergencyContainer,
    Color? success,
    Color? onSuccess,
  }) =>
      AppPalette(
        emergency: emergency ?? this.emergency,
        onEmergency: onEmergency ?? this.onEmergency,
        emergencyContainer: emergencyContainer ?? this.emergencyContainer,
        onEmergencyContainer: onEmergencyContainer ?? this.onEmergencyContainer,
        success: success ?? this.success,
        onSuccess: onSuccess ?? this.onSuccess,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      emergency: Color.lerp(emergency, other.emergency, t)!,
      onEmergency: Color.lerp(onEmergency, other.onEmergency, t)!,
      emergencyContainer: Color.lerp(emergencyContainer, other.emergencyContainer, t)!,
      onEmergencyContainer: Color.lerp(onEmergencyContainer, other.onEmergencyContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  /// iOS (i macOS) koriste Cupertino obrasce za dijaloge, prekidače i sl.
  bool get isCupertino {
    final p = Theme.of(this).platform;
    return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
  }
}

class AppTheme {
  /// Brend boja za svakodnevni UI: tamna šljiva. Usklađena je s crvenim
  /// logom, a dovoljno drugačija da crvena ostane signal za hitnoću.
  /// Promjena ove jedne boje mijenja cijelu paletu.
  static const brandSeed = Color(0xFF7B3F6E);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: brandSeed, brightness: brightness);
    final palette = brightness == Brightness.light ? AppPalette.light : AppPalette.dark;
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);

    const radius = 20.0;
    const minTap = Size(64, 48);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        scrolledUnderElevation: 2,
        surfaceTintColor: scheme.surfaceTint,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        clipBehavior: Clip.antiAlias,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        titleTextStyle: base.textTheme.titleMedium?.copyWith(color: scheme.onSurface),
        subtitleTextStyle:
            base.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minTap,
          textStyle: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: minTap),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error),
        ),
        prefixIconColor: scheme.onSurfaceVariant,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dialogTheme: DialogThemeData(backgroundColor: scheme.surfaceContainerHigh),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    );
  }
}
