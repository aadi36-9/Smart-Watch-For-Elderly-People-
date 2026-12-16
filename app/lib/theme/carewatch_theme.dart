import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// CareWatch design tokens (from the Stitch design, docs/DECISIONS.md D33).
/// All colour pairs meet WCAG AA. Cards are 16 dp. Tap targets are 48 dp.

const ColorScheme careWatchLightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1F6A61),
  onPrimary: Color(0xFFE2FFF9),
  primaryContainer: Color(0xFFA9F0E4),
  onPrimaryContainer: Color(0xFF075C53),
  secondary: Color(0xFF4B645F),
  onSecondary: Color(0xFFE3FFF9),
  secondaryContainer: Color(0xFFCCE8E2),
  onSecondaryContainer: Color(0xFF3D5652),
  tertiary: Color(0xFF346578),
  onTertiary: Color(0xFFF2FAFF),
  tertiaryContainer: Color(0xFFAADCF2),
  onTertiaryContainer: Color(0xFF1A4F61),
  error: Color(0xFFBB1B1B),
  onError: Color(0xFFFFF7F6),
  errorContainer: Color(0xFFFFDAD5),
  onErrorContainer: Color(0xFF520003),
  surface: Color(0xFFF6FAF8),
  onSurface: Color(0xFF2A3432),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFEEF5F2),
  surfaceContainer: Color(0xFFE7F0ED),
  surfaceContainerHigh: Color(0xFFE1EAE7),
  surfaceContainerHighest: Color(0xFFDAE5E2),
  onSurfaceVariant: Color(0xFF434E4C),
  outline: Color(0xFF5E6966),
  outlineVariant: Color(0xFFA9B4B1),
);

const ColorScheme careWatchDarkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF9CD1C7),
  onPrimary: Color(0xFF104841),
  primaryContainer: Color(0xFF275B54),
  onPrimaryContainer: Color(0xFFB8EEE4),
  secondary: Color(0xFFB1CCC6),
  onSecondary: Color(0xFF2C4541),
  secondaryContainer: Color(0xFF27403C),
  onSecondaryContainer: Color(0xFFAAC5BF),
  tertiary: Color(0xFFBAEAFF),
  onTertiary: Color(0xFF24586A),
  tertiaryContainer: Color(0xFF1A4F61),
  onTertiaryContainer: Color(0xFFCCEFFF),
  error: Color(0xFFFF7164),
  onError: Color(0xFF4A0002),
  errorContainer: Color(0xFF930009),
  onErrorContainer: Color(0xFFFFDAD5),
  surface: Color(0xFF0F1514),
  onSurface: Color(0xFFE2ECE9),
  surfaceContainerLowest: Color(0xFF090D0C),
  surfaceContainerLow: Color(0xFF141C1A),
  surfaceContainer: Color(0xFF192220),
  surfaceContainerHigh: Color(0xFF1F2A28),
  surfaceContainerHighest: Color(0xFF26322F),
  onSurfaceVariant: Color(0xFFB4C0BD),
  outline: Color(0xFF7D8885),
  outlineVariant: Color(0xFF3F4A48),
);

