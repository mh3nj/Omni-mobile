import 'package:flutter/material.dart';

/// Design tokens ported 1:1 from the web app's `public/global.css` v2
/// design system — same neutral graphite scale, same signature teal
/// brand accent, same true (non-flattened) status colors.
class AppColors {
  AppColors._();

  // Brand — signature teal, matches the app icon.
  static const brand500 = Color(0xFF1F9D78);
  static const brand600 = Color(0xFF167A5C);
  static const brand700 = Color(0xFF115D46);
  static const brandInkLight = Color(0xFFFFFFFF);

  static const brandDark500 = Color(0xFF2FB086);
  static const brandDark600 = Color(0xFF4DD6A8);
  static const brandDark700 = Color(0xFF7EE4C3);
  static const brandInkDark = Color(0xFF04140F);

  // Status — always meaningful, never neutralized.
  static const statusGoodLight = Color(0xFF1F9D78);
  static const statusWarnLight = Color(0xFFC8862C);
  static const statusBadLight = Color(0xFFD64545);

  static const statusGoodDark = Color(0xFF33B78D);
  static const statusWarnDark = Color(0xFFD99A3F);
  static const statusBadDark = Color(0xFFE2604F);

  // Light theme surfaces / text
  static const bgPrimaryLight = Color(0xFFF7F7F8);
  static const bgSecondaryLight = Color(0xFFF6F6F7);
  static const bgTertiaryLight = Color(0xFFF0F0F2);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceHoverLight = Color(0xFFFCFCFD);
  static const textPrimaryLight = Color(0xFF131315);
  static const textSecondaryLight = Color(0xFF48484E);
  static const textTertiaryLight = Color(0xFF68686F);
  static const textMutedLight = Color(0xFF8D8D94);
  static const borderLight = Color(0xFFE8E8EA);
  static const borderMediumLight = Color(0xFFD8D8DB);

  // Dark theme surfaces / text
  static const bgPrimaryDark = Color(0xFF050506);
  static const bgSecondaryDark = Color(0xFF0A0A0B);
  static const bgTertiaryDark = Color(0xFF111113);
  static const surfaceDark = Color(0xFF111113);
  static const surfaceHoverDark = Color(0xFF17171A);
  static const textPrimaryDark = Color(0xFFF1F1F3);
  static const textSecondaryDark = Color(0xFFB3B3BA);
  static const textTertiaryDark = Color(0xFF8B8B92);
  static const textMutedDark = Color(0xFF67676E);
  static const borderDark = Color(0xFF1C1C20);
  static const borderMediumDark = Color(0xFF26262B);

  // Body map silhouette fill
  static const bodyFillALight = Color(0xFFCFCFD4);
  static const bodyFillBLight = Color(0xFFB6B6BD);
  static const bodyFillADark = Color(0xFF3A3A40);
  static const bodyFillBDark = Color(0xFF212125);
}

/// A theme-aware bundle of semantic colors, so widgets can do
/// `context.colors.textPrimary` instead of branching on brightness
/// everywhere.
class OmniColors {
  final Brightness brightness;
  const OmniColors(this.brightness);

  bool get isDark => brightness == Brightness.dark;

  Color get brand => isDark ? AppColors.brandDark500 : AppColors.brand500;
  Color get brandHover => isDark ? AppColors.brandDark600 : AppColors.brand600;
  Color get brandInk => isDark ? AppColors.brandInkDark : AppColors.brandInkLight;

  /// Brand accent color (signature teal), usable on both light and dark themes.
  Color get accent => brand;

  /// Text color painted on top of the accent color.
  Color get accentText => brandInk;

  Color get bgPrimary => isDark ? AppColors.bgPrimaryDark : AppColors.bgPrimaryLight;
  Color get bgSecondary => isDark ? AppColors.bgSecondaryDark : AppColors.bgSecondaryLight;
  Color get bgTertiary => isDark ? AppColors.bgTertiaryDark : AppColors.bgTertiaryLight;
  Color get surface => isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
  Color get surfaceHover => isDark ? AppColors.surfaceHoverDark : AppColors.surfaceHoverLight;

  Color get textPrimary => isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
  Color get textSecondary => isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
  Color get textTertiary => isDark ? AppColors.textTertiaryDark : AppColors.textTertiaryLight;
  Color get textMuted => isDark ? AppColors.textMutedDark : AppColors.textMutedLight;

  Color get border => isDark ? AppColors.borderDark : AppColors.borderLight;
  Color get borderMedium => isDark ? AppColors.borderMediumDark : AppColors.borderMediumLight;

  Color get statusGood => isDark ? AppColors.statusGoodDark : AppColors.statusGoodLight;
  Color get statusWarn => isDark ? AppColors.statusWarnDark : AppColors.statusWarnLight;
  Color get statusBad => isDark ? AppColors.statusBadDark : AppColors.statusBadLight;

  Color get bodyFillA => isDark ? AppColors.bodyFillADark : AppColors.bodyFillALight;
  Color get bodyFillB => isDark ? AppColors.bodyFillBDark : AppColors.bodyFillBLight;

  List<Color> get brandGradient => [brand, brandHover];
}

extension OmniColorsContext on BuildContext {
  OmniColors get colors => OmniColors(Theme.of(this).brightness);
}
