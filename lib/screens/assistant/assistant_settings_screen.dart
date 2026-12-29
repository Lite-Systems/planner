import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/services/agent_service.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_pickers.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_ui.dart';
import '../../providers/agent_provider.dart';
import '../more/more_page.dart';
import 'assistant_actions.dart';

String _state(HelperAgent agent) => !agent.installed
    ? 'agentMissing'.tr()
    : agent.signedIn == false
    ? 'agentSignedOut'.tr()
    : !agent.restricted
    ? 'agentUnrestricted'.tr()
    : 'agentReady'.tr();

/// Chooses the agent that answers unless another one is asked for.
Future<void> pickDefaultAgent(BuildContext context) async {
  final provider = context.read<AgentProvider>();
  final picked = await showAppPicker<HelperAgent>(
    context: context,
    title: 'assistantAgent'.tr(),
    options: [
      for (final agent in provider.agents)
        if (agent.installed) agent,
    ],
    current: provider.agentById(provider.defaultAgent ?? ''),
    label: (agent) => agent.usable && agent.restricted
        ? agent.name
        : '${agent.name} (${_state(agent)})',
  );
  if (picked is HelperAgent) await provider.setDefaultAgent(picked.id);
}

class AssistantSettingsScreen extends StatelessWidget {
  const AssistantSettingsScreen({super.key});

