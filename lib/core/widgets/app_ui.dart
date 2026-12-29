import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';
import 'app_logo.dart';

/// Small shared building blocks used by the dashboard, project and task
/// surfaces so badges, icon tiles and progress bars look identical
/// everywhere instead of being re-drawn per screen.

/// The mark from the app icon.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: AppLogoPainter(
      background: AppColors.primary(context),
      foreground: AppColors.onPrimary(context),
    ),
  );
}

/// The screens before the planner opens: the app's mark over a few words, in
/// the middle of the page.
class AppOpeningPage extends StatelessWidget {
  const AppOpeningPage({
    super.key,
    required this.title,
    this.message,
    this.action,
  });

  final String title;
  final String? message;

  /// What to do next; shows that the app is busy when null.
  final Widget? action;

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AppLayout.constrain(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppMark(size: 60),
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppText.display(context),
                ),
                if (message case final message?) ...[
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppText.bodySecondary(context),
                  ),
                ],
                const SizedBox(height: 32),
                // As high as a button, so nothing moves when it changes.
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Center(
                    heightFactor: 1,
                    child:
                        action ?? const CupertinoActivityIndicator(radius: 12),
                  ),
                ),
              ],
            ),
            maxWidth: 360,
          ),
        ),
      ),
    ),
  );
}

/// The quiet icon in front of a row: a grey tile, as in the menus and records.
class AppRowIcon extends StatelessWidget {
  const AppRowIcon(IconData this.icon, {super.key, this.color}) : faIcon = null;

  /// With one of the Font Awesome icons that wallets use.
  const AppRowIcon.fa(FaIconData this.faIcon, {super.key, this.color})
    : icon = null;

  final IconData? icon;
  final FaIconData? faIcon;

  /// A colour the user picked, or none.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final foreground = color == null
        ? AppColors.secondaryLabel(context)
        : AppText.readable(context, color!);
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            color?.withValues(alpha: 0.12) ??
            AppColors.elevatedBackground(context),
        borderRadius: BorderRadius.circular(11),
      ),
      child: faIcon == null
          ? Icon(icon, size: 18, color: foreground)
          : FaIcon(faIcon, size: 15, color: foreground),
    );
  }
}

/// The title of a list, with how many items it has.
class CountedHeading extends StatelessWidget {
  const CountedHeading({
    super.key,
    required this.title,
    required this.count,
    this.color,
  });

  final String title;
  final int count;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 7,
    children: [
      Flexible(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.cardTitle(context).copyWith(color: color),
          ),
        ),
      ),
      AppBadge('$count', color: color),
    ],
  );
}

/// A short label in a tinted pill: a count, a status or a fact.
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.color, this.icon});

  final String label;

  /// Grey when null.
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    final foreground = color == null
        ? AppColors.secondaryLabel(context)
        : AppText.readable(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color:
            color?.withValues(alpha: 0.1) ??
            AppColors.elevatedBackground(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (icon != null) Icon(icon, size: 12, color: foreground),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption(context).copyWith(
                color: foreground,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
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
    this.track,
  });

  final double value;
  final double height;
  final Color? color;

  /// The unfilled part, for bars that sit on a coloured surface.
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final fill =
        color ??
        (v >= 1 ? AppColors.success(context) : AppColors.primary(context));
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: track ?? AppColors.elevatedBackground(context),
        borderRadius: BorderRadius.circular(height),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: v),
        duration: AppMotion.of(context, const Duration(milliseconds: 420)),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: animated,
            child: Container(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    );
  }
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

/// One line of a flat list: what it is, an optional second line, and a value
/// or control at the end. A thin line parts it from the next row.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleStyle,
    this.divider = true,
    this.minHeight = 58,
    this.stacks = false,
  });

  final Widget? leading;
  final String title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;
  final bool divider;
  final double minHeight;

  /// Puts a wide [trailing] under the text on phones with large text.
  final bool stacks;

  @override
  Widget build(BuildContext context) {
    final below =
        stacks &&
        trailing != null &&
        AppLayout.of(context).isCompact &&
        MediaQuery.textScalerOf(context).scale(1) > 1.25;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: titleStyle ?? AppText.body(context)),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: DefaultTextStyle(
              style: AppText.bodySecondary(context),
              child: subtitle!,
            ),
          ),
        if (below)
          Padding(padding: const EdgeInsets.only(top: 8), child: trailing!),
      ],
    );
    Widget row = Container(
      constraints: BoxConstraints(
        minHeight: AppDensity.space(
          context,
          minHeight,
          compact: math.max(44, minHeight - 14),
        ),
      ),
      padding: EdgeInsets.symmetric(
        vertical: AppDensity.space(context, 8, compact: 4),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(child: text),
          if (trailing != null && !below) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
    if (onTap != null) {
      row = CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: row,
      );
    }
    return divider
        ? DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.separator(context)),
              ),
            ),
            child: row,
          )
        : row;
  }
}

/// A heading with an optional value or link at its end.
class SectionHeading extends StatelessWidget {
  const SectionHeading({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, style: AppText.cardTitle(context)),
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 12), trailing!],
    ],
  );
}

/// An action written as a word, with an optional icon before it.
class AppTextButton extends StatelessWidget {
  const AppTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.alignment = Alignment.center,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Where a word shorter than the button stands in it.
  final AlignmentGeometry alignment;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.primaryText(context);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      alignment: alignment,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (icon != null) Icon(icon, size: 18, color: color),
          Flexible(
            child: Text(
              label,
              style: AppText.body(
                context,
              ).copyWith(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// The main action of a page or panel.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// A quieter, tinted button for the action beside the main one.
  final bool secondary;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = onPressed == null
        ? AppColors.secondaryLabel(context)
        : secondary
        ? AppColors.primaryText(context)
        : AppColors.onPrimary(context);
    return CupertinoButton(
      padding: compact
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.md,
            ),
      minimumSize: const Size(44, 44),
      color: secondary
          ? AppColors.selected(context)
          : AppColors.primary(context),
      disabledColor: AppColors.elevatedBackground(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (icon != null) Icon(icon, size: 16, color: foreground),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppText.body(context).copyWith(
                fontSize: compact ? 14 : null,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A large amount under its label, always on one line.
class AppBalance extends StatelessWidget {
  const AppBalance({
    super.key,
    required this.label,
    required this.amount,
    this.negative = false,
  });

  final String label;

  /// Already formatted, so hidden amounts stay hidden.
  final String amount;
  final bool negative;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppText.body(
          context,
        ).copyWith(color: AppColors.secondaryLabel(context)),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          amount,
          textDirection: TextDirection.ltr,
          style: AppText.balance(
            context,
            wide: !AppLayout.of(context).isCompact,
          ).copyWith(color: negative ? AppColors.danger(context) : null),
        ),
      ),
    ],
  );
}
