import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';

/// One stop on a vertical line: a [label], a dot, then [child]. Large text
/// moves the label above the child, where it has room.
class TimelineStop extends StatelessWidget {
  const TimelineStop({
    super.key,
    required this.label,
    required this.child,
    this.highlight = false,
    this.dotColor,
    this.first = false,
    this.last = false,
  });

  final Widget label;
  final Widget child;

  /// Draws the bigger, filled "now" dot.
  final bool highlight;
  final Color? dotColor;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    const axis = 28.0;
    final gutter = largeText ? 0.0 : 48.0;
    final dot = highlight ? 19.0 : 13.0;
    const dotCentre = 23.0;
    return Stack(
      children: [
        PositionedDirectional(
          start: gutter + axis / 2 - 1.5,
          top: first ? dotCentre : 0,
          bottom: last ? null : 0,
          height: last ? dotCentre : null,
          width: 3,
          child: ColoredBox(color: AppColors.separator(context)),
        ),
        PositionedDirectional(
          start: gutter + (axis - dot) / 2,
          top: dotCentre - dot / 2,
          width: dot,
          height: dot,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: highlight
                  ? AppColors.primary
                  : AppColors.backgroundColor(context),
              border: highlight
                  ? null
                  : Border.all(
                      width: 3,
                      color: dotColor ?? AppColors.secondaryLabel(context),
                    ),
            ),
          ),
        ),
        if (!largeText)
          PositionedDirectional(
            top: 13,
            width: gutter,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: label,
            ),
          ),
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: gutter + axis + 6,
            bottom: 14,
          ),
          child: largeText
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: label,
                      ),
                    ),
                    child,
                  ],
                )
              : child,
        ),
      ],
    );
  }
}
