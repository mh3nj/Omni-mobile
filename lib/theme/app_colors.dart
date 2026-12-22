import 'package:flutter/material.dart';

import 'mh3nj_themes.dart';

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

/// Theme-aware semantic color bundle. Registered as a [ThemeExtension] so
/// `context.colors` resolves to the active mh3nj theme's palette (or the
/// classic graphite palette when no custom theme is selected).
class OmniColors extends ThemeExtension<OmniColors> {
  final Brightness brightness;
  final Color brand;
  final Color brandHover;
  final Color brandInk;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgTertiary;
  final Color surface;
  final Color surfaceHover;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textMuted;
  final Color border;
  final Color borderMedium;
  final Color statusGood;
  final Color statusWarn;
  final Color statusBad;
  final Color bodyFillA;
  final Color bodyFillB;

  const OmniColors._({
    required this.brightness,
    required this.brand,
    required this.brandHover,
    required this.brandInk,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgTertiary,
    required this.surface,
    required this.surfaceHover,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textMuted,
    required this.border,
    required this.borderMedium,
    required this.statusGood,
    required this.statusWarn,
    required this.statusBad,
    required this.bodyFillA,
    required this.bodyFillB,
  });

  /// Classic graphite palette driven only by brightness.
  factory OmniColors(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return OmniColors._(
      brightness: brightness,
      brand: isDark ? AppColors.brandDark500 : AppColors.brand500,
      brandHover: isDark ? AppColors.brandDark600 : AppColors.brand600,
      brandInk: isDark ? AppColors.brandInkDark : AppColors.brandInkLight,
      bgPrimary: isDark ? AppColors.bgPrimaryDark : AppColors.bgPrimaryLight,
      bgSecondary: isDark ? AppColors.bgSecondaryDark : AppColors.bgSecondaryLight,
      bgTertiary: isDark ? AppColors.bgTertiaryDark : AppColors.bgTertiaryLight,
      surface: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      surfaceHover: isDark ? AppColors.surfaceHoverDark : AppColors.surfaceHoverLight,
      textPrimary: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
      textSecondary: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
      textTertiary: isDark ? AppColors.textTertiaryDark : AppColors.textTertiaryLight,
      textMuted: isDark ? AppColors.textMutedDark : AppColors.textMutedLight,
      border: isDark ? AppColors.borderDark : AppColors.borderLight,
      borderMedium: isDark ? AppColors.borderMediumDark : AppColors.borderMediumLight,
      statusGood: isDark ? AppColors.statusGoodDark : AppColors.statusGoodLight,
      statusWarn: isDark ? AppColors.statusWarnDark : AppColors.statusWarnLight,
      statusBad: isDark ? AppColors.statusBadDark : AppColors.statusBadLight,
      bodyFillA: isDark ? AppColors.bodyFillADark : AppColors.bodyFillALight,
      bodyFillB: isDark ? AppColors.bodyFillBDark : AppColors.bodyFillBLight,
    );
  }

  /// Palette derived from a mh3nj theme with the same token math the web
  /// and desktop `themeEngine.ts` applies to CSS variables.
  factory OmniColors.fromTheme(Mh3njTheme t) {
    final isDark = t.isDark;
    final accent = t.accent;
    return OmniColors._(
      brightness: isDark ? Brightness.dark : Brightness.light,
      brand: accent,
      brandHover: _adjustBrightness(accent, isDark ? 12 : -12),
      brandInk: _contrastInk(accent),
      bgPrimary: t.bgPrimary,
      bgSecondary: _adjustBrightness(t.bgPrimary, isDark ? 5 : -3),
      bgTertiary: _adjustBrightness(t.surface, isDark ? 8 : -5),
      surface: t.surface,
      surfaceHover: t.surfaceHover,
      textPrimary: t.textPrimary,
      textSecondary: _mix(t.textPrimary, t.textMuted, 0.35),
      textTertiary: _mix(t.textMuted, t.bgPrimary, 0.2),
      textMuted: t.textMuted,
      border: t.border,
      borderMedium: _adjustBrightness(t.border, isDark ? 12 : -12),
      statusGood: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
      statusWarn: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      statusBad: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      bodyFillA: isDark ? AppColors.bodyFillADark : AppColors.bodyFillALight,
      bodyFillB: isDark ? AppColors.bodyFillBDark : AppColors.bodyFillBLight,
    );
  }

  bool get isDark => brightness == Brightness.dark;
  Color get accent => brand;
  Color get accentText => brandInk;
  Color get accentSoft => brand.withValues(alpha: isDark ? 0.16 : 0.12);
  List<Color> get brandGradient => [brand, brandHover];

  @override
  OmniColors copyWith() => this;

  @override
  OmniColors lerp(ThemeExtension<OmniColors>? other, double t) {
    if (other is! OmniColors) return this;
    return t < 0.5 ? this : other;
  }
}

Color _adjustBrightness(Color color, double percent) {
  int ch(double v) {
    final amt = (2.55 * percent).round();
    return (v.round() + amt).clamp(0, 255);
  }

  return Color.fromARGB(
    color.a * 255 ~/ 1,
    ch(color.r * 255),
    ch(color.g * 255),
    ch(color.b * 255),
  );
}

Color _mix(Color a, Color b, double ratioB) {
  double mix(double x, double y) => x * (1 - ratioB) + y * ratioB;
  return Color.fromARGB(
    255,
    (mix(a.r * 255, b.r * 255)).round().clamp(0, 255),
    (mix(a.g * 255, b.g * 255)).round().clamp(0, 255),
    (mix(a.b * 255, b.b * 255)).round().clamp(0, 255),
  );
}

/// WCAG 2.1 relative luminance contrast ink (matches themeEngine.ts).
Color _contrastInk(Color c) {
  double lin(double v) => v <= 0.03928 ? v / 12.92 : _pow((v + 0.055) / 1.055, 2.4);
  final r = c.r;
  final g = c.g;
  final b = c.b;
  final l = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  final contrastWhite = (1.0 + 0.05) / (l + 0.05);
  final contrastDark = (l + 0.05) / (0.008 + 0.05);
  return contrastDark >= contrastWhite ? const Color(0xFF0B1411) : const Color(0xFFFFFFFF);
}

double _pow(double x, double exp) {
  if (exp == 2.4) {
    // x^2.4 = x^2 * x^0.4 via exp/ln not needed; good approximation for palette ink.
    return x * x * _nthRoot(x * x, 5);
  }
  return x;
}

double _nthRoot(double value, int n) {
  if (value <= 0) return 0;
  var guess = value;
  for (var i = 0; i < 12; i++) {
    guess = ((n - 1) * guess + value / _ipow(guess, n - 1)) / n;
  }
  return guess;
}

double _ipow(double base, int exp) {
  var result = 1.0;
  for (var i = 0; i < exp; i++) {
    result *= base;
  }
  return result;
}

extension OmniColorsContext on BuildContext {
  OmniColors get colors {
    final ext = Theme.of(this).extension<OmniColors>();
    return ext ?? OmniColors(Theme.of(this).brightness);
  }
}
