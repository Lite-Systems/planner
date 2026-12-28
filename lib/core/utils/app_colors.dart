import 'package:flutter/cupertino.dart';

class AppColors {
  // Primary brand
  static const Color primary = Color(0xFFF97316);
  static const Color primaryLight = Color(0xFFFFB347);
  static const Color primaryDark = Color(0xFFC06000);
  static const Color primaryColor = primary;

  /// Text and icons on [primary]. White only reaches 2.8:1 on this orange.
  static const Color onPrimary = Color(0xFF241206);

  /// Orange for text and icons on regular surfaces, readable in both themes.
  static const primaryTextColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFA84200),
    darkColor: Color(0xFFFFA45C),
  );

  // Navigation and page headers keep the same plum in both themes.
  static const Color plum = Color(0xFF3A1C48);
  static const Color onPlum = Color(0xFFF6ECFA);
  static const Color onPlumMuted = Color(0xFFD3BFDC);

  // Accent
  static const Color accent = Color(0xFF6366F1);
  static const Color accentLight = Color(0xFF818CF8);

  // Semantic
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFF34D399);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerLight = Color(0xFFFCA5A5);
  static const Color info = Color(0xFF3B82F6);

  // Expenses module
  static const Color expensePrimary = primary;
  static const Color expenseSecondary = warning;

  // Gradients
  static const List<Color> primaryGradient = [primary, primary];
  static const List<Color> earningsGradient = [
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
  ];
  static const List<Color> collectedGradient = [
    Color(0xFF10B981),
    Color(0xFF34D399),
  ];
  static const List<Color> pendingGradient = [
    Color(0xFFF59E0B),
    Color(0xFFFBBF24),
  ];
  static const List<Color> expenseGradient = [expensePrimary, expensePrimary];
  static const List<Color> incomeGradient = [
    Color(0xFF10B981),
    Color(0xFF34D399),
  ];
  static const List<Color> netBalanceGradient = [
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
  ];

  // Surfaces (light)
  static const Color surface = Color(0xFFF7F1FA);
  static const Color surfaceAlt = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFE2D6E9);

  // Surfaces (dark)
  static const Color surfaceDark = Color(0xFF21122A);
  static const Color surfaceDarkAlt = Color(0xFF3A2447);
  static const Color cardDark = Color(0xFF2E1A39);
  static const Color cardBorderDark = Color(0xFF4A3157);

  // Dynamic tokens also work in const Cupertino decorations and text styles.
  static const background = CupertinoDynamicColor.withBrightness(
    color: surfaceAlt,
    darkColor: surfaceDark,
  );
  static const panel = CupertinoDynamicColor.withBrightness(
    color: surface,
    darkColor: cardDark,
  );
  static const elevated = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFEEE4F3),
    darkColor: surfaceDarkAlt,
  );
  static const outline = CupertinoDynamicColor.withBrightness(
    color: cardBorder,
    darkColor: cardBorderDark,
  );
  static const label = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF2C1636),
    darkColor: Color(0xFFF6ECFA),
  );
  static const muted = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF705D79),
    darkColor: Color(0xFFBFA9C9),
  );

  // Category palette (for expense categories)
  static const List<Color> categoryPalette = [
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFF10B981),
    Color(0xFF14B8A6),
    Color(0xFF3B82F6),
    Color(0xFF06B6D4),
    Color(0xFF84CC16),
    Color(0xFFF97316),
    Color(0xFF64748B),
  ];

  static Color shadowColor(Color base, {double alpha = 0.15}) =>
      base.withValues(alpha: alpha);

  static bool isDark(BuildContext context) =>
      CupertinoTheme.brightnessOf(context) == Brightness.dark;

  static Color backgroundColor(BuildContext context) =>
      background.resolveFrom(context);

  static Color cardBackground(BuildContext context) =>
      panel.resolveFrom(context);

  static Color elevatedBackground(BuildContext context) =>
      elevated.resolveFrom(context);

  static Color separator(BuildContext context) => outline.resolveFrom(context);

  static Color secondaryLabel(BuildContext context) =>
      muted.resolveFrom(context);

  static Color primaryText(BuildContext context) =>
      primaryTextColor.resolveFrom(context);

  static Color cardShadow(BuildContext context) =>
      CupertinoColors.black.withValues(alpha: isDark(context) ? 0.35 : 0.06);
}
