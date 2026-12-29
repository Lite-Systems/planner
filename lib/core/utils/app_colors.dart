import 'package:flutter/cupertino.dart';

/// Every colour differs between light and dark, so widgets read them through
/// the methods that take a [BuildContext]. The constants are for const
/// Cupertino styles, which resolve them on their own; anywhere else an
/// unresolved constant would always show its light version.
class AppColors {
  // Surfaces and text
  static const background = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0xFF0B1F23),
  );
  static const panel = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFF1F6F6),
    darkColor: Color(0xFF132D32),
  );
  static const elevated = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFE3ECEE),
    darkColor: Color(0xFF1C3B41),
  );
  static const outline = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFD9E4E5),
    darkColor: Color(0xFF24434A),
  );

  /// Borders of checkboxes, which must be seen to be used.
  static const control = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF7B9196),
    darkColor: Color(0xFF6F8A90),
  );
  static const label = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF12292D),
    darkColor: Color(0xFFEAF3F4),
  );
  static const muted = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF526569),
    darkColor: Color(0xFFA1B6BA),
  );

  // Ink teal: the main action, the current place and progress.
  static const primaryFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF17565F),
    darkColor: Color(0xFF7CC7D2),
  );
  static const onPrimaryFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0xFF08262C),
  );

  /// Teal for text and icons on regular surfaces.
  static const primaryTextColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF17565F),
    darkColor: Color(0xFF8FD3DD),
  );

  /// The current item in navigation and lists.
  static const selectedFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFDCEBED),
    darkColor: Color(0xFF1D434A),
  );

  // The meter: the running task's panel, dark in both themes.
  static const meterFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF0E3238),
    darkColor: Color(0xFF124049),
  );
  static const meterLineFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF2C525A),
    darkColor: Color(0xFF34626B),
  );
  static const Color onMeter = Color(0xFFF2F9FA);
  static const onMeterMutedText = CupertinoDynamicColor.withBrightness(
    color: Color(0xFFA9C3C8),
    darkColor: Color(0xFFB1CACE),
  );

  /// Sky blue from the logo. It only means that a timer is running.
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

  // Chart bars. A legend and labels tell them apart as well.
  static const chartIncomeFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF17565F),
    darkColor: Color(0xFF7CC7D2),
  );
  static const chartExpenseFill = CupertinoDynamicColor.withBrightness(
    color: Color(0xFF8FA9AE),
    darkColor: Color(0xFF55747B),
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

  static Color primary(BuildContext context) =>
      primaryFill.resolveFrom(context);

  static Color onPrimary(BuildContext context) =>
      onPrimaryFill.resolveFrom(context);

  static Color primaryText(BuildContext context) =>
      primaryTextColor.resolveFrom(context);

  static Color selected(BuildContext context) =>
      selectedFill.resolveFrom(context);

  static Color meter(BuildContext context) => meterFill.resolveFrom(context);

  static Color meterLine(BuildContext context) =>
      meterLineFill.resolveFrom(context);

  static Color onMeterMuted(BuildContext context) =>
      onMeterMutedText.resolveFrom(context);

  static Color success(BuildContext context) =>
      successText.resolveFrom(context);

  static Color danger(BuildContext context) => dangerText.resolveFrom(context);

  static Color chartIncome(BuildContext context) =>
      chartIncomeFill.resolveFrom(context);

  static Color chartExpense(BuildContext context) =>
      chartExpenseFill.resolveFrom(context);
}
