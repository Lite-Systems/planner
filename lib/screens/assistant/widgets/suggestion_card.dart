import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../models/agent_run.dart';
import '../../../providers/agent_provider.dart';
import '../../../providers/project_provider.dart';
import '../../projects/screens/add_task_screen.dart';
import '../assistant_actions.dart';

/// A proposed task or note. Nothing is saved until the user adds it.
class SuggestionCard extends StatefulWidget {
  const SuggestionCard({
    super.key,
    required this.run,
    required this.suggestion,
  });

  final AgentRun run;
  final AgentSuggestion suggestion;

  @override
  State<SuggestionCard> createState() => _SuggestionCardState();
}

class _SuggestionCardState extends State<SuggestionCard> {
  static const _undoTime = Duration(seconds: 6);

  Timer? _undo;
  bool _busy = false;

  AgentSuggestion get _suggestion => widget.suggestion;

  @override
  void dispose() {
    _undo?.cancel();
    super.dispose();
  }

  Future<void> _do(Future<void> Function(AgentProvider provider) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(context.read<AgentProvider>());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _offerUndo() {
    _undo?.cancel();
    setState(() {
      _undo = Timer(_undoTime, () => setState(() => _undo = null));
    });
  }

  Future<void> _add() => _do((provider) async {
    final added = await provider.addSuggestion(widget.run, _suggestion);
    if (!mounted) return;
    if (added) {
      _offerUndo();
    } else {
      await showAssistantMessage(context, 'saveFailed'.tr());
    }
  });

  Future<void> _edit() => _do((provider) async {
    await Navigator.of(context).push(
      NoAnimationPageRoute<void>(
        builder: (_) => AddTaskScreen(
          projectId: _suggestion.projectId!,
          draft: provider.draftOf(_suggestion),
        ),
      ),
    );
    await provider.noteEdited(widget.run, _suggestion);
  });

  Future<void> _dismiss() => _do((provider) async {
    await provider.markSuggestion(
      widget.run.id,
      _suggestion.id,
      SuggestionState.dismissed,
    );
    if (mounted) _offerUndo();
  });

  Future<void> _takeBack() => _do((provider) async {
    _undo?.cancel();
    _undo = null;
    await provider.undoSuggestion(widget.run, _suggestion);
  });

  @override
  Widget build(BuildContext context) {
    final project = context.select<ProjectProvider, String?>(
      (p) => p.projects
          .where((project) => project.id == _suggestion.projectId)
          .firstOrNull
          ?.name,
    );
    final open = _suggestion.state == SuggestionState.open;
    final missing = _suggestion.isTask && project == null;
    final where = [
      if (!_suggestion.isTask)
        'stickyNote'.tr()
      else
        project ?? 'assistantErrorProject'.tr(),
      if (_suggestion.isTask && _suggestion.dueDate != null)
        DateFormat.MMMEd(
          context.locale.toString(),
        ).format(_suggestion.dueDate!),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      decoration: AppCard.container(context, radius: AppRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_suggestion.name, style: AppText.cardTitle(context)),
          const SizedBox(height: AppSpacing.xs),
          Text(where, style: AppText.caption(context)),
          if (_suggestion.details.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_suggestion.details, style: AppText.bodySecondary(context)),
          ],
          const SizedBox(height: AppSpacing.xs),
          if (open)
            Wrap(
              spacing: AppSpacing.lg,
              children: [
                if (!missing) _button('add', 'add', _add, strong: true),
                if (!missing && _suggestion.isTask)
                  _button('edit', 'edit', _edit),
                _button('dismiss', 'assistantDismiss', _dismiss),
              ],
            )
          else
            Wrap(
              spacing: AppSpacing.lg,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  (_suggestion.state == SuggestionState.added
                          ? 'assistantAdded'
                          : 'assistantDismissed')
                      .tr(),
                  style: AppText.body(
                    context,
                  ).copyWith(color: AppColors.secondaryLabel(context)),
                ),
                if (_undo != null)
                  _button('undo', 'undo', _takeBack)
                else
                  const SizedBox(height: 44),
              ],
            ),
        ],
      ),
    );
  }

  Widget _button(
    String name,
    String label,
    VoidCallback onPressed, {
    bool strong = false,
  }) => CupertinoButton(
    key: ValueKey('suggestion-$name-${_suggestion.id}'),
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    alignment: AlignmentDirectional.centerStart,
    onPressed: _busy ? null : onPressed,
    child: Text(
      label.tr(),
      style: AppText.body(context).copyWith(
        color: strong
            ? AppColors.primaryText(context)
            : AppColors.secondaryLabel(context),
        fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
  );
}
