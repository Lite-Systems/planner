import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/services/agent_service.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_pickers.dart';
import '../../core/widgets/app_sheet.dart';
import '../../providers/agent_provider.dart';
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
        : '${agent.name} · ${_state(agent)}',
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
    );
    if (sure) await provider.setEnabled(on);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgentProvider>();
    final supported = provider.link != AgentLink.unsupported;
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(middle: Text('assistant'.tr())),
      child: SafeArea(
        child: AppLayout.constrain(
          ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (!supported)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Text(
                    'assistantMacOnlyInfo'.tr(),
                    style: AppText.note(context),
                  ),
                )
              else
                AppListSection(
                  children: [
                    CupertinoListTile(
                      title: Text('assistant'.tr()),
                      subtitle: Text(
                        switch (provider.link) {
                          AgentLink.offline => 'assistantHelperOff',
                          AgentLink.unpaired => 'assistantPair',
                          AgentLink.ready => 'assistantConnected',
                          AgentLink.connecting => 'assistantConnecting',
                          _ => 'assistantIsOff',
                        }.tr(),
                      ),
                      trailing: CupertinoSwitch(
                        key: const ValueKey('assistant-switch'),
                        value: provider.isEnabled,
                        onChanged: (on) => _turn(context, on),
                      ),
                    ),
                  ],
                ),
              if (provider.mustClear)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Text(
                    'assistantMustClear'.tr(),
                    style: AppText.bodySecondary(context),
                  ),
                ),
              if (provider.isReady) ...[
                const SizedBox(height: AppSpacing.lg),
                AppListSection(
                  header: Text(
                    'assistantAgents'.tr(),
                    style: AppText.sectionTitle(context),
                  ),
                  children: [
                    for (final agent in provider.agents)
                      CupertinoListTile(
                        key: ValueKey('agent-${agent.id}'),
                        title: Text(agent.name),
                        subtitle: Text(
                          [
                            _state(agent),
                            if (provider.modelFor(agent.id).isNotEmpty)
                              provider.modelFor(agent.id),
                          ].join(' · '),
                        ),
                        onTap: agent.installed
                            ? () => showAppSheet<void>(
                                context,
                                _AgentSheet(agent: agent),
                              )
                            : null,
                        additionalInfo: agent.id == provider.defaultAgent
                            ? Text('assistantDefaultAgent'.tr())
                            : null,
                        trailing: agent.installed
                            ? const CupertinoListTileChevron()
                            : null,
                      ),
                    CupertinoListTile(
                      title: const Text('GitHub'),
                      subtitle: Text(
                        switch (provider.github) {
                          true => 'agentReady',
                          false => 'githubSignedOut',
                          null => 'githubMissing',
                        }.tr(),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppListSection(
                children: [
                  if (provider.isReady)
                    _DangerTile(
                      name: 'disconnect',
                      label: 'assistantDisconnect',
                      message: 'assistantDisconnectInfo',
                      onConfirmed: provider.disconnect,
                    ),
                  _DangerTile(
                    name: 'delete-results',
                    label: 'assistantDeleteAll',
                    message: 'assistantDeleteAllInfo',
                    onConfirmed: provider.runs.isEmpty
                        ? null
                        : provider.deleteAllRuns,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  '${'assistantSent'.tr()}\n\n${'assistantNeverSent'.tr()}',
                  style: AppText.bodySecondary(context).copyWith(height: 1.45),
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

class _DangerTile extends StatelessWidget {
  const _DangerTile({
    required this.name,
    required this.label,
    required this.message,
    required this.onConfirmed,
  });

  final String name;
  final String label;
  final String message;
  final Future<void> Function()? onConfirmed;

  @override
  Widget build(BuildContext context) => CupertinoListTile(
    key: ValueKey('assistant-$name'),
    title: Text(
      label.tr(),
      style: onConfirmed == null
          ? AppText.bodySecondary(context).copyWith(fontSize: 15)
          : AppText.body(context).copyWith(
              color: CupertinoColors.destructiveRed.resolveFrom(context),
            ),
    ),
    onTap: onConfirmed == null
        ? null
        : () async {
            final sure = await confirmAssistantAction(
              context,
              title: label.tr(),
              message: message.tr(),
              action: label.tr(),
            );
            if (sure) await onConfirmed!();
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
            CupertinoButton.filled(
              key: const ValueKey('agent-make-default'),
              onPressed: () => _save(makeDefault: true),
              child: Text('agentMakeDefault'.tr()),
            ),
          CupertinoButton(
            key: const ValueKey('agent-save'),
            onPressed: _save,
            child: Text('save'.tr()),
          ),
        ],
      ),
    );
  }
}
