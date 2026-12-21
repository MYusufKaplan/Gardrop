import 'package:flutter/material.dart';

/// Catppuccin Latte (light mode) color palette
class CatppuccinLatte {
  static const rosewater = Color(0xFFdc8a78);
  static const flamingo = Color(0xFFdd7878);
  static const pink = Color(0xFFea76cb);
  static const mauve = Color(0xFF8839ef);
  static const red = Color(0xFFd20f39);
  static const maroon = Color(0xFFe64553);
  static const peach = Color(0xFFfe640b);
  static const yellow = Color(0xFFdf8e1d);
  static const green = Color(0xFF40a02b);
  static const teal = Color(0xFF179299);
  static const sky = Color(0xFF04a5e5);
  static const sapphire = Color(0xFF209fb5);
  static const blue = Color(0xFF1e66f5);
  static const lavender = Color(0xFF7287fd);

  static const text = Color(0xFF4c4f69);
  static const subtext1 = Color(0xFF5c5f77);
  static const subtext0 = Color(0xFF6c6f85);
  static const overlay2 = Color(0xFF7c7f93);
  static const overlay1 = Color(0xFF8c8fa1);
  static const overlay0 = Color(0xFF9ca0b0);
  static const surface2 = Color(0xFFacb0be);
  static const surface1 = Color(0xFFbcc0cc);
  static const surface0 = Color(0xFFccd0da);
  static const base = Color(0xFFeff1f5);
  static const mantle = Color(0xFFe6e9ef);
  static const crust = Color(0xFFdce0e8);
}

/// Catppuccin Mocha (dark mode) color palette
class CatppuccinMocha {
  static const rosewater = Color(0xFFf5e0dc);
  static const flamingo = Color(0xFFf2cdcd);
  static const pink = Color(0xFFf5c2e7);
  static const mauve = Color(0xFFcba6f7);
  static const red = Color(0xFFf38ba8);
  static const maroon = Color(0xFFeba0ac);
  static const peach = Color(0xFFfab387);
  static const yellow = Color(0xFFf9e2af);
  static const green = Color(0xFFa6e3a1);
  static const teal = Color(0xFF94e2d5);
  static const sky = Color(0xFF89dceb);
  static const sapphire = Color(0xFF74c7ec);
  static const blue = Color(0xFF89b4fa);
  static const lavender = Color(0xFFb4befe);

  static const text = Color(0xFFcdd6f4);
  static const subtext1 = Color(0xFFbac2de);
  static const subtext0 = Color(0xFFa6adc8);
  static const overlay2 = Color(0xFF9399b2);
  static const overlay1 = Color(0xFF7f849c);
  static const overlay0 = Color(0xFF6c7086);
  static const surface2 = Color(0xFF585b70);
  static const surface1 = Color(0xFF45475a);
  static const surface0 = Color(0xFF313244);
  static const base = Color(0xFF1e1e2e);
  static const mantle = Color(0xFF181825);
  static const crust = Color(0xFF11111b);
}

ThemeData _buildBoutiqueTheme({
  required Brightness brightness,
  required ColorScheme colorScheme,
  required Color scaffoldBg,
  required Color cardBg,
  required Color appBarBg,
  required Color chipBg,
  required Color inputFill,
}) {
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: scaffoldBg,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: appBarBg,
      foregroundColor: colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colorScheme.primary,
      unselectedLabelColor: colorScheme.onSurfaceVariant,
      indicatorColor: colorScheme.primary,
      dividerColor: colorScheme.outlineVariant,
      labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: appBarBg,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colorScheme.primary.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: appBarBg,
      indicatorColor: colorScheme.primary.withValues(alpha: 0.18),
      selectedIconTheme: IconThemeData(color: colorScheme.primary),
      unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colorScheme.primary,
      foregroundColor: colorScheme.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: colorScheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colorScheme.outlineVariant, thickness: 1),
    chipTheme: ChipThemeData(
      backgroundColor: chipBg,
      selectedColor: colorScheme.primary.withValues(alpha: 0.22),
      side: BorderSide(color: colorScheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: TextStyle(color: colorScheme.onSurface, fontSize: 13),
    ),
  );
}

