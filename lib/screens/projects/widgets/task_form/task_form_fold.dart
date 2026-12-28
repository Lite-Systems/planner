import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';

/// Collapsible task-form section with a one-line summary when collapsed.
class TaskFormFold extends StatelessWidget {
  const TaskFormFold({
    super.key,
    required this.title,
    required this.summary,
    required this.expanded,
    required this.onToggle,
    required this.child,
    this.forceOpen = false,
  });

  final String title;
  final String summary;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;
  final bool forceOpen;

  bool get isOpen => forceOpen || expanded;

  @override
  Widget build(BuildContext context) {
    if (forceOpen) {
      return _panel(context, child);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: isOpen,
          child: AppClickable(
            onTap: onToggle,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              decoration: AppCard.container(context, radius: AppRadius.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isOpen
                        ? CupertinoIcons.chevron_down
                        : CupertinoIcons.chevron_forward,
                    size: 16,
                    color: AppColors.secondaryLabel(context),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          style: AppText.body(context).copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isOpen) ...[
          const SizedBox(height: AppSpacing.sm),
          _panel(context, child),
        ],
      ],
    );
  }

  Widget _panel(BuildContext context, Widget body) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.container(context),
        child: body,
      );
}