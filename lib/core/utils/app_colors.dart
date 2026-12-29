import 'package:flutter/cupertino.dart';

import 'app_palette.dart';

/// Every colour differs between light and dark, so widgets read them through
/// the methods that take a [BuildContext]. The constants are for const
/// Cupertino styles, which resolve them on their own; anywhere else an
/// unresolved constant would always show its light version.
class AppColors {
  // Surfaces and text: neutral slate, so any primary colour fits them.
  static const background = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0xFF0E1014),
  );
  static const panel = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFF5F6F8),
    darkColor: Color(0xFF171A20),
  );
  static const elevated = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFEAECF0),
    darkColor: Color(0xFF22262E),
  );
  static const outline = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFE1E4EA),
    darkColor: Color(0xFF2B3039),
  );

  /// Borders of checkboxes, which must be seen to be used.
  static const control = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF7E8696),
    darkColor: Color(0xFF7A8292),
  );
  static const label = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF111827),
    darkColor: Color(0xFFEEF0F4),
  );
  static const muted = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF596273),
    darkColor: Color(0xFFA4ACBB),
  );

  /// Text on the meter, which is dark in both themes.
  static const Color onMeter = Color(0xFFF5F6FA);

  /// Sky blue. It only means that a timer is running.
  static const Color live = Color(0xFF2FB4F0);
  static const Color onLive = Color(0xFF06222D);

  // Status: green for money received and finished work, red for overdue work
  // and for deleting.
  static const successText = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF1A754B),
    darkColor: Color(0xFF6FD0A0),
  );
  static const dangerText = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFB3261E),
    darkColor: Color(0xFFFF9D94),
  );

  /// Choices for wallets, categories and members. The user's own colours, so
  /// they stay as they were picked.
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

  static bool isDark(BuildContext context) =>
      CupertinoTheme.brightnessOf(context) == Brightness.dark;

  /// The colours that follow the chosen primary colour.
  static AppShades shades(BuildContext context) =>
      AppPaletteScope.of(context).of(CupertinoTheme.brightnessOf(context));

  /// [color] as text or an icon on a regular surface or on its own tint.
  /// Colors picked by the user are deepened on light surfaces and lightened
  /// on dark ones where they need it; the app's own colors stay as they are.
  static Color readableOn(Color color, {required bool dark}) {
    final luminance = color.computeLuminance();
    if (dark) {
      return luminance > 0.34
          ? color
          : Color.lerp(color, CupertinoColors.white, 0.45)!;
    }
    return luminance < 0.15
        ? color
        : Color.lerp(color, CupertinoColors.black, 0.42)!;
  }

  static Color backgroundColor(BuildContext context) =>
      background.resolveFrom(context);

  static Color cardBackground(BuildContext context) =>
      panel.resolveFrom(context);

  static Color elevatedBackground(BuildContext context) =>
      elevated.resolveFrom(context);

  static Color separator(BuildContext context) => outline.resolveFrom(context);

  static Color controlBorder(BuildContext context) =>
      control.resolveFrom(context);

  static Color secondaryLabel(BuildContext context) =>
      muted.resolveFrom(context);

  // The main action, the current place and progress.
  static Color primary(BuildContext context) => shades(context).primary;

  static Color onPrimary(BuildContext context) => shades(context).onPrimary;

  /// The primary colour for text and icons on regular surfaces.
  static Color primaryText(BuildContext context) => shades(context).primary;

  /// The current item in navigation and lists.
  static Color selected(BuildContext context) => shades(context).selected;

  // The meter: the running task's panel, dark in both themes.
  static Color meter(BuildContext context) => shades(context).meter;

  static Color meterLine(BuildContext context) => shades(context).meterLine;

  static Color onMeterMuted(BuildContext context) =>
      shades(context).onMeterMuted;

  static Color success(BuildContext context) =>
      successText.resolveFrom(context);

  static Color danger(BuildContext context) => dangerText.resolveFrom(context);

  // Chart bars. A legend and labels tell them apart as well.
  static Color chartIncome(BuildContext context) => shades(context).primary;

  static Color chartExpense(BuildContext context) =>
      shades(context).chartExpense;
}
