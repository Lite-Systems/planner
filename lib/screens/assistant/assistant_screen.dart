import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_pickers.dart';
import '../../models/agent_run.dart';
import '../../models/project.dart';
import '../../providers/agent_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import 'assistant_actions.dart';
import 'assistant_run_screen.dart';
import 'assistant_schedules_screen.dart';
import 'assistant_settings_screen.dart';

/// Ask an AI agent about the planner, and read what it answered before.
class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final runs = [...provider.active.reversed, ...provider.runs];
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('assistant'.tr()),
        trailing: provider.link == AgentLink.unsupported
            ? null
            : CupertinoButton(
                key: const ValueKey('assistant-settings'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: () => Navigator.of(context).push(
                  NoAnimationPageRoute(
                    builder: (_) => const AssistantSettingsScreen(),
                  ),
                ),
                child: Icon(
                  CupertinoIcons.gear,
                  size: 22,
                  semanticLabel: 'settings'.tr(),
                ),
              ),
      ),
      child: SafeArea(
        child: AppLayout.constrain(
          ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              switch (provider.link) {
                AgentLink.unsupported => _Panel(
                  title: 'assistantMacOnly'.tr(),
                  text: 'assistantMacOnlyInfo'.tr(),
                ),
                AgentLink.off => const _Intro(),
                AgentLink.connecting => const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxxl),
                  child: CupertinoActivityIndicator(),
                ),
                AgentLink.offline => const _Install(),
                AgentLink.unpaired => const _Pair(),
                AgentLink.ready => const _Composer(),
              },
              if (runs.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxl),
                Text(
                  'assistantResults'.tr(),
                  style: AppText.sectionTitle(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final run in runs)
                  _RunRow(key: ValueKey('run-${run.id}'), run: run),
              ] else if (provider.isReady)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxl),
                  child: Text(
                    'assistantNoResults'.tr(),
                    style: AppText.bodySecondary(context),
                  ),
                ),
            ],
          ),
          maxWidth: 760,
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, this.text, this.children = const []});

  final String title;
  final String? text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.xl),
    decoration: AppCard.container(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.heading(context)),
        if (text != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(text!, style: AppText.note(context)),
        ],
        ...children,
      ],
    ),
  );
}

/// What the assistant is and what it sends, before it is turned on.
class _Intro extends StatefulWidget {
  const _Intro();

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => _Panel(
    title: 'assistantIntroTitle'.tr(),
    text: 'assistantIntro'.tr(),
    children: [
      const SizedBox(height: AppSpacing.lg),
      for (final (icon, title, text) in [
        (CupertinoIcons.arrow_up_circle, 'assistantSentTitle', 'assistantSent'),
        (CupertinoIcons.lock, 'assistantNeverSentTitle', 'assistantNeverSent'),
        (
          CupertinoIcons.hand_raised,
          'assistantControlTitle',
          'assistantControl',
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 22, color: AppColors.secondaryLabel(context)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.tr(), style: AppText.cardTitle(context)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(text.tr(), style: AppText.bodySecondary(context)),
                  ],
                ),
              ),
            ],
          ),
        ),
      CupertinoButton.filled(
        key: const ValueKey('assistant-turn-on'),
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await context.read<AgentProvider>().setEnabled(true);
                if (mounted) setState(() => _busy = false);
              },
        child: Text('assistantTurnOn'.tr()),
      ),
    ],
  );
}

class _Install extends StatefulWidget {
  const _Install();

  @override
  State<_Install> createState() => _InstallState();
}

class _InstallState extends State<_Install> {
  static const _command = './tool/install_agent_helper.sh';
  bool _busy = false;
  bool _copied = false;

  @override
  Widget build(BuildContext context) => _Panel(
    title: 'assistantHelperOff'.tr(),
    text: 'assistantHelperOffInfo'.tr(),
    children: [
      const SizedBox(height: AppSpacing.md),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            _command,
            style: AppText.note(context).copyWith(fontFamily: 'Menlo'),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: [
          CupertinoButton.filled(
            key: const ValueKey('assistant-check'),
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    await context.read<AgentProvider>().refresh();
                    if (mounted) setState(() => _busy = false);
                  },
            child: Text('assistantCheckAgain'.tr()),
          ),
          CupertinoButton(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: _command));
              if (mounted) setState(() => _copied = true);
            },
            child: Text((_copied ? 'copied' : 'copyCommand').tr()),
          ),
        ],
      ),
    ],
  );
}

class _Pair extends StatefulWidget {
  const _Pair();

  @override
  State<_Pair> createState() => _PairState();
}

class _PairState extends State<_Pair> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_busy || _code.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<AgentProvider>().pair(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = switch (error) {
        null => null,
        'wrongCode' => 'assistantCodeWrong'.tr(),
        'codeExpired' || 'noCode' => 'assistantCodeExpired'.tr(),
        'offline' => 'assistantErrorOffline'.tr(),
        _ => 'saveFailed'.tr(),
      };
    });
  }

  @override
  Widget build(BuildContext context) => _Panel(
    title: 'assistantPair'.tr(),
    text: 'assistantPairInfo'.tr(),
    children: [
      const SizedBox(height: AppSpacing.lg),
      AppField(
        label: 'assistantCode'.tr(),
        error: _error,
        child: AppTextField(
          key: const ValueKey('assistant-code'),
          controller: _code,
          keyboardType: TextInputType.number,
          error: _error != null,
        ),
      ),
      CupertinoButton.filled(
        key: const ValueKey('assistant-connect'),
        onPressed: _busy ? null : _connect,
        child: Text('assistantConnect'.tr()),
      ),
    ],
  );
}

