import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../projects/screens/add_task_screen.dart';
import '../../projects/screens/project_detail_screen.dart';
import '../../projects/widgets/task_card.dart' show buildTypeTag;
import 'day_items.dart';

void _editTask(BuildContext context, ProjectTask task) =>
    Navigator.of(context).push(
      NoAnimationPageRoute(
        builder: (_) => AddTaskScreen(task: task, projectId: task.projectId),
      ),
    );

void _openProject(BuildContext context, String id) {
  final project = context
      .read<ProjectProvider>()
      .projects
      .where((p) => p.id == id)
      .firstOrNull;
  if (project == null) return;
  Navigator.of(context).push(
    NoAnimationPageRoute(builder: (_) => ProjectDetailScreen(project: project)),
  );
}

/// Opens [task] in a sheet, for panes too narrow for [TaskDetailsPane].
Future<void> showTaskDetails(BuildContext context, ProjectTask task) =>
    showAppSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => TaskDetails(
          taskId: task.id,
          projectId: task.projectId,
          onEdit: (current) {
            Navigator.pop(sheetContext);
            _editTask(context, current);
          },
          onOpenProject: (id) {
            Navigator.pop(sheetContext);
            _openProject(context, id);
          },
        ),
      ),
    );

/// The details beside a list of tasks on wide screens.
class TaskDetailsPane extends StatelessWidget {
  const TaskDetailsPane({super.key, required this.task, required this.width});

  final ProjectTask? task;
  final double width;

  static double widthFor(double available) =>
      (available * 0.36).clamp(340.0, 440.0);

  @override
  Widget build(BuildContext context) {
    final task = this.task;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        border: BorderDirectional(
          start: BorderSide(color: AppColors.separator(context)),
        ),
      ),
      child: task == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Text(
                  'selectTaskForDetails'.tr(),
                  textAlign: TextAlign.center,
                  style: AppText.bodySecondary(context),
                ),
              ),
            )
          : TaskDetails(
              key: ValueKey(task.id),
              taskId: task.id,
              projectId: task.projectId,
              onEdit: (current) => _editTask(context, current),
              onOpenProject: (id) => _openProject(context, id),
            ),
    );
  }
}

/// What a task needs, with its actions. Shown in a sheet on phones and beside
/// the timeline on wide screens, and always reads the task's current version.
class TaskDetails extends StatelessWidget {
  const TaskDetails({
    super.key,
    required this.taskId,
    required this.projectId,
    required this.onEdit,
    required this.onOpenProject,
  });

  final String taskId;
  final String projectId;
  final ValueChanged<ProjectTask> onEdit;
  final ValueChanged<String> onOpenProject;

  @override
  Widget build(BuildContext context) {
    final task = context.select<ProjectProvider, ProjectTask?>(
      (p) => p.getTasks(projectId).where((t) => t.id == taskId).firstOrNull,
    );
    if (task == null) return const SizedBox.shrink();
    // Rebuild when amounts are hidden or shown.
    context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final settings = context.read<SettingsProvider>();
    final provider = context.read<ProjectProvider>();
    final locale = context.locale.toString();
    final status = taskStatusKey(task);
    final due = taskDueDate(task);
    final meeting = task.type == 'meeting';
    final assignees = provider.assigneesFor(task);
    final value = AppText.body(context).copyWith(fontWeight: FontWeight.w700);

    return SingleChildScrollView(
      key: const ValueKey('task-details'),
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            task.name,
            style: AppText.sectionTitle(context).copyWith(height: 1.3),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              key: const ValueKey('details-project'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => onOpenProject(task.projectId),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      projectNameOf(context, task.projectId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: value.copyWith(
                        color: AppColors.primaryText(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 14,
                    color: AppColors.primaryText(context),
                    semanticLabel: 'openProject'.tr(),
                  ),
                ],
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              buildTypeTag(task.type),
              AppBadge(label: status.tr(), color: taskStatusColor(status)),
              if (task.cost > 0)
                AppBadge(
                  label: (task.isPaid ? 'paid' : 'unpaid').tr(),
                  color: task.isPaid ? AppColors.success : AppColors.warning,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!task.isDone)
                TaskActionButton(
                  buttonKey: const ValueKey('details-timer'),
                  icon: task.isTimerRunning
                      ? CupertinoIcons.pause_fill
                      : CupertinoIcons.play_fill,
                  label: (task.isTimerRunning ? 'pauseTimer' : 'startTimer')
                      .tr(),
                  background: AppColors.primary,
                  foreground: AppColors.onPrimary,
                  onTap: () =>
                      provider.toggleTaskTimer(task.id, task.projectId),
                ),
              TaskActionButton(
                buttonKey: const ValueKey('details-done'),
                icon: task.isDone
                    ? CupertinoIcons.arrow_counterclockwise
                    : CupertinoIcons.checkmark,
                label: (task.isDone ? 'reopenTask' : 'done').tr(),
                semanticLabel: task.isDone ? null : 'markTaskDone'.tr(),
                foreground: AppColors.label.resolveFrom(context),
                onTap: () =>
                    provider.setTaskStatus(task, task.isDone ? 'toDo' : 'done'),
              ),
              TaskActionButton(
                buttonKey: const ValueKey('details-edit'),
                icon: CupertinoIcons.pencil,
                label: 'editTask'.tr(),
                foreground: AppColors.label.resolveFrom(context),
                onTap: () => onEdit(task),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Fact(
            label: (meeting ? 'meetingTime' : 'endDate').tr(),
            child: Text(
              due == null
                  ? 'noDueDate'.tr()
                  : meeting
                  ? '${DateFormat.MMMEd(locale).format(due)}  '
                        '\u2066${DateFormat('HH:mm', 'en').format(due)}\u2069'
                  : DateFormat.MMMEd(locale).format(due),
              style: isTaskOverdue(task, DateTime.now())
                  ? value.copyWith(
                      color: AppText.amount(context, AppColors.danger).color,
                    )
                  : value,
            ),
          ),
          _Fact(
            label: 'recordedTime'.tr(),
            child: TaskElapsed(
              task: task,
              builder: (context, elapsed) => Text(
                elapsed,
                textDirection: TextDirection.ltr,
                style: value.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (task.cost > 0)
            _Fact(
              label: 'cost'.tr(),
              child: Text(
                settings.formatMoney(task.cost, task.currency),
                textDirection: TextDirection.ltr,
                style: value,
              ),
            ),
          if (assignees.isNotEmpty)
            _Fact(
              label: 'assignees'.tr(),
              child: Text(
                [for (final member in assignees) member.name].join('\n'),
                textAlign: TextAlign.end,
                style: value,
              ),
            ),
          if (task.details.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('details'.tr(), style: AppText.bodySecondary(context)),
            const SizedBox(height: 6),
            Text(
              task.details.trim(),
              style: AppText.body(context).copyWith(height: 1.5),
            ),
          ],
          if (task.subTasks.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('subtasksList'.tr(), style: AppText.bodySecondary(context)),
            for (final item in task.subTasks)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      item['isDone'] == true
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      size: 20,
                      color: item['isDone'] == true
                          ? AppColors.success
                          : AppColors.secondaryLabel(context),
                      semanticLabel: item['isDone'] == true
                          ? 'done'.tr()
                          : 'toDo'.tr(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${item['title'] ?? ''}',
                        style: AppText.body(context),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.separator(context))),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: AppText.bodySecondary(context))),
        const SizedBox(width: 12),
        Flexible(child: child),
      ],
    ),
  );
}
