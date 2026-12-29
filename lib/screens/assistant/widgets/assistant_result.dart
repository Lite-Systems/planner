import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/agent_run.dart';
import '../../../providers/agent_provider.dart';
import '../../../providers/settings_provider.dart';
import '../assistant_actions.dart';
import '../assistant_run_screen.dart';
import 'agent_markdown.dart';

IconData agentRunIcon(AgentRunKind kind) => switch (kind) {
  AgentRunKind.brief => CupertinoIcons.sun_max,
  AgentRunKind.project => CupertinoIcons.briefcase,
  AgentRunKind.ask => CupertinoIcons.chat_bubble_text,
};

int openSuggestions(AgentRun run) =>
    run.suggestions.where((s) => s.state == SuggestionState.open).length;

/// What a result is called. While amounts are hidden it is only its kind,
/// because the text may name some.
String agentRunTitle(AgentRun run, {required bool hidden}) {
  if (hidden) return agentRunKindLabel(run.kind);
  if (run.kind == AgentRunKind.ask && run.question.isNotEmpty) {
    return run.question;
  }
  return run.title.isEmpty ? agentRunKindLabel(run.kind) : run.title;
}

void openAssistantRun(BuildContext context, AgentRun run) => Navigator.of(
  context,
).push(NoAnimationPageRoute(builder: (_) => AssistantRunScreen(id: run.id)));

/// The icon of a kind of result on a tinted tile.
class AgentRunIcon extends StatelessWidget {
  const AgentRunIcon(this.run, {super.key});

  final AgentRun run;

  @override
  Widget build(BuildContext context) {
    final color = run.failed
        ? AppColors.danger(context)
        : AppColors.primaryText(context);
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: run.failed
            ? color.withValues(alpha: 0.1)
            : AppColors.selected(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(
        run.failed
            ? CupertinoIcons.exclamationmark_triangle
            : agentRunIcon(run.kind),
        size: 18,
        color: color,
      ),
    );
  }
}

/// Whether a result failed or still has suggestions to look at.
class AgentRunStatus extends StatelessWidget {
  const AgentRunStatus(this.run, {super.key});

  final AgentRun run;

  static bool shows(AgentRun run) =>
      run.isFinished && (run.failed || openSuggestions(run) > 0);

  @override
  Widget build(BuildContext context) => run.failed
      ? AppBadge('assistantFailed'.tr(), color: AppColors.danger(context))
      : AppBadge(
          'assistantOpenSuggestions'.tr(
            namedArgs: {'count': '${openSuggestions(run)}'},
          ),
          color: AppColors.primaryText(context),
        );
}

/// One result in a list.
class AgentRunTile extends StatelessWidget {
  const AgentRunTile({super.key, required this.run, this.preview = false});

  final AgentRun run;

  /// Shows the start of the summary.
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final hidden = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final provider = context.read<AgentProvider>();
    final summary = preview && !hidden && run.isFinished && !run.failed
        ? agentPlainText(run.summary)
        : '';
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      minimumSize: const Size(44, 44),
      onPressed: () => openAssistantRun(context, run),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          AgentRunIcon(run),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Text(
                  agentRunTitle(run, hidden: hidden),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(
                    context,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                if (summary.isNotEmpty)
                  Text(
                    summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodySecondary(context).copyWith(height: 1.4),
                  ),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      run.isFinished
                          ? agentRunTime(context, run)
                          : (run.status == 'waiting'
                                    ? 'assistantWaiting'
                                    : 'assistantWorking')
                                .tr(
                                  namedArgs: {
                                    'agent': provider.agentName(run.agent),
                                  },
                                ),
                      style: AppText.caption(context),
                    ),
                    if (AgentRunStatus.shows(run)) AgentRunStatus(run),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: run.isFinished
                ? const CupertinoListTileChevron()
                : const CupertinoActivityIndicator(radius: 8),
          ),
        ],
      ),
    );
  }
}
