import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/services/agent_service.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_alert.dart';
import '../../models/agent_run.dart';
import '../../providers/agent_provider.dart';
import 'assistant_run_screen.dart';
import 'assistant_screen.dart';

String agentRunKindLabel(AgentRunKind kind) => switch (kind) {
  AgentRunKind.brief => 'morningBrief',
  AgentRunKind.project => 'projectStatusSummary',
  AgentRunKind.ask => 'assistantQuestion',
}.tr();

/// What went wrong, and what the user can do about it.
String agentErrorText(String? code, String agentName) => switch (code) {
  'missing' => 'assistantErrorMissing',
  'signedOut' => 'assistantErrorSignedOut',
  'limit' => 'assistantErrorLimit',
  'timedOut' => 'assistantErrorTimedOut',
  'busy' => 'assistantErrorBusy',
  'tooLarge' => 'assistantErrorTooLarge',
  'unknownAgent' => 'assistantErrorNoAgent',
  'projectMissing' => 'assistantErrorProject',
  'offline' => 'assistantErrorOffline',
  _ => 'assistantErrorFailed',
}.tr(namedArgs: {'agent': agentName});

/// Starts a run and opens its page. Returns whether it started. Until the
/// assistant is set up, it opens the page that explains how.
Future<bool> startAssistantRun(
  BuildContext context,
  AgentRunKind kind, {
  String? agent,
  List<String> projectIds = const [],
  String question = '',
  bool replace = false,
}) async {
  final provider = context.read<AgentProvider>();
  final navigator = Navigator.of(context);
  if (!provider.isReady) {
    navigator.push(
      NoAnimationPageRoute(builder: (_) => const AssistantScreen()),
    );
    return false;
  }
  String error;
  try {
    final id = await provider.start(
      kind,
      agent: agent,
      projectIds: projectIds,
      question: question,
    );
    final route = NoAnimationPageRoute<void>(
      builder: (_) => AssistantRunScreen(id: id),
    );
    if (navigator.mounted) {
      replace ? navigator.pushReplacement(route) : navigator.push(route);
    }
    return true;
  } on HelperOffline {
    error = 'offline';
  } on HelperRefused catch (refused) {
    error = refused.code;
  }
  if (context.mounted) {
    await showAssistantMessage(
      context,
      agentErrorText(
        error,
        provider.agentName(agent ?? provider.defaultAgent ?? ''),
      ),
    );
  }
  return false;
}

Future<void> showAssistantMessage(BuildContext context, String text) =>
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialog) => AppAlert(
        content: Text(text),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialog),
            child: Text('ok'.tr()),
          ),
        ],
      ),
    );

/// Asks before [action] is done, which deletes something unless
/// [destructive] is false.
Future<bool> confirmAssistantAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = true,
}) async =>
    await showCupertinoDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialog) => AppAlert(
        title: Text(title),
        content: Text(message),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: destructive,
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
