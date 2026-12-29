import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Atelier Archive editorial design tokens for Ruella.
class GardropColors {
  // Light — Warm Parchment Archive
  static const lightCanvas = Color(0xFFFAF8F4);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightStudioWell = Color(0xFFECE7DE);
  static const lightSubtle = Color(0xFFF2EEE7);
  static const lightInk = Color(0xFF1A1918);
  static const lightAccent = Color(0xFFB5654D);
  static const lightGold = Color(0xFFA68A5B);
  static const lightBorder = Color(0xFFE2DDD3);
  static const lightMuted = Color(0xFF6C665E);
  static const lightError = Color(0xFFB33A3A);
  static const lightSuccess = Color(0xFF4F7A5B);
  static const lightWarning = Color(0xFFA67428);

  // Light (Candlelight) — Warm Evening Linen
  static const lightCandleCanvas = Color(0xFFF5EFE6);
  static const lightCandleCard = Color(0xFFFCF9F4);
  static const lightCandleSubtle = Color(0xFFEDE5D9);
  static const lightCandleWell = Color(0xFFE7DFD3);
  static const lightCandleBorder = Color(0xFFDCD3C5);

  // Dark — Warm Charcoal Atelier
  static const darkCanvas = Color(0xFF141312);
  static const darkCard = Color(0xFF1D1B18);
  static const darkStudioWell = Color(0xFF25221E);
  static const darkSubtle = Color(0xFF2A2622);
  static const darkIvory = Color(0xFFF5F3EF);
  static const darkAccent = Color(0xFFD4846A);
  static const darkGold = Color(0xFFC2A679);
  static const darkBorder = Color(0xFF2F2B26);
  static const darkMuted = Color(0xFFA29B92);
  static const darkError = Color(0xFFE06C6C);
  static const darkSuccess = Color(0xFF7DAE8A);
  static const darkWarning = Color(0xFFD9A64C);

  // Dramatic Espresso Folio Spreads
  static const espressoSurface = Color(0xFF1A1918);
  static const darkEspressoSurface = Color(0xFF201D1A);
  static const espressoInk = Color(0xFFF5F3EF);
  static const espressoMuted = Color(0xFFB8B2A8);

  /// Warm terracotta accent reserved for AI companion moments.
  static Color aiAccent(BuildContext context) =>
      Theme.of(context).colorScheme.secondary;

  /// Matte Espresso surface for dramatic editorial feature spreads.
  static Color espressoBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkEspressoSurface
      : espressoSurface;

  /// Warm sage green for positive harmony scores & confirmations.
  static Color success(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkSuccess
      : lightSuccess;

  /// Warm ochre for mid scores, repeat-wear notes & caution hints.
  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkWarning
      : lightWarning;
}

/// Editorial serif & mono typography helpers.
class GardropTypography {
  static TextStyle editorial(
    BuildContext context, {
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = -0.3,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
  }

  /// Expressive italic serif for greetings, archetypes & emotional headings.
  static TextStyle italicEditorial(
    BuildContext context, {
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double letterSpacing = -0.3,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: FontStyle.italic,
      letterSpacing: letterSpacing,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
  }

  /// Tabular editorial serif for Almanac valuations & live harmony scores.
  static TextStyle numericEditorial(
    BuildContext context, {
    double fontSize = 38,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: -0.6,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
  }

  /// Tracked uppercase DM Mono micro-eyebrow label.
  static TextStyle eyebrow(
    BuildContext context, {
    double fontSize = 10,
    Color? color,
  }) {
    return GoogleFonts.dmMono(
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.4,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  /// Turkish-aware uppercase helper so `i` -> `İ` and `ı` -> `I`.
  static String toUpperTr(String value) =>
      value.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
}

class GardropSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class GardropRadii {
  static const double gallery = 6;
  static const double folio = 8;
  static const double card = 8;
  static const double button = 6;
  static const double input = 6;
  static const double chip = 6;
}

TextTheme _buildEditorialTextTheme(TextTheme base, Color onSurface, Color muted) {
  final bodyTheme = GoogleFonts.plusJakartaSansTextTheme(base).apply(
    bodyColor: onSurface,
    displayColor: onSurface,
  );
  return bodyTheme.copyWith(
    displayLarge: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.displayLarge,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.6,
      color: onSurface,
    ),
    displayMedium: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.displayMedium,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: onSurface,
    ),
    displaySmall: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.displaySmall,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: onSurface,
    ),
    headlineLarge: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.headlineLarge,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
      color: onSurface,
    ),
    headlineMedium: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.headlineMedium,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: onSurface,
    ),
    headlineSmall: GoogleFonts.playfairDisplay(
      textStyle: bodyTheme.headlineSmall,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: onSurface,
    ),
    titleLarge: bodyTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: onSurface,
    ),
    titleMedium: bodyTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
      color: onSurface,
    ),
    titleSmall: bodyTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: onSurface,
    ),
    bodySmall: bodyTheme.bodySmall?.copyWith(color: muted),
    labelSmall: bodyTheme.labelSmall?.copyWith(color: muted),
  );
}

