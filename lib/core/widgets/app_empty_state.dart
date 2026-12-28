import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// Reusable empty state: tinted icon, title, optional supporting copy and
/// optional call-to-action button. Replaces the bare centered text used by
/// dashboard sections, the projects list and the task list.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.ctaLabel,
    this.onCta,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? ctaLabel;
  final VoidCallback? onCta;

  /// Compact renders inside small dashboard panels; the default variant is
  /// used for full-height list placeholders.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconTile = Container(
      width: compact ? 40 : 56,
      height: compact ? 40 : 56,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(compact ? 13 : 17),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
      ),
      child: Icon(
        icon,
        size: compact ? 19 : 26,
        color: AppColors.primary.withValues(alpha: 0.85),
      ),
    );

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: compact
              ? AppText.bodySecondary(context)
              : AppText.body(context).copyWith(fontWeight: FontWeight.w600),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: compact
                ? AppText.micro(context)
                : AppText.bodySecondary(context),
          ),
        ],
      ],
    );

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: compact ? AppSpacing.lg : AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconTile,
            SizedBox(height: compact ? AppSpacing.sm + 2 : AppSpacing.md),
            texts,
            if (onCta != null && ctaLabel != null) ...[
              SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm + 2,
                ),
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                minimumSize: const Size(44, 40),
                onPressed: onCta,
                child: Text(
                  ctaLabel!,
                  style: AppText.caption(context).copyWith(
                    color: AppColors.primaryText(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
