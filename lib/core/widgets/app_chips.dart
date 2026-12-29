import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// Single selectable filter/choice chip used across task filters, project
/// filters and the task type picker. Selected chips fill with the text
/// color, unselected ones sit on the elevated surface with a hairline.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.backgroundColor(context)
        : AppColors.secondaryLabel(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AppClickable(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        // The target is taller than the chip that is drawn.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedContainer(
              duration: AppMotion.of(
                context,
                const Duration(milliseconds: 140),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm + 2,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.label.resolveFrom(context)
                    : AppColors.elevatedBackground(context),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(
                  color: selected
                      ? AppColors.label.resolveFrom(context)
                      : AppColors.separator(context),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 13, color: color),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Text(
                    label,
                    style: AppText.caption(context).copyWith(
                      color: color,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