/// Amber "warning" colours that Material's ColorScheme does not have.
@immutable
class WarningColors extends ThemeExtension<WarningColors> {
  const WarningColors({
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color warning, onWarning, warningContainer, onWarningContainer;

  static const light = WarningColors(
    warning: Color(0xFF9B4500),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFFDBCA),
    onWarningContainer: Color(0xFF331200),
  );
  static const dark = WarningColors(
    warning: Color(0xFFFFB68E),
    onWarning: Color(0xFF532200),
    warningContainer: Color(0xFF763300),
    onWarningContainer: Color(0xFFFFDBCA),
  );

  @override
  WarningColors copyWith({Color? warning, Color? onWarning, Color? warningContainer, Color? onWarningContainer}) =>
      WarningColors(
        warning: warning ?? this.warning,
        onWarning: onWarning ?? this.onWarning,
        warningContainer: warningContainer ?? this.warningContainer,
        onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      );

  @override
  WarningColors lerp(ThemeExtension<WarningColors>? other, double t) {
    if (other is! WarningColors) return this;
    return WarningColors(
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
    );
  }
}

class CareWatchTokens {
  static const double spaceXs = 4, spaceSm = 8, spaceMd = 12, spaceLg = 16;
  static const double spaceXl = 20, space2xl = 24, space3xl = 32;
  static const double radiusSm = 8, radiusMd = 12, radiusCard = 16, radiusXl = 24;
  static const double minTapTarget = 48;
}

/// Libre Franklin for display/headline, Source Sans 3 for the rest.
/// google_fonts downloads the fonts the first time (needs internet once, then
/// cached). Offline on first run: the system font is used, nothing breaks.
TextTheme careWatchTextTheme() {
  TextStyle franklin(double size, double line, FontWeight w, [double ls = 0]) =>
      GoogleFonts.libreFranklin(fontSize: size, height: line / size, fontWeight: w, letterSpacing: ls);
  TextStyle sans(double size, double line, FontWeight w) =>
      GoogleFonts.sourceSans3(fontSize: size, height: line / size, fontWeight: w);
  return TextTheme(
    displayLarge: franklin(32, 38, FontWeight.w700, -0.25),
    headlineLarge: franklin(28, 34, FontWeight.w700, -0.25),
    headlineMedium: franklin(24, 30, FontWeight.w700),
    headlineSmall: franklin(20, 26, FontWeight.w600),
    titleLarge: sans(20, 26, FontWeight.w700),
    titleMedium: sans(18, 24, FontWeight.w600),
    bodyLarge: sans(18, 26, FontWeight.w400),
    bodyMedium: sans(16, 24, FontWeight.w400),
    labelLarge: sans(16, 22, FontWeight.w600),
    labelMedium: sans(15, 20, FontWeight.w600),
    labelSmall: sans(14, 18, FontWeight.w600),
  );
}

/// Coordinates and codes.
TextStyle careWatchMono(TextStyle? base) =>
    GoogleFonts.sourceCodePro(textStyle: base);

ThemeData careWatchTheme(Brightness brightness) {
  final scheme =
      brightness == Brightness.light ? careWatchLightColorScheme : careWatchDarkColorScheme;
  final text = careWatchTextTheme().apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  const minSize = Size(64, CareWatchTokens.minTapTarget);
  final cardShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    extensions: [brightness == Brightness.light ? WarningColors.light : WarningColors.dark],
    cardTheme: CardThemeData(
      // Stitch cards: white (light) / surface container (dark) with a thin border.
      color: brightness == Brightness.light
          ? scheme.surfaceContainerLowest
          : scheme.surfaceContainer,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: CareWatchTokens.spaceSm),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.headlineSmall?.copyWith(color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        textStyle: text.labelLarge,
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: minSize, textStyle: text.labelLarge),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: CareWatchTokens.spaceSm,
      shape: cardShape,
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}

/// Meaning of a colour, so screens never hard-code red/green/amber.
enum Tone { neutral, ok, warn, critical, info }

/// Background and foreground for a [Tone], from the current theme.
({Color bg, Color fg}) toneColors(BuildContext context, Tone tone) {
  final s = Theme.of(context).colorScheme;
  final w = Theme.of(context).extension<WarningColors>()!;
  return switch (tone) {
    Tone.neutral => (bg: s.surfaceContainerLow, fg: s.onSurface),
    Tone.ok => (bg: s.primaryContainer, fg: s.onPrimaryContainer),
    Tone.warn => (bg: w.warningContainer, fg: w.onWarningContainer),
    Tone.critical => (bg: s.errorContainer, fg: s.onErrorContainer),
    Tone.info => (bg: s.tertiaryContainer, fg: s.onTertiaryContainer),
  };
}