class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _question = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _start(
    AgentRunKind kind, {
    List<String> projectIds = const [],
    String question = '',
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final started = await startAssistantRun(
      context,
      kind,
      projectIds: projectIds,
      question: question,
    );
    if (!mounted) return;
    if (started && kind == AgentRunKind.ask) _question.clear();
    setState(() => _busy = false);
  }

  Future<void> _pickProject() async {
    final projects = [
      for (final project in context.read<ProjectProvider>().projects)
        if (project.status != 'archived') project,
    ];
    if (projects.isEmpty) {
      return showAssistantMessage(context, 'noProjectsYet'.tr());
    }
    final picked = await showAppPicker<Project>(
      context: context,
      title: 'projectStatusSummary'.tr(),
      options: projects,
      current: null,
      label: (project) => project.name,
    );
    if (picked is Project) {
      await _start(AgentRunKind.project, projectIds: [picked.id]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final agent = provider.defaultAgent;
    if (agent == null) {
      return _Panel(
        title: 'assistantNoAgent'.tr(),
        text: 'assistantNoAgentInfo'.tr(),
      );
    }
    final known = provider.agentById(agent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: const ValueKey('assistant-question'),
          controller: _question,
          maxLines: 3,
          placeholder: 'assistantAskHint'.tr(),
          semanticLabel: 'assistantQuestion'.tr(),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CupertinoButton(
                  key: const ValueKey('assistant-agent'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => pickDefaultAgent(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          provider.agentName(agent),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(context),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(
                        CupertinoIcons.chevron_down,
                        size: 14,
                        color: AppColors.secondaryLabel(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            CupertinoButton.filled(
              key: const ValueKey('assistant-ask'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxl,
                vertical: AppSpacing.md,
              ),
              onPressed: _busy
                  ? null
                  : () {
                      final question = _question.text.trim();
                      if (question.isEmpty) return;
                      _start(AgentRunKind.ask, question: question);
                    },
              child: Text('assistantAsk'.tr()),
            ),
          ],
        ),
        if (known?.signedIn == false)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              agentErrorText('signedOut', provider.agentName(agent)),
              style: AppText.bodySecondary(context),
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          decoration: AppCard.container(context),
          child: Column(
            children: [
              _ActionRow(
                key: const ValueKey('assistant-brief'),
                icon: CupertinoIcons.sun_max,
                label: 'assistantBriefNow'.tr(),
                onTap: _busy ? null : () => _start(AgentRunKind.brief),
              ),
              _ActionRow(
                key: const ValueKey('assistant-project'),
                icon: CupertinoIcons.briefcase,
                label: 'projectStatusSummary'.tr(),
                onTap: _busy ? null : _pickProject,
              ),
              _ActionRow(
                key: const ValueKey('assistant-schedules'),
                icon: CupertinoIcons.clock,
                label: 'assistantSchedules'.tr(),
                onTap: () => Navigator.of(context).push(
                  NoAnimationPageRoute(
                    builder: (_) => const AssistantSchedulesScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    minimumSize: const Size(44, 48),
    onPressed: onTap,
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.secondaryLabel(context)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(label, style: AppText.body(context))),
        const CupertinoListTileChevron(),
      ],
    ),
  );
}

class _RunRow extends StatelessWidget {
  const _RunRow({super.key, required this.run});

  final AgentRun run;

  @override
  Widget build(BuildContext context) {
    // A title may name an amount.
    final hidden = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final provider = context.read<AgentProvider>();
    final title = run.kind == AgentRunKind.ask && !hidden
        ? run.question
        : run.title.isEmpty || hidden
        ? agentRunKindLabel(run.kind)
        : run.title;
    final open = run.suggestions
        .where((s) => s.state == SuggestionState.open)
        .length;
    final details = [
      if (!run.isFinished)
        (run.status == 'waiting' ? 'assistantWaiting' : 'assistantWorking').tr(
          namedArgs: {'agent': provider.agentName(run.agent)},
        )
      else ...[
        agentRunTime(context, run),
        if (run.failed)
          'assistantFailed'.tr()
        else if (open > 0)
          'assistantOpenSuggestions'.tr(namedArgs: {'count': '$open'}),
      ],
    ].join(' · ');
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      minimumSize: const Size(44, 48),
      onPressed: () => Navigator.of(context).push(
        NoAnimationPageRoute(builder: (_) => AssistantRunScreen(id: run.id)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(context),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(details, style: AppText.caption(context)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          if (run.isFinished)
            const CupertinoListTileChevron()
          else
            const CupertinoActivityIndicator(radius: 8),
        ],
      ),
    );
  }
}
