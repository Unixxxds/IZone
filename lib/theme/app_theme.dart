import 'package:flutter/material.dart';

/// Dark monochrome Apple Liquid Glass theme matching the reference dark tokens:
/// deep `#0B0B0D` canvas, `#17181C` surface, `#2A2C31` frosted glass,
/// `#F5F5F7` primary ink, `#8D8D95` muted text, and SF Pro typography.
class AppTheme {
  static const Color background = Color(0xFF0B0B0D);
  static const Color surface = Color(0xFF17181C);
  static const Color surfaceElevated = Color(0xFF22242A);
  static const Color glassCard = Color(0xD91A1B20); // rgba(26,27,32,0.85)
  static const Color glassTabBar = Color(0xCC1C1D22); // rgba(28,29,34,0.80)
  static const Color glassButton = Color(0x992A2C31); // rgba(42,44,49,0.60)
  static const Color glassHighlight = Color(0xFF2C2E35);

  static const Color ink = Color(0xFFF5F5F7);
  static const Color body = Color(0xFFD1D1D6);
  static const Color muted = Color(0xFF8D8D95);
  static const Color tabMuted = Color(0xFF8D8D95);
  static const Color sectionLabel = Color(0xFF6E6E73);

  static const Color hairline = Color(0x14FFFFFF); // rgba(255,255,255,0.08)
  static const Color border = Color(0x1FFFFFFF); // rgba(255,255,255,0.12)
  static const Color divider = Color(0x1FFFFFFF);

  static const String fontFamily = 'SF Pro Text';
  static const List<String> fontFallback = [
    '.AppleSystemUIFont',
    'SF Pro Display',
    '.SF NS Text',
    'Helvetica Neue',
    'sans-serif',
  ];

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: ink,
      onPrimary: background,
      secondary: ink,
      onSecondary: background,
      surface: background,
      onSurface: ink,
      outline: border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: ink,
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: ink,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: ink,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.45,
          color: body,
        ),
        bodySmall: TextStyle(
          fontSize: 12.5,
          color: muted,
        ),
      ),
      cardTheme: CardTheme(
        color: glassCard,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: hairline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(color: muted, fontSize: 14),
        labelStyle: const TextStyle(color: muted, fontSize: 13.5),
        prefixIconColor: muted,
        suffixIconColor: muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ink, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle: const TextStyle(color: ink, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: hairline),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: hairline),
        ),
      ),
    );
  }
}
