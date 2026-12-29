import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/agent_service.dart';
import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_pickers.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/agent_run.dart';
import '../../models/project.dart';
import '../../providers/agent_provider.dart';
import '../../providers/project_provider.dart';
import '../more/more_page.dart';
import 'assistant_actions.dart';
import 'assistant_schedules_screen.dart';
import 'assistant_settings_screen.dart';
import 'widgets/assistant_result.dart';

/// Ask an AI agent about the planner, and read what it answered before.
class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final runs = [...provider.active.reversed, ...provider.runs];
    return MorePage(
      title: 'assistant'.tr(),
      showsAmounts: true,
      actions: [
        if (provider.link != AgentLink.unsupported)
          CupertinoButton(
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
              color: AppColors.primaryText(context),
              semanticLabel: 'settings'.tr(),
            ),
          ),
      ],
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
          const SizedBox(height: AppSpacing.xxxl),
          CountedHeading(title: 'assistantResults'.tr(), count: runs.length),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            decoration: AppCard.container(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, run) in runs.indexed) ...[
                  if (index > 0) const AppDivider(),
                  AgentRunTile(
                    key: ValueKey('run-${run.id}'),
                    run: run,
                    preview: true,
                  ),
                ],
              ],
            ),
          ),
        ] else if (provider.isReady)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxl),
            child: Text(
              'assistantNoResults'.tr(),
              style: AppText.bodySecondary(context),
            ),
          ),
      ],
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
        Row(
          spacing: AppSpacing.md,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.selected(context),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                CupertinoIcons.sparkles,
                size: 17,
                color: AppColors.primaryText(context),
              ),
            ),
            Expanded(child: Text(title, style: AppText.heading(context))),
          ],
        ),
        if (text != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(text!, style: AppText.body(context).copyWith(height: 1.45)),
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
        (CupertinoIcons.paperplane, 'assistantSentTitle', 'assistantSent'),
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
              AppRowIcon(icon),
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
      AppButton(
        key: const ValueKey('assistant-turn-on'),
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await context.read<AgentProvider>().setEnabled(true);
                if (mounted) setState(() => _busy = false);
              },
        label: 'assistantTurnOn'.tr(),
      ),
    ],
  );
}

const _installCommand = './tool/install_agent_helper.sh';

class _Install extends StatefulWidget {
  const _Install();

  @override
  State<_Install> createState() => _InstallState();
}

class _InstallState extends State<_Install> {
  bool _busy = false;
  bool _copied = false;
  bool _started = false;
  TerminalError? _error;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _started = false;
      _error = null;
    });
    final error = await context.read<AgentProvider>().runInTerminal();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _started = error == null;
      _error = error;
    });
  }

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
            _installCommand,
            style: AppText.note(context).copyWith(fontFamily: 'Menlo'),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      if (_started || _error != null) ...[
        _TerminalNote(error: _error, started: 'assistantInstalling'),
        const SizedBox(height: AppSpacing.md),
      ],
      Wrap(
        spacing: AppSpacing.xl,
        runSpacing: AppSpacing.sm,
        children: [
          AppButton(
            key: const ValueKey('assistant-run-terminal'),
            label: 'assistantRunInTerminal'.tr(),
            onPressed: _busy ? null : _run,
          ),
          AppTextButton(
            key: const ValueKey('assistant-check'),
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    await context.read<AgentProvider>().refresh();
                    if (mounted) setState(() => _busy = false);
                  },
            label: 'assistantCheckAgain'.tr(),
          ),
          AppTextButton(
            label: (_copied ? 'copied' : 'copyCommand').tr(),
            onPressed: () async {
              await Clipboard.setData(
                const ClipboardData(text: _installCommand),
              );
              if (mounted) setState(() => _copied = true);
            },
          ),
        ],
      ),
    ],
  );
}

/// Says that Terminal took over, or why it did not.
class _TerminalNote extends StatelessWidget {
  const _TerminalNote({
    required this.error,
    required this.started,
    this.command = _installCommand,
  });

  final TerminalError? error;

  /// The text for when it did.
  final String started;

