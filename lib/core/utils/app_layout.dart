import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

class AppLayout {
  static const compactMax = 600.0;
  static const mediumMax = 1024.0;

  /// Page width that fits a list and its details side by side. Pages sit
  /// beside the navigation, so this is less than the window's [mediumMax].
  static const twoColumnsMin = 780.0;
  static const formMaxWidth = 560.0;
  static const sheetMaxWidth = 480.0;

  final double width;

  const AppLayout(this.width);

  factory AppLayout.of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLayoutScope>();
    if (scope != null) return scope.layout;
    return AppLayout(MediaQuery.sizeOf(context).width);
  }

  bool get isCompact => width < compactMax;
  bool get isMedium => width >= compactMax && width < mediumMax;
  bool get isExpanded => width >= mediumMax;
  bool get isDesktop => !isCompact;
  bool get twoColumns => width >= twoColumnsMin;

  static Widget constrain(Widget child, {double maxWidth = formMaxWidth}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : double.infinity,
            ),
            child: SizedBox(width: double.infinity, child: child),
          ),
        );
      },
    );
  }

  static Widget sheet(BuildContext context, Widget child) {
    if (AppLayout.of(context).isCompact) return child;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: sheetMaxWidth),
        child: child,
      ),
    );
  }
}

/// Rebuilds on every window resize, but only notifies dependents when the
/// breakpoint class changes — so desktop drag-resize does not rebuild the app.
class AppLayoutHost extends StatelessWidget {
  const AppLayoutHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppLayoutScope(
      layout: AppLayout(MediaQuery.sizeOf(context).width),
      child: child,
    );
  }
}

class AppLayoutScope extends InheritedWidget {
  const AppLayoutScope({super.key, required this.layout, required super.child});

  final AppLayout layout;

  @override
  bool updateShouldNotify(AppLayoutScope oldWidget) =>
      layout.isDesktop != oldWidget.layout.isDesktop ||
      layout.isExpanded != oldWidget.layout.isExpanded ||
      layout.twoColumns != oldWidget.layout.twoColumns;
}

/// Whether lists are set closer together, as chosen in Settings. Only the empty
/// space shrinks: text keeps its size and buttons stay at least 44px tall.
class AppDensity extends InheritedWidget {
  const AppDensity({super.key, required this.compact, required super.child});

  final bool compact;

  /// [normal], or [compact] where lists are set closer together.
  static double space(
    BuildContext context,
    double normal, {
    required double compact,
  }) =>
      context.dependOnInheritedWidgetOfExactType<AppDensity>()?.compact ?? false
      ? compact
      : normal;

  @override
  bool updateShouldNotify(AppDensity oldWidget) => compact != oldWidget.compact;
}

/// The measurements of a main page [width] wide: its outer gutter and, where
/// there is room, a side column beside the main one.
class AppColumns {
  const AppColumns(this.width);

  final double width;

  /// Room inside the side column's scroll area, so that a pressed item or the
  /// details panel is never cut off at its edge.
  static const sideInset = 8.0;

  bool get split => width >= AppLayout.twoColumnsMin;
  bool get _roomy => width >= 960;

  double get gutter => split
      ? math.max(_roomy ? 40 : 28, (width - 1080) / 2)
      : width < AppLayout.compactMax
      ? 16
      : math.max(24, (width - 720) / 2);

  /// Between the main column and the side column's scroll area.
  double get gap => (_roomy ? 48 : 32) - sideInset;

  /// The side column's scroll area, which reaches the page's edge.
  double get side => (_roomy ? 320 : 290) + sideInset + gutter;
}

class AppScrollBehavior extends CupertinoScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    switch (getPlatform(context)) {
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return const ClampingScrollPhysics();
      default:
        return super.getScrollPhysics(context);
    }
  }
}
