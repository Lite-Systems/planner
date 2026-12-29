import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/form_route.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../money/widgets/awaiting_payment.dart' show markPaid;
import '../../projects/screens/add_task_screen.dart';
import '../../projects/screens/project_detail_screen.dart';
import '../../projects/widgets/project_mark.dart';
import 'day_items.dart';

void editTask(BuildContext context, ProjectTask task) => openForm<void>(
  context,
  AddTaskScreen(task: task, projectId: task.projectId),
);

void openTaskProject(BuildContext context, String id) {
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

/// Opens [task] in a sheet, for pages too narrow for [TaskDetailsCard]. The
/// page of its own project leaves out [linksProject].
Future<void> showTaskDetails(
  BuildContext context,
  ProjectTask task, {
  bool linksProject = true,
}) => showAppSheet<void>(
  context,
  Builder(
    builder: (sheetContext) => TaskDetails(
      taskId: task.id,
      projectId: task.projectId,
      onEdit: (current) {
        Navigator.pop(sheetContext);
        editTask(context, current);
      },
      onOpenProject: linksProject
          ? (id) {
              Navigator.pop(sheetContext);
              openTaskProject(context, id);
            }
          : null,
    ),
  ),
);

/// The details in the side column of a wide page, which scrolls around them.
class TaskDetailsCard extends StatelessWidget {
  const TaskDetailsCard({
    super.key,
    required this.task,
    required this.onClose,
    this.linksProject = true,
  });

  final ProjectTask task;
  final VoidCallback onClose;

  /// Off on the page of the task's own project.
  final bool linksProject;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppCard.container(context, radius: AppRadius.xl),
    child: TaskDetails(
      key: ValueKey(task.id),
      taskId: task.id,
      projectId: task.projectId,
      onEdit: (current) => editTask(context, current),
      onOpenProject: linksProject ? (id) => openTaskProject(context, id) : null,
      onClose: onClose,
      scrolls: false,
    ),
  );
}

/// What a task needs, with its actions. Shown in a sheet on phones and beside
/// the list on wide screens, and always reads the task's current version.
class TaskDetails extends StatelessWidget {
  const TaskDetails({
    super.key,
    required this.taskId,
    required this.projectId,
    required this.onEdit,
    this.onOpenProject,
    this.onClose,
    this.scrolls = true,
  });

  final String taskId;
  final String projectId;
  final ValueChanged<ProjectTask> onEdit;

  /// Makes the project's name a link.
  final ValueChanged<String>? onOpenProject;

  /// Shows a close button, where the details took the place of something else.
  final VoidCallback? onClose;