  Future<void> _turn(BuildContext context, bool on) async {
    final provider = context.read<AgentProvider>();
    final sure = await confirmAssistantAction(
      context,
      title: on ? 'assistantTurnOn'.tr() : 'assistantTurnOff'.tr(),
      message: on
          ? '${'assistantSent'.tr()}\n\n${'assistantNeverSent'.tr()}'
          : 'assistantTurnOffInfo'.tr(),
      action: on ? 'assistantTurnOn'.tr() : 'assistantTurnOff'.tr(),
      destructive: !on,
    );
    if (sure) await provider.setEnabled(on);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final supported = provider.link != AgentLink.unsupported;
    return MorePage(
      title: 'assistant'.tr(),
      children: [
        if (!supported)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            child: Text(
              'assistantMacOnlyInfo'.tr(),
              style: AppText.body(context),
            ),
          )
        else
          AppListSection(
            children: [
              AppSwitchRow(
                title: 'assistant'.tr(),
                subtitle: switch (provider.link) {
                  AgentLink.offline => 'assistantHelperOff',
                  AgentLink.unpaired => 'assistantPair',
                  AgentLink.ready => 'assistantConnected',
                  AgentLink.connecting => 'assistantConnecting',
                  _ => 'assistantIsOff',
                }.tr(),
                switchKey: const ValueKey('assistant-switch'),
                value: provider.isEnabled,
                onChanged: (on) => _turn(context, on),
              ),
            ],
          ),
        if (provider.mustClear)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            child: Text(
              'assistantMustClear'.tr(),
              style: AppText.bodySecondary(context),
            ),
          ),
        if (provider.isReady)
          AppListSection(
            title: 'assistantAgents'.tr(),
            children: [
              for (final agent in provider.agents)
                AppOptionRow(
                  key: ValueKey('agent-${agent.id}'),
                  title: agent.name,
                  subtitle: [
                    _state(agent),
                    if (provider.modelFor(agent.id).isNotEmpty)
                      provider.modelFor(agent.id),
                  ].join('\n'),
                  value: agent.id == provider.defaultAgent
                      ? 'assistantDefaultAgent'.tr()
                      : null,
                  onTap: agent.installed
                      ? () => showAppSheet<void>(
                          context,
                          _AgentSheet(agent: agent),
                        )
                      : null,
                ),
              AppOptionRow(
                title: 'GitHub',
                subtitle: switch (provider.github) {
                  true => 'agentReady',
                  false => 'githubSignedOut',
                  null => 'githubMissing',
                }.tr(),
              ),
            ],
          ),
        if (supported && provider.isEnabled)
          AppListSection(
            title: 'assistantNotifications'.tr(),
            children: [
              AppSwitchRow(
                title: 'assistantNotify'.tr(),
                subtitle: 'assistantNotifyInfo'.tr(),
                switchKey: const ValueKey('assistant-notify'),
                value: provider.notifies,
                onChanged: provider.setNotifies,
              ),
              if (provider.notifies)
                for (final (notice, label) in const [
                  (AgentNotice.brief, 'assistantNotifyBriefs'),
                  (AgentNotice.project, 'assistantNotifyProjects'),
                  (AgentNotice.ask, 'assistantNotifyQuestions'),
                  (AgentNotice.failed, 'assistantNotifyFailed'),
                ])
                  AppSwitchRow(
                    title: label.tr(),
                    switchKey: ValueKey('assistant-notify-${notice.name}'),
                    value: provider.notifiesAbout(notice),
                    onChanged: (on) => provider.setNotifiesAbout(notice, on),
                  ),
            ],
          ),
        if (provider.isReady || provider.runs.isNotEmpty)
          AppListSection(
            children: [
              if (provider.isReady)
                _DangerRow(
                  name: 'disconnect',
                  label: 'assistantDisconnect',
                  message: 'assistantDisconnectInfo',
                  onConfirmed: provider.disconnect,
                ),
              if (provider.runs.isNotEmpty)
                _DangerRow(
                  name: 'delete-results',
                  label: 'assistantDeleteAll',
                  message: 'assistantDeleteAllInfo',
                  onConfirmed: provider.deleteAllRuns,
                ),
            ],
          ),
        for (final (title, text) in const [
          ('assistantSentTitle', 'assistantSent'),
          ('assistantNeverSentTitle', 'assistantNeverSent'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(title: title.tr()),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  text.tr(),
                  style: AppText.bodySecondary(context).copyWith(height: 1.45),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// An action that asks before it removes something.
class _DangerRow extends StatelessWidget {
  const _DangerRow({
    required this.name,
    required this.label,
    required this.message,
    required this.onConfirmed,
  });

  final String name;
  final String label;
  final String message;
  final Future<void> Function() onConfirmed;

  @override
  Widget build(BuildContext context) => AppOptionRow(
    key: ValueKey('assistant-$name'),
    title: label.tr(),
    danger: true,
    onTap: () async {
      final sure = await confirmAssistantAction(
        context,
        title: label.tr(),
        message: message.tr(),
        action: label.tr(),
      );
      if (sure) await onConfirmed();
    },
  );
}

/// Makes an agent the default and names the model it should use.
class _AgentSheet extends StatefulWidget {
  const _AgentSheet({required this.agent});

  final HelperAgent agent;

  @override
  State<_AgentSheet> createState() => _AgentSheetState();
}

class _AgentSheetState extends State<_AgentSheet> {
  static final _allowed = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9._:/#@=,\[\]-]{0,99}$',
  );

  late final _model = TextEditingController(
    text: context.read<AgentProvider>().modelFor(widget.agent.id),
  );
  bool _wrong = false;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _save({bool makeDefault = false}) async {
    final model = _model.text.trim();
    if (model.isNotEmpty && !_allowed.hasMatch(model)) {
      setState(() => _wrong = true);
      return;
    }
    final provider = context.read<AgentProvider>();
    Navigator.of(context).pop();
    await provider.setModel(widget.agent.id, model);
    if (makeDefault) await provider.setDefaultAgent(widget.agent.id);
  }

  @override
  Widget build(BuildContext context) {
    final isDefault =
        context.read<AgentProvider>().defaultAgent == widget.agent.id;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.agent.name, style: AppText.heading(context)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.agent.signedIn == false
                ? agentErrorText('signedOut', widget.agent.name)
                : widget.agent.restricted
                ? 'agentRestrictedInfo'.tr()
                : 'agentUnrestrictedInfo'.tr(),
            style: AppText.bodySecondary(context),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppField(
            label: 'agentModel'.tr(),
            hint: 'agentModelHint'.tr(),
            error: _wrong ? 'agentModelWrong'.tr() : null,
            child: AppTextField(
              key: const ValueKey('agent-model'),
              controller: _model,
              error: _wrong,
              placeholder: 'agentModelDefault'.tr(),
            ),
          ),
          if (!isDefault)
            Center(
              child: AppTextButton(
                key: const ValueKey('agent-make-default'),
                label: 'agentMakeDefault'.tr(),
                onPressed: () => _save(makeDefault: true),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            key: const ValueKey('agent-save'),
            label: 'save'.tr(),
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
