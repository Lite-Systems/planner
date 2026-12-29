import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../models/agent_run.dart';
import '../../../providers/agent_provider.dart';
import '../../../providers/settings_provider.dart';
import '../assistant_run_screen.dart';
import 'agent_markdown.dart';

/// Today's brief from the assistant, or nothing when there is none.
class AssistantBriefCard extends StatelessWidget {
  const AssistantBriefCard({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final brief = context.select<AgentProvider?, AgentRun?>(
      (provider) => provider?.todaysBrief,
    );
    if (brief == null) return const SizedBox.shrink();
    // The brief can name amounts.
    final hidden = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    return Padding(
      padding: padding,
      child: CupertinoButton(
        key: const ValueKey('assistant-brief-card'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onPressed: () => Navigator.of(context).push(
          NoAnimationPageRoute(
            builder: (_) => AssistantRunScreen(id: brief.id),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Icon(
                        CupertinoIcons.sparkles,
                        size: 16,
                        color: AppColors.secondaryLabel(context),
                      ),
                      Flexible(
                        child: Text(
                          'morningBrief'.tr(),
                          style: AppText.bodySecondary(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    hidden || brief.title.isEmpty
                        ? 'assistantResultReady'.tr()
                        : brief.title,
                    style: AppText.cardTitle(context),
                  ),
                  if (!hidden) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      agentPlainText(brief.summary),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySecondary(
                        context,
                      ).copyWith(height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            const CupertinoListTileChevron(),
          ],
        ),
      ),
    );
  }
}
