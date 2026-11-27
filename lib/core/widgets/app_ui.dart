import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// Small shared building blocks used by the dashboard, project and task
/// surfaces so badges, icon tiles and progress bars look identical
/// everywhere instead of being re-drawn per screen.

/// Tinted rounded square holding an icon (list leading, metric cards…).
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 38,
    this.iconSize,
    this.filled = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double? iconSize;

  /// Filled tiles use the solid color with a white glyph (brand accents);
  /// the default is a soft tint that reads well in both themes.
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: filled ? color : color.withValues(alpha: 0.12),
      gradient: filled
          ? LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [Color.lerp(color, CupertinoColors.white, 0.12)!, color],
            )
          : null,
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Icon(
      icon,
      size: iconSize ?? size * 0.46,
      color: filled ? CupertinoColors.white : color,
    ),
  );
}

/// Pill badge with an optional leading dot or icon.
class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dot = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final fg = AppColors.isDark(context)
        ? Color.lerp(color, CupertinoColors.white, 0.2)!
        : Color.lerp(color, CupertinoColors.black, 0.12)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.micro(
                context,
              ).copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded, animated linear progress bar.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.value,
    this.height = 6,
    this.color,
    this.gradient,
  });

  final double value;
  final double height;
  final Color? color;
  final List<Color>? gradient;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final fill = color ?? (v >= 1 ? AppColors.success : AppColors.primary);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.elevatedBackground(context),
        borderRadius: BorderRadius.circular(height),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: v),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: animated,
            child: Container(
              decoration: BoxDecoration(
                color: gradient == null ? fill : null,
                gradient: gradient == null
                    ? null
                    : LinearGradient(colors: gradient!),
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular progress ring with a centered child (usually the percentage).
class AppProgressRing extends StatelessWidget {
  const AppProgressRing({
    super.key,
    required this.value,
    this.size = 84,
    this.stroke = 9,
    this.color = AppColors.primary,
    this.child,
  });

  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final track = AppColors.elevatedBackground(context);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: v),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, animated, child) => CustomPaint(
          painter: _RingPainter(
            value: animated,
            stroke: stroke,
            color: color,
            track: track,
          ),
          child: Center(child: child),
        ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.stroke,
    required this.color,
    required this.track,
  });

  final double value;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(arcRect, 0, 6.283185307179586, false, base);
    if (value <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -1.5707963267948966,
        endAngle: 4.71238898038469,
        colors: [Color.lerp(color, CupertinoColors.white, 0.35)!, color],
        transform: const GradientRotation(-1.5707963267948966),
      ).createShader(rect);
    canvas.drawArc(
      arcRect,
      -1.5707963267948966,
      6.283185307179586 * value,
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}

/// Thin full-width divider used inside grouped panels.
class AppDivider extends StatelessWidget {
  const AppDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: indent),
    child: Container(height: 1, color: AppColors.separator(context)),
  );
}

/// Visual status color for project task states.
Color taskStatusColor(String status) => switch (status) {
  'done' || 'completed' => AppColors.success,
  'inProgress' => AppColors.info,
  _ => AppColors.warning,
};