/// Light theme using Catppuccin Latte
ThemeData catppuccinLatteTheme() {
  final scheme = ColorScheme(
    brightness: Brightness.light,
    primary: CatppuccinLatte.mauve,
    onPrimary: CatppuccinLatte.base,
    primaryContainer: CatppuccinLatte.mauve.withValues(alpha: 0.14),
    onPrimaryContainer: CatppuccinLatte.text,
    secondary: CatppuccinLatte.pink,
    onSecondary: CatppuccinLatte.base,
    secondaryContainer: CatppuccinLatte.pink.withValues(alpha: 0.14),
    onSecondaryContainer: CatppuccinLatte.text,
    tertiary: CatppuccinLatte.teal,
    onTertiary: CatppuccinLatte.base,
    tertiaryContainer: CatppuccinLatte.teal.withValues(alpha: 0.14),
    onTertiaryContainer: CatppuccinLatte.text,
    error: CatppuccinLatte.red,
    onError: CatppuccinLatte.base,
    errorContainer: CatppuccinLatte.red.withValues(alpha: 0.15),
    onErrorContainer: CatppuccinLatte.red,
    surface: CatppuccinLatte.base,
    onSurface: CatppuccinLatte.text,
    surfaceContainerLow: CatppuccinLatte.mantle,
    surfaceContainer: CatppuccinLatte.surface0,
    surfaceContainerHigh: CatppuccinLatte.crust,
    surfaceContainerHighest: CatppuccinLatte.crust,
    onSurfaceVariant: CatppuccinLatte.subtext1,
    outline: CatppuccinLatte.overlay1,
    outlineVariant: CatppuccinLatte.surface0,
    shadow: Colors.black.withValues(alpha: 0.08),
    inverseSurface: CatppuccinMocha.surface0,
    onInverseSurface: CatppuccinMocha.text,
    inversePrimary: CatppuccinMocha.mauve,
  );

  return _buildBoutiqueTheme(
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBg: CatppuccinLatte.base,
    cardBg: Colors.white.withValues(alpha: 0.72),
    appBarBg: CatppuccinLatte.mantle,
    chipBg: CatppuccinLatte.mantle,
    inputFill: CatppuccinLatte.mantle,
  );
}

/// Dark theme using Catppuccin Mocha
ThemeData catppuccinMochaTheme() {
  final scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: CatppuccinMocha.mauve,
    onPrimary: CatppuccinMocha.crust,
    primaryContainer: CatppuccinMocha.mauve.withValues(alpha: 0.18),
    onPrimaryContainer: CatppuccinMocha.text,
    secondary: CatppuccinMocha.pink,
    onSecondary: CatppuccinMocha.crust,
    secondaryContainer: CatppuccinMocha.pink.withValues(alpha: 0.18),
    onSecondaryContainer: CatppuccinMocha.text,
    tertiary: CatppuccinMocha.teal,
    onTertiary: CatppuccinMocha.crust,
    tertiaryContainer: CatppuccinMocha.teal.withValues(alpha: 0.18),
    onTertiaryContainer: CatppuccinMocha.text,
    error: CatppuccinMocha.red,
    onError: CatppuccinMocha.crust,
    errorContainer: CatppuccinMocha.red.withValues(alpha: 0.18),
    onErrorContainer: CatppuccinMocha.red,
    surface: CatppuccinMocha.base,
    onSurface: CatppuccinMocha.text,
    surfaceContainerLow: CatppuccinMocha.mantle,
    surfaceContainer: CatppuccinMocha.surface0,
    surfaceContainerHigh: CatppuccinMocha.surface1,
    surfaceContainerHighest: CatppuccinMocha.surface0,
    onSurfaceVariant: CatppuccinMocha.subtext1,
    outline: CatppuccinMocha.overlay2,
    outlineVariant: CatppuccinMocha.surface1,
    shadow: Colors.black.withValues(alpha: 0.35),
    inverseSurface: CatppuccinLatte.surface0,
    onInverseSurface: CatppuccinLatte.text,
    inversePrimary: CatppuccinLatte.mauve,
  );

  return _buildBoutiqueTheme(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBg: CatppuccinMocha.base,
    cardBg: CatppuccinMocha.mantle,
    appBarBg: CatppuccinMocha.mantle,
    chipBg: CatppuccinMocha.surface0,
    inputFill: CatppuccinMocha.mantle,
  );
}