ThemeData _buildEditorialTheme({
  required Brightness brightness,
  required ColorScheme colorScheme,
  required Color scaffoldBg,
  required Color cardBg,
  required Color borderColor,
  required Color mutedColor,
  required Color inputFill,
  required Color chipBg,
  required SystemUiOverlayStyle overlayStyle,
}) {
  final base = ThemeData(useMaterial3: true, brightness: brightness);
  final textTheme = _buildEditorialTextTheme(
    base.textTheme,
    colorScheme.onSurface,
    mutedColor,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: scaffoldBg,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scaffoldBg,
      foregroundColor: colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      systemOverlayStyle: overlayStyle,
      titleTextStyle: GoogleFonts.playfairDisplay(
        color: colorScheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GardropRadii.card),
        side: BorderSide(color: borderColor, width: 1),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colorScheme.primary,
      unselectedLabelColor: mutedColor,
      indicatorColor: colorScheme.primary,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: borderColor,
      labelStyle: GoogleFonts.plusJakartaSans(
        fontWeight: FontWeight.w600,
        fontSize: 13.5,
      ),
      unselectedLabelStyle: GoogleFonts.plusJakartaSans(
        fontWeight: FontWeight.w500,
        fontSize: 13.5,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: colorScheme.secondary.withValues(alpha: 0.14),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? colorScheme.primary : mutedColor,
          size: 22,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? colorScheme.primary : mutedColor,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: cardBg,
      indicatorColor: colorScheme.secondary.withValues(alpha: 0.14),
      selectedIconTheme: IconThemeData(color: colorScheme.primary),
      unselectedIconTheme: IconThemeData(color: mutedColor),
      selectedLabelTextStyle: GoogleFonts.plusJakartaSans(
        color: colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: GoogleFonts.plusJakartaSans(
        color: mutedColor,
        fontWeight: FontWeight.w500,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GardropRadii.button),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GardropRadii.button),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.onSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GardropRadii.button),
        ),
        side: BorderSide(color: borderColor, width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colorScheme.secondary,
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GardropRadii.input),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GardropRadii.input),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GardropRadii.input),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
      ),
    ),
    dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
    chipTheme: ChipThemeData(
      backgroundColor: chipBg,
      selectedColor: colorScheme.primary.withValues(alpha: 0.12),
      side: BorderSide(color: borderColor),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GardropRadii.chip),
      ),
      labelStyle: GoogleFonts.plusJakartaSans(
        color: colorScheme.onSurface,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colorScheme.inverseSurface,
      contentTextStyle: GoogleFonts.plusJakartaSans(
        color: colorScheme.onInverseSurface,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor),
      ),
    ),
  );
}

