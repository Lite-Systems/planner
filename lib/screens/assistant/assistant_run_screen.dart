import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/agent_run.dart';
import '../../providers/agent_provider.dart';
import '../../providers/settings_provider.dart';
import '../more/more_page.dart';
import 'assistant_actions.dart';
import 'widgets/agent_markdown.dart';
import 'widgets/assistant_result.dart';
import 'widgets/suggestion_card.dart';

String agentRunTime(BuildContext context, AgentRun run) {
  final at = run.createdAt;
  return '${DateFormat.MMMEd(context.locale.toString()).format(at)} '
      '${DateFormat('HH:mm', 'en').format(at)}';
}

/// One run: its progress, then its summary and suggestions.
class AssistantRunScreen extends StatefulWidget {
  const AssistantRunScreen({super.key, required this.id});

  final String id;

  @override
  State<AssistantRunScreen> createState() => _AssistantRunScreenState();
}

class _AssistantRunScreenState extends State<AssistantRunScreen> {
  bool _shown = false;
  bool _copied = false;

  Future<void> _cancel() async {
    final navigator = Navigator.of(context);
    await context.read<AgentProvider>().cancel(widget.id);
    if (mounted) navigator.pop();
  }

  Future<void> _delete() async {
    final provider = context.read<AgentProvider>();
    final navigator = Navigator.of(context);
    final sure = await confirmAssistantAction(
      context,
      title: 'assistantDeleteResult'.tr(),
      message: 'assistantDeleteResultInfo'.tr(),
      action: 'delete'.tr(),
    );
    if (!sure) return;
    if (mounted) navigator.pop();
    await provider.deleteRun(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final hidden = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final run = provider.runById(widget.id);
    return MorePage(
      title: run == null ? 'assistant'.tr() : agentRunKindLabel(run.kind),
      actions: [
        if (run != null && run.isFinished)
          CupertinoButton(
            key: const ValueKey('run-delete'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: _delete,
            child: Icon(
              CupertinoIcons.trash,
              size: 20,
              color: AppColors.secondaryLabel(context),
              semanticLabel: 'delete'.tr(),
            ),
          ),
      ],
      child: run == null
          ? AppEmptyState(
              icon: CupertinoIcons.sparkles,
              title: 'assistantResultGone'.tr(),
            )
          : null,
      children: [
        if (run != null) ...[
          Row(
            spacing: AppSpacing.md,
            children: [
              AgentRunIcon(run),
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppBadge(
                      provider.agentName(run.agent),
                      icon: CupertinoIcons.sparkles,
                      color: AppColors.primaryText(context),
                    ),
                    AppBadge(
                      agentRunTime(context, run),
                      icon: CupertinoIcons.clock,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (run.kind == AgentRunKind.ask && (!hidden || _shown)) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              run.question,
              style: AppText.heading(context).copyWith(height: 1.35),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (!run.isFinished)
            ..._progress(provider, run)
          else if (run.failed)
            ..._failure(provider, run)
          else if (hidden && !_shown)
            ..._cover()
          else
            ..._result(run),
        ],
      ],
    );
  }

  Widget _card(List<Widget> children, {bool centered = false}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.xl),
    decoration: AppCard.container(context),
    child: Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: children,
    ),
  );

  List<Widget> _progress(AgentProvider provider, AgentRun run) => [
    _card(centered: true, [
      const SizedBox(height: AppSpacing.md),
      const CupertinoActivityIndicator(radius: 14),
      const SizedBox(height: AppSpacing.lg),
      Text(
        (run.status == 'waiting' ? 'assistantWaiting' : 'assistantWorking').tr(
          namedArgs: {'agent': provider.agentName(run.agent)},
        ),
        textAlign: TextAlign.center,
        style: AppText.cardTitle(context),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'assistantWorkingInfo'.tr(),
        textAlign: TextAlign.center,
        style: AppText.bodySecondary(context),
      ),
      const SizedBox(height: AppSpacing.lg),
      AppButton(
        key: const ValueKey('run-cancel'),
        label: 'assistantStop'.tr(),
        icon: CupertinoIcons.stop_fill,
        secondary: true,
        compact: true,
        onPressed: _cancel,
      ),
    ]),
  ];

  List<Widget> _failure(AgentProvider provider, AgentRun run) => [
    _card([
      AppBadge(
        'assistantFailed'.tr(),
        icon: CupertinoIcons.exclamationmark_triangle,
        color: AppColors.danger(context),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        agentErrorText(
          run.message == 'projectMissing' ? run.message : run.error,
          provider.agentName(run.agent),
        ),
        style: AppText.body(context).copyWith(height: 1.45),
      ),
      if (run.message != null && run.message != 'projectMissing') ...[
        const SizedBox(height: AppSpacing.sm),
        Text(run.message!, style: AppText.bodySecondary(context)),
      ],
      if (provider.isReady) ...[
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          key: const ValueKey('run-retry'),
          icon: CupertinoIcons.arrow_clockwise,
          onPressed: () => startAssistantRun(
            context,
            run.kind,
            projectIds: run.projectIds,
            question: run.question,
            replace: true,
          ),
          label: 'retry'.tr(),
        ),
      ],
    ]),
  ];

  /// The agent's text can name amounts, which the eye button hides everywhere.
  List<Widget> _cover() => [
    _card([
      Icon(
        CupertinoIcons.eye_slash,
        size: 22,
        color: AppColors.secondaryLabel(context),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text('assistantHidden'.tr(), style: AppText.body(context)),
      const SizedBox(height: AppSpacing.lg),
      AppButton(
        key: const ValueKey('run-show'),
        onPressed: () => setState(() => _shown = true),
        label: 'assistantShow'.tr(),
      ),
    ]),
  ];

  List<Widget> _result(AgentRun run) => [
    _card([
      if (run.title.isNotEmpty) ...[
        Text(
          run.title,
          style: AppText.sectionTitle(context).copyWith(height: 1.35),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      AgentMarkdown(run.summary),
      const SizedBox(height: AppSpacing.md),
      const AppDivider(),
      const SizedBox(height: AppSpacing.xs),
      AppTextButton(
        label: (_copied ? 'copied' : 'copyText').tr(),
        icon: _copied
            ? CupertinoIcons.checkmark_alt
            : CupertinoIcons.doc_on_doc,
        onPressed: () async {
          await Clipboard.setData(
            ClipboardData(text: '${run.title}\n\n${run.summary}'.trim()),
          );
          if (mounted) setState(() => _copied = true);
        },
      ),
    ]),
    if (run.suggestions.isNotEmpty) ...[
      const SizedBox(height: AppSpacing.lg),
      CountedHeading(
        title: 'assistantSuggestions'.tr(),
        count: run.suggestions.length,
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'assistantSuggestionsInfo'.tr(),
        style: AppText.bodySecondary(context),
      ),
      const SizedBox(height: AppSpacing.md),
      for (final suggestion in run.suggestions)
        SuggestionCard(
          key: ValueKey('suggestion-${suggestion.id}'),
          run: run,
          suggestion: suggestion,
        ),
    ],
    const SizedBox(height: AppSpacing.lg),
    Text('assistantMayErr'.tr(), style: AppText.caption(context)),
  ];
}
