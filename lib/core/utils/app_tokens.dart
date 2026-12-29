/// Design tokens — the single source of truth for radii, spacing, motion
/// and typography. Screens should consume these instead of hand-rolling
/// values, so the app keeps one consistent visual language across mobile
/// and desktop.
///
/// Token styles that depend on brightness take a [BuildContext] so dark mode
/// is resolved at call sites.
library;

import 'package:flutter/cupertino.dart';

import 'app_colors.dart';

// ── Radius ───────────────────────────────────────────────────────────────────

abstract final class AppRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

// ── Spacing ──────────────────────────────────────────────────────────────────

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Horizontal screen gutter for content that isn't inside [AppLayout].
  static const EdgeInsets screenH = EdgeInsets.symmetric(horizontal: 16);
}

// ── Typography ───────────────────────────────────────────────────────────────

abstract final class AppText {
  static const String family = 'IBM Plex Sans Arabic';

  /// Page-level display ("Dashboard overview").
  static TextStyle display(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 28,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: _label(context),
  );

  /// Title of a main page.
  static TextStyle pageTitle(BuildContext context, {required bool wide}) =>
      display(context).copyWith(fontSize: wide ? 28 : 24, height: 1.25);

  /// The clock on Today's meter.
  static TextStyle timer(BuildContext context, {required bool wide}) =>
      TextStyle(
        fontFamily: family,
        fontSize: wide ? 68 : 50,
        height: 1.15,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: _label(context),
      );

  /// The one large amount of a page.
  static TextStyle balance(BuildContext context, {required bool wide}) => timer(
    context,
    wide: wide,
  ).copyWith(fontSize: wide ? 54 : 44, height: 1.25);

  /// Section titles ("Recent projects").
  static TextStyle sectionTitle(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: _label(context),
  );

  /// Card headings ("Tasks progress").
  static TextStyle heading(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: _label(context),
  );

  /// Card titles ("Recent income").
  static TextStyle cardTitle(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: _label(context),
  );

  /// Primary body copy.
  static TextStyle body(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: _label(context),
  );

  /// Hint inside an empty field. The system's grey is too faint to read.
  static TextStyle placeholder(BuildContext context) =>
      body(context).copyWith(color: AppColors.secondaryLabel(context));

  /// Text on a sticky note.
  static TextStyle note(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: _label(context),
  );

  /// Supporting copy inside cards.
  static TextStyle bodySecondary(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.secondaryLabel(context),
  );

  /// Timestamps, badges, metadata.
  static TextStyle caption(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.secondaryLabel(context),
  );

  /// Smallest label size in the interface.
  static TextStyle micro(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.secondaryLabel(context),
  );

  /// Money amounts (emphasized, tabular figures for stable width).
  static TextStyle amount(BuildContext context, Color color) => TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: readable(context, color),
  );

  /// [color] as text or an icon on a regular surface or on its own tint.
  /// Colors picked by the user are deepened on light surfaces and lightened
  /// on dark ones where they need it; the app's own colors stay as they are.
  static Color readable(BuildContext context, Color color) {
    final luminance = color.computeLuminance();
    if (AppColors.isDark(context)) {
      return luminance > 0.34
          ? color
          : Color.lerp(color, CupertinoColors.white, 0.45)!;
    }
    return luminance < 0.15
        ? color
        : Color.lerp(color, CupertinoColors.black, 0.42)!;
  }

  /// The total above a list of records.
  static TextStyle total(BuildContext context) => TextStyle(
    fontFamily: family,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: _label(context),
  );

  static Color _label(BuildContext context) =>
      AppColors.label.resolveFrom(context);
}

// ── Motion ───────────────────────────────────────────────────────────────────

abstract final class AppMotion {
  /// [duration], or none when the system asks for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

// ── Card decoration ──────────────────────────────────────────────────────────

abstract final class AppCard {
  /// Standard flat surface. The fill sets it apart from the page, so it has
  /// no border of its own.
  static BoxDecoration container(
    BuildContext context, {
    double radius = AppRadius.xl,
    Color? color,
    BoxBorder? border,
  }) => BoxDecoration(
    color: color ?? AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(radius),
    border: border,
  );
}

// ── Interaction ──────────────────────────────────────────────────────────────

/// Tap target with desktop-appropriate cursor feedback. Wrap every custom
/// GestureDetector row/card so mouse users get a pointer cursor — a plain
/// GestureDetector shows the default arrow and feels dead on desktop.
class AppClickable extends StatelessWidget {
  const AppClickable({
    super.key,
    required this.onTap,
    required this.child,
    this.cursor = SystemMouseCursors.click,
    this.behavior,
  });

  final GestureTapCallback? onTap;
  final Widget child;
  final MouseCursor cursor;
  final HitTestBehavior? behavior;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: cursor,
      child: GestureDetector(onTap: onTap, behavior: behavior, child: child),
    );
  }
}