ThemeData gardropLightTheme({bool candlelight = false}) {
  final canvas = candlelight
      ? GardropColors.lightCandleCanvas
      : GardropColors.lightCanvas;
  final card = candlelight
      ? GardropColors.lightCandleCard
      : GardropColors.lightCard;
  final subtle = candlelight
      ? GardropColors.lightCandleSubtle
      : GardropColors.lightSubtle;
  final well = candlelight
      ? GardropColors.lightCandleWell
      : GardropColors.lightStudioWell;
  final border = candlelight
      ? GardropColors.lightCandleBorder
      : GardropColors.lightBorder;

  final scheme = ColorScheme(
    brightness: Brightness.light,
    primary: GardropColors.lightInk,
    onPrimary: canvas,
    primaryContainer: well,
    onPrimaryContainer: GardropColors.lightInk,
    secondary: GardropColors.lightAccent,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFF4E4DE),
    onSecondaryContainer: const Color(0xFF5A2B1D),
    tertiary: GardropColors.lightGold,
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFF0E9DB),
    onTertiaryContainer: const Color(0xFF4C3C22),
    error: GardropColors.lightError,
    onError: Colors.white,
    errorContainer: const Color(0xFFFBEAEA),
    onErrorContainer: GardropColors.lightError,
    surface: canvas,
    onSurface: GardropColors.lightInk,
    surfaceContainerLow: subtle,
    surfaceContainer: subtle,
    surfaceContainerHigh: well,
    surfaceContainerHighest: well,
    onSurfaceVariant: GardropColors.lightMuted,
    outline: GardropColors.lightMuted,
    outlineVariant: border,
    shadow: const Color(0x14000000),
    inverseSurface: GardropColors.darkCard,
    onInverseSurface: GardropColors.darkIvory,
    inversePrimary: GardropColors.darkIvory,
  );

  return _buildEditorialTheme(
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBg: canvas,
    cardBg: card,
    borderColor: border,
    mutedColor: GardropColors.lightMuted,
    inputFill: subtle,
    chipBg: card,
    overlayStyle: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: card,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
}

ThemeData gardropDarkTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: GardropColors.darkIvory,
    onPrimary: GardropColors.darkCanvas,
    primaryContainer: GardropColors.darkStudioWell,
    onPrimaryContainer: GardropColors.darkIvory,
    secondary: GardropColors.darkAccent,
    onSecondary: GardropColors.darkCanvas,
    secondaryContainer: Color(0xFF3E2820),
    onSecondaryContainer: Color(0xFFF7D5C8),
    tertiary: GardropColors.darkGold,
    onTertiary: GardropColors.darkCanvas,
    tertiaryContainer: Color(0xFF373024),
    onTertiaryContainer: Color(0xFFEBDFC7),
    error: GardropColors.darkError,
    onError: GardropColors.darkCanvas,
    errorContainer: Color(0xFF3D2222),
    onErrorContainer: Color(0xFFF4B6B6),
    surface: GardropColors.darkCanvas,
    onSurface: GardropColors.darkIvory,
    surfaceContainerLow: GardropColors.darkCard,
    surfaceContainer: GardropColors.darkCard,
    surfaceContainerHigh: GardropColors.darkStudioWell,
    surfaceContainerHighest: GardropColors.darkStudioWell,
    onSurfaceVariant: GardropColors.darkMuted,
    outline: GardropColors.darkMuted,
    outlineVariant: GardropColors.darkBorder,
    shadow: Color(0x55000000),
    inverseSurface: GardropColors.lightCard,
    onInverseSurface: GardropColors.lightInk,
    inversePrimary: GardropColors.lightInk,
  );

  return _buildEditorialTheme(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBg: GardropColors.darkCanvas,
    cardBg: GardropColors.darkCard,
    borderColor: GardropColors.darkBorder,
    mutedColor: GardropColors.darkMuted,
    inputFill: GardropColors.darkSubtle,
    chipBg: GardropColors.darkCard,
    overlayStyle: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: GardropColors.darkCard,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
}