  /// Off inside a column that already scrolls.
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    final task = context.select<ProjectProvider, ProjectTask?>(
      (p) => p.getTasks(projectId).where((t) => t.id == taskId).firstOrNull,
    );
    if (task == null) return const SizedBox.shrink();
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _content(context, task),
      ),
    );
    return scrolls
        ? SingleChildScrollView(
            key: const ValueKey('task-details'),
            primary: false,
            child: body,
          )
        : KeyedSubtree(key: const ValueKey('task-details'), child: body);
  }

  List<Widget> _content(BuildContext context, ProjectTask task) {
    final provider = context.read<ProjectProvider>();
    final locale = context.locale.toString();
    final due = taskDueDate(task);
    final meeting = task.type == 'meeting';
    final assignees = provider.assigneesFor(task);
    final value = AppText.body(context).copyWith(fontWeight: FontWeight.w500);
    final muted = AppText.body(
      context,
    ).copyWith(color: AppColors.secondaryLabel(context));
    return [
      Row(
        children: [
          Expanded(child: _projectLink(context, task)),
          _IconButton(
            key: const ValueKey('details-edit'),
            icon: CupertinoIcons.pencil,
            label: 'editTask'.tr(),
            onTap: () => onEdit(task),
          ),
          if (onClose != null)
            _IconButton(
              key: const ValueKey('details-close'),
              icon: CupertinoIcons.xmark,
              label: 'closeDetails'.tr(),
              onTap: onClose!,
            ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        task.name,
        style: AppText.sectionTitle(context).copyWith(height: 1.3),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: _actions(context, task)),
      const SizedBox(height: 14),
      _Fact(
        label: 'status'.tr(),
        child: Text(taskStatusKey(task).tr(), style: value),
      ),
      _Fact(
        label: (meeting ? 'meetingTime' : 'endDate').tr(),
        child: Text(
          due == null
              ? 'noDueDate'.tr()
              : meeting
              ? '${DateFormat.MMMEd(locale).format(due)}  '
                    '\u2066${DateFormat('HH:mm', 'en').format(due)}\u2069'
              : DateFormat.MMMEd(locale).format(due),
          textAlign: TextAlign.end,
          style: isTaskOverdue(task, DateTime.now())
              ? value.copyWith(color: AppColors.danger(context))
              : value,
        ),
      ),
      _Fact(
        label: 'recordedTime'.tr(),
        child: Wrap(
          spacing: 6,
          alignment: WrapAlignment.end,
          children: [
            TaskElapsed(
              task: task,
              builder: (context, elapsed) => Text(
                elapsed,
                textDirection: TextDirection.ltr,
                style: value.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (task.estimatedTime > 0)
              Text('/ ${formatHours(task.estimatedTime)}', style: muted),
          ],
        ),
      ),
      if (TaskPrice.isShownFor(task))
        _Fact(
          label: 'cost'.tr(),
          child: Wrap(
            spacing: 6,
            alignment: WrapAlignment.end,
            children: [
              TaskPrice(task: task, style: value),
              Text(
                (task.isPaid ? 'paid' : 'unpaid').tr(),
                style: task.isPaid
                    ? value.copyWith(color: AppColors.success(context))
                    : muted,
              ),
            ],
          ),
        ),
      _Fact(
        label: 'type'.tr(),
        child: Text(task.type.tr(), style: value),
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
        const SizedBox(height: 14),
        Text(
          task.details.trim(),
          style: AppText.body(context).copyWith(height: 1.5),
        ),
      ],
      if (task.subTasks.isNotEmpty) ...[
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: Text('subtasksList'.tr(), style: AppText.cardTitle(context)),
        ),
        const SizedBox(height: 2),
        for (final (index, item) in task.subTasks.indexed)
          _subtask(context, task, index, item),
      ],
    ];
  }

  Widget _projectLink(BuildContext context, ProjectTask task) {
    final project = context.select<ProjectProvider, Project?>(
      (p) => p.projects.where((x) => x.id == task.projectId).firstOrNull,
    );
    final open = onOpenProject;
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (project != null) ...[
          ProjectMark(project: project),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            project?.name ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(context).copyWith(
              fontWeight: FontWeight.w600,
              color: open == null
                  ? AppColors.secondaryLabel(context)
                  : AppColors.primaryText(context),
            ),
          ),
        ),
      ],
    );
    if (open == null) return name;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CupertinoButton(
        key: const ValueKey('details-project'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => open(task.projectId),
        child: Semantics(hint: 'openProject'.tr(), child: name),
      ),
    );
  }

  List<Widget> _actions(BuildContext context, ProjectTask task) {
    final awaitsPayment = task.isDone && !task.isPaid && task.cost > 0;
    final quiet = AppColors.elevatedBackground(context);
    final label = AppColors.label.resolveFrom(context);
    return [
      if (!task.isDone)
        TaskActionButton(
          buttonKey: const ValueKey('details-timer'),
          icon: task.isTimerRunning
              ? CupertinoIcons.pause_fill
              : CupertinoIcons.play_fill,
          label: (task.isTimerRunning ? 'pauseTimer' : 'startTimer').tr(),
          background: AppColors.primary(context),
          foreground: AppColors.onPrimary(context),
          onTap: () => context.read<ProjectProvider>().toggleTaskTimer(
            task.id,
            task.projectId,
          ),
        ),
      if (awaitsPayment)
        TaskActionButton(
          buttonKey: const ValueKey('details-paid'),
          icon: CupertinoIcons.checkmark,
          label: 'markPaid'.tr(),
          background: AppColors.primary(context),
          foreground: AppColors.onPrimary(context),
          onTap: () => markPaid(context, task),
        ),
      TaskActionButton(
        buttonKey: const ValueKey('details-done'),
        icon: task.isDone
            ? CupertinoIcons.arrow_counterclockwise
            : CupertinoIcons.checkmark,
        label: (task.isDone ? 'reopenTask' : 'done').tr(),
        semanticLabel: task.isDone ? null : 'markTaskDone'.tr(),
        background: quiet,
        foreground: label,
        onTap: () =>
            changeTaskStatus(context, task, task.isDone ? 'toDo' : 'done'),
      ),
    ];
  }

  Widget _subtask(
    BuildContext context,
    ProjectTask task,
    int index,
    Map<String, dynamic> item,
  ) {
    final done = item['isDone'] == true;
    final title = '${item['title'] ?? ''}';
    void toggle() => context.read<ProjectProvider>().setSubtaskDone(
      task.id,
      task.projectId,
      index,
      !done,
    );
    return Semantics(
      checked: done,
      enabled: true,
      label: title,
      excludeSemantics: true,
      onTap: toggle,
      child: CupertinoButton(
        key: ValueKey('subtask-$index'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        minimumSize: const Size(44, 44),
        onPressed: toggle,
        child: Row(
          children: [
            CheckMark(done: done),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppText.body(context).copyWith(
                  color: done ? AppColors.secondaryLabel(context) : null,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Icon(
      icon,
      size: 20,
      color: AppColors.secondaryLabel(context),
      semanticLabel: label,
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large text wraps the label instead of pushing the value out.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.45),
            child: Text(
              label,
              style: AppText.body(
                context,
              ).copyWith(color: AppColors.secondaryLabel(context)),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Align(alignment: AlignmentDirectional.topEnd, child: child),
          ),
        ],
      ),
    ),
  );
}
