import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'mh3nj_themes.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() => build(OmniColors(Brightness.light));
  static ThemeData dark() => build(OmniColors(Brightness.dark));
  static ThemeData fromTheme(Mh3njTheme theme) => build(OmniColors.fromTheme(theme));

  static ThemeData build(OmniColors c) {
    final brightness = c.brightness;
    final headingFont = GoogleFonts.poppinsTextTheme();
    final bodyFont = GoogleFonts.interTextTheme();

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.brand,
      onPrimary: c.brandInk,
      secondary: c.brand,
      onSecondary: c.brandInk,
      error: c.statusBad,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.bgPrimary,
      canvasColor: c.bgPrimary,
      fontFamily: bodyFont.bodyMedium?.fontFamily,
      extensions: [c],
      textTheme: bodyFont.copyWith(
        displayLarge: headingFont.displayLarge?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
        displayMedium: headingFont.displayMedium?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
        headlineLarge: headingFont.headlineLarge?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
        headlineMedium: headingFont.headlineMedium?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
        headlineSmall: headingFont.headlineSmall?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w700),
        titleLarge: headingFont.titleLarge?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
        titleMedium: headingFont.titleMedium?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
        titleSmall: headingFont.titleSmall?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
        bodyLarge: bodyFont.bodyLarge?.copyWith(color: c.textPrimary),
        bodyMedium: bodyFont.bodyMedium?.copyWith(color: c.textSecondary),
        bodySmall: bodyFont.bodySmall?.copyWith(color: c.textTertiary),
        labelLarge: bodyFont.labelLarge?.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bgPrimary.withValues(alpha: 0.9),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.textPrimary,
        titleTextStyle: headingFont.titleLarge?.copyWith(
          color: c.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: c.brandInk,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textSecondary,
          side: BorderSide(color: c.borderMedium),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.borderMedium),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.borderMedium),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.brand, width: 1.5),
        ),
        hintStyle: TextStyle(color: c.textMuted),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: c.surface,
        selectedItemColor: c.brand,
        unselectedItemColor: c.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showUnselectedLabels: true,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.bgTertiary,
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide.none,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.isDark ? c.surface : const Color(0xFF17171A),
        contentTextStyle: TextStyle(color: c.isDark ? c.textPrimary : Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
