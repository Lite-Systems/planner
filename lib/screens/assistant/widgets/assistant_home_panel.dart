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
import '../assistant_screen.dart';
import 'agent_markdown.dart';
import 'assistant_result.dart';

void _openAssistant(BuildContext context) => Navigator.of(
  context,
).push(NoAnimationPageRoute(builder: (_) => const AssistantScreen()));

/// The assistant's latest results on Today.
class AssistantHomePanel extends StatelessWidget {
  const AssistantHomePanel({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider?>();
    if (provider == null) return const SizedBox.shrink();
    final runs = provider.runs;
    final active = provider.active.reversed.toList();
    if (runs.isEmpty && active.isEmpty && !provider.isEnabled) {
      final dismissed = context.select<SettingsProvider, bool>(
        (s) => s.assistantPromptHidden,
      );
      if (provider.link != AgentLink.off || !provider.isLoaded || dismissed) {
        return const SizedBox.shrink();
      }
      return Padding(padding: padding, child: const _SetupPrompt());
    }

    final hidden = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final featured =
        provider.todaysBrief ?? runs.where((run) => !run.failed).firstOrNull;
    final others = runs.where((run) => run.id != featured?.id).take(2).toList();
    final open = runs.fold<int>(0, (sum, run) => sum + openSuggestions(run));
    final ready = provider.isReady && provider.defaultAgent != null;

    return Padding(
      padding: padding,
      child: Container(
        key: const ValueKey('assistant-home'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        decoration: AppCard.container(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  CupertinoIcons.sparkles,
                  size: 18,
                  color: AppColors.primaryText(context),
                ),
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'assistant'.tr(),
                          style: AppText.cardTitle(context),
                        ),
                      ),
                      if (open > 0)
                        AppBadge(
                          'assistantOpenSuggestions'.tr(
                            namedArgs: {'count': '$open'},
                          ),
                          color: AppColors.primaryText(context),
                        ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: AppTextButton(
                    key: const ValueKey('assistant-home-all'),
                    label: 'seeAll'.tr(),
                    alignment: AlignmentDirectional.centerEnd,
                    onPressed: () => _openAssistant(context),
                  ),
                ),
              ],
            ),
            for (final run in active)
              AgentRunTile(key: ValueKey('home-run-${run.id}'), run: run),
            if (featured != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _Featured(
                run: featured,
                hidden: hidden,
                agent: provider.agentName(featured.agent),
              ),
            ],
            for (final (index, run) in others.indexed) ...[
              if (index > 0) const AppDivider(),
              AgentRunTile(key: ValueKey('home-run-${run.id}'), run: run),
            ],
            if (runs.isEmpty && active.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(
                  (ready ? 'assistantNoResults' : _linkText(provider)).tr(),
                  style: AppText.bodySecondary(context),
                ),
              ),
            if (ready) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppButton(
                    key: const ValueKey('assistant-home-ask'),
                    label: 'assistantAskQuestion'.tr(),
                    icon: CupertinoIcons.chat_bubble_text,
                    compact: true,
                    onPressed: () => _openAssistant(context),
                  ),
                  AppButton(
                    key: const ValueKey('assistant-home-brief'),
                    label: 'assistantBriefNow'.tr(),
                    icon: CupertinoIcons.sun_max,
                    compact: true,
                    secondary: true,
                    onPressed: () =>
                        startAssistantRun(context, AgentRunKind.brief),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _linkText(AgentProvider provider) => switch (provider.link) {
    AgentLink.connecting => 'assistantConnecting',
    AgentLink.offline => 'assistantHelperOff',
    AgentLink.unpaired => 'assistantPair',
    AgentLink.ready => 'assistantNoAgent',
    AgentLink.off || AgentLink.unsupported => 'assistantNoResults',
  };
}

class _Featured extends StatelessWidget {
  const _Featured({
    required this.run,
    required this.hidden,
    required this.agent,
  });

  final AgentRun run;
  final bool hidden;
  final String agent;

  @override
  Widget build(BuildContext context) {
    final title = hidden
        ? 'assistantResultReady'.tr()
        : run.title.isNotEmpty
        ? run.title
        : agentRunTitle(run, hidden: false);
    final summary = hidden ? '' : agentPlainText(run.summary);
    return CupertinoButton(
      key: const ValueKey('assistant-brief-card'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: () => openAssistantRun(context, run),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.container(
          context,
          radius: AppRadius.lg,
          color: AppColors.backgroundColor(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppBadge(
                  agentRunKindLabel(run.kind),
                  icon: agentRunIcon(run.kind),
                  color: AppColors.primaryText(context),
                ),
                if (AgentRunStatus.shows(run)) AgentRunStatus(run),
              ],
            ),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.heading(context).copyWith(height: 1.3),
            ),
            if (summary.isNotEmpty)
              Text(
                summary,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(context).copyWith(
                  fontSize: 14,
                  height: 1.5,
                  color: AppColors.secondaryLabel(context),
                ),
              ),
            Wrap(
              spacing: AppSpacing.md,
              children: [
                if (!hidden) Text(agent, style: AppText.caption(context)),
                Text(
                  agentRunTime(context, run),
                  style: AppText.caption(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupPrompt extends StatelessWidget {
  const _SetupPrompt();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('assistant-home-setup'),
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.md,
    ),
    decoration: AppCard.container(context, radius: AppRadius.lg),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            CupertinoIcons.sparkles,
            size: 20,
            color: AppColors.primaryText(context),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Text('assistant'.tr(), style: AppText.cardTitle(context)),
              Text(
                'assistantSubtitle'.tr(),
                style: AppText.bodySecondary(context),
              ),
              AppTextButton(
                key: const ValueKey('assistant-home-open'),
                label: 'assistantSetUp'.tr(),
                alignment: AlignmentDirectional.centerStart,
                onPressed: () => _openAssistant(context),
              ),
            ],
          ),
        ),
        CupertinoButton(
          key: const ValueKey('assistant-home-dismiss'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: context.read<SettingsProvider>().hideAssistantPrompt,
          child: Icon(
            CupertinoIcons.xmark,
            size: 16,
            color: AppColors.secondaryLabel(context),
            semanticLabel: 'assistantDismiss'.tr(),
          ),
        ),
      ],
    ),
  );
}