  /// What to run by hand when it did not.
  final String command;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      switch (error) {
        null => started,
        TerminalError.denied => 'assistantTerminalDenied',
        TerminalError.failed => 'assistantTerminalFailed',
      }.tr(namedArgs: {'command': command}),
      style: AppText.body(context).copyWith(
        height: 1.45,
        color: error == null ? null : AppColors.danger(context),
      ),
    ),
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
  bool _asked = false;
  TerminalError? _terminalError;

  Future<void> _newCode() async {
    setState(() {
      _busy = true;
      _asked = false;
      _terminalError = null;
    });
    final error = await context.read<AgentProvider>().runInTerminal(pair: true);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _asked = error == null;
      _terminalError = error;
    });
  }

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
      if (_asked || _terminalError != null) ...[
        _TerminalNote(
          error: _terminalError,
          started: 'assistantCodeShown',
          command: '$_installCommand --pair',
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      Wrap(
        spacing: AppSpacing.xl,
        runSpacing: AppSpacing.sm,
        children: [
          AppButton(
            key: const ValueKey('assistant-connect'),
            onPressed: _busy ? null : _connect,
            label: 'assistantConnect'.tr(),
          ),
          AppTextButton(
            key: const ValueKey('assistant-new-code'),
            onPressed: _busy ? null : _newCode,
            label: 'assistantNewCode'.tr(),
          ),
        ],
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
    final actions = [
      (
        'brief',
        CupertinoIcons.sun_max,
        'assistantBriefNow',
        _busy ? null : () => _start(AgentRunKind.brief),
      ),
      (
        'project',
        CupertinoIcons.briefcase,
        'projectStatusSummary',
        _busy ? null : _pickProject,
      ),
      (
        'schedules',
        CupertinoIcons.clock,
        'assistantSchedules',
        () => Navigator.of(context).push(
          NoAnimationPageRoute(
            builder: (_) => const AssistantSchedulesScreen(),
          ),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: AppCard.container(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              AppTextField(
                key: const ValueKey('assistant-question'),
                controller: _question,
                maxLines: 3,
                fill: AppColors.backgroundColor(context),
                placeholder: 'assistantAskHint'.tr(),
                semanticLabel: 'assistantQuestion'.tr(),
              ),
              Row(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: CupertinoButton(
                        key: const ValueKey('assistant-agent'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        color: AppColors.backgroundColor(context),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        minimumSize: const Size(44, 44),
                        onPressed: () => pickDefaultAgent(context),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Icon(
                              CupertinoIcons.sparkles,
                              size: 15,
                              color: AppColors.primaryText(context),
                            ),
                            Flexible(
                              child: Text(
                                provider.agentName(agent),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body(context).copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Icon(
                              CupertinoIcons.chevron_down,
                              size: 13,
                              color: AppColors.secondaryLabel(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AppButton(
                    key: const ValueKey('assistant-ask'),
                    icon: CupertinoIcons.arrow_up,
                    onPressed: _busy
                        ? null
                        : () {
                            final question = _question.text.trim();
                            if (question.isEmpty) return;
                            _start(AgentRunKind.ask, question: question);
                          },
                    label: 'assistantAsk'.tr(),
                  ),
                ],
              ),
              if (known?.signedIn == false)
                Text(
                  agentErrorText('signedOut', provider.agentName(agent)),
                  style: AppText.bodySecondary(context),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final tiles = [
              for (final (name, icon, label, onTap) in actions)
                _ActionTile(
                  key: ValueKey('assistant-$name'),
                  icon: icon,
                  label: label.tr(),
                  onTap: onTap,
                ),
            ];
            final roomy =
                constraints.maxWidth >=
                MediaQuery.textScalerOf(context).scale(420);
            if (!roomy) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: tiles,
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [for (final tile in tiles) Expanded(child: tile)],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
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
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Container(
      width: double.infinity,
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppCard.container(context, radius: AppRadius.lg),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.selected(context),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: 16, color: AppColors.primaryText(context)),
          ),
          Expanded(
            child: Text(
              label,
              style: AppText.body(
                context,
              ).copyWith(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}
