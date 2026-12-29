import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/form_route.dart';
import '../../../core/widgets/app_ui.dart';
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
    await openForm<void>(
      context,
      AddTaskScreen(
        projectId: _suggestion.projectId!,
        draft: provider.draftOf(_suggestion),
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
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: AppCard.container(context, radius: AppRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  _suggestion.isTask
                      ? CupertinoIcons.checkmark_square
                      : CupertinoIcons.doc_text,
                  size: 16,
                  color: AppColors.primaryText(context),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(_suggestion.name, style: AppText.cardTitle(context)),
                    Wrap(
                      spacing: AppSpacing.md,
                      children: [
                        for (final text in where)
                          Text(text, style: AppText.bodySecondary(context)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_suggestion.details.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_suggestion.details, style: AppText.body(context)),
          ],
          const SizedBox(height: AppSpacing.md),
          if (open)
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!missing)
                  AppButton(
                    key: ValueKey('suggestion-add-${_suggestion.id}'),
                    label: 'add'.tr(),
                    icon: CupertinoIcons.add,
                    compact: true,
                    onPressed: _busy ? null : _add,
                  ),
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

  Widget _button(String name, String label, VoidCallback onPressed) =>
      AppTextButton(
        key: ValueKey('suggestion-$name-${_suggestion.id}'),
        label: label.tr(),
        alignment: AlignmentDirectional.centerStart,
        color: AppColors.secondaryLabel(context),
        onPressed: _busy ? null : onPressed,
      );
}
