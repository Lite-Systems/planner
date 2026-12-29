import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../projects/widgets/project_mark.dart';

Project? _projectOf(BuildContext context, String projectId) =>
    context.select<ProjectProvider, Project?>(
      (p) => p.projects.where((x) => x.id == projectId).firstOrNull,
    );

String projectNameOf(BuildContext context, String projectId) =>
    context.select<ProjectProvider, String>(
      (p) => p.projects.where((x) => x.id == projectId).firstOrNull?.name ?? '',
    );

/// Isolated, so Arabic keeps the order of the hours and minutes.
String _clock(DateTime time) =>
    '\u2066${DateFormat('HH:mm', 'en').format(time)}\u2069';

/// The day a task is due, and the time of a meeting. Null without a due date.
String? taskDueText(BuildContext context, ProjectTask task) {
  final due = taskDueDate(task);
  if (due == null) return null;
  final day = DateFormat.MMMd(context.locale.toString()).format(due);
  return task.type == 'meeting' ? '$day  ${_clock(due)}' : day;
}

/// Moves [task] to [status]. Finishing it offers to undo, because one tap on a
/// checkbox also stops the timer and sets the price.
Future<void> changeTaskStatus(
  BuildContext context,
  ProjectTask task,
  String status,
) async {
  final provider = context.read<ProjectProvider>();
  final overlay = Navigator.of(context).overlay;
  await provider.setTaskStatus(task, status);
  if (status != 'done' || task.isDone || !(overlay?.mounted ?? false)) return;
  showUndoToast(
    overlay!,
    message: 'taskMarkedDone'.tr(),
    onUndo: () => provider.undoFinish(task),
  );
}

/// A filled button with an icon, for what can be done with a task.
class TaskActionButton extends StatelessWidget {
  const TaskActionButton({
    super.key,
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.semanticLabel,
  });

  final Key? buttonKey;
  final IconData icon;
  final String label;
  final String? semanticLabel;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: buttonKey,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    minimumSize: const Size(44, 46),
    color: background,
    borderRadius: BorderRadius.circular(AppRadius.md),
    onPressed: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: foreground),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            semanticsLabel: semanticLabel,
            style: AppText.body(
              context,
            ).copyWith(fontWeight: FontWeight.w600, color: foreground),
          ),
        ),
      ],
    ),
  );
}

/// The square box that finishes or reopens something.
class TaskCheckbox extends StatelessWidget {
  const TaskCheckbox({
    super.key,
    required this.done,
    required this.label,
    required this.onTap,
  });

  final bool done;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: done,
    enabled: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(44, AppDensity.space(context, 52, compact: 44)),
      onPressed: onTap,
      child: CheckMark(done: done),
    ),
  );
}

/// The square itself.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      color: done ? AppColors.primary(context) : null,
      borderRadius: BorderRadius.circular(7),
      border: Border.all(
        width: 2,
        color: done
            ? AppColors.primary(context)
            : AppColors.controlBorder(context),
      ),
    ),
    child: done
        ? Icon(
            CupertinoIcons.checkmark,
            size: 13,
            color: AppColors.onPrimary(context),
          )
        : null,
  );
}

/// A task's price. It grows while the timer of hourly work runs, in step with
/// the meter.
class TaskPrice extends StatelessWidget {
  const TaskPrice({super.key, required this.task, required this.style});

  final ProjectTask task;
  final TextStyle style;

  static bool _live(ProjectTask task) =>
      task.isTimerRunning && task.earnsByTime;

  static bool isShownFor(ProjectTask task) => task.cost > 0 || _live(task);

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    Widget amount(double value) => Text(
      settings.formatMoney(value, task.currency),
      textDirection: TextDirection.ltr,
      style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    if (!_live(task)) return amount(task.cost);
    return TaskSeconds(
      task: task,
      builder: (_, seconds) => amount(task.earnedIn(seconds)),
    );
  }
}

/// One task in a list: the box finishes it, the last button runs its timer and
/// the rest of the row opens its details. While tasks are being [picked], the
/// whole row is one choice instead.
class DayTaskRow extends StatelessWidget {
  const DayTaskRow({
    super.key,
    required this.task,
    required this.selected,
    required this.onOpen,
    this.showDueDate = false,
    this.showTime = false,
    this.showStatus = false,
    this.showPaid = false,
    this.showProject = true,
    this.picked,
    this.divider = true,
  });

  final ProjectTask task;
  final bool selected;

  /// Whether the task is among those picked, or null when none are.
  final bool? picked;
  final bool showDueDate;

  /// When a meeting starts, for lists of a single day.
  final bool showTime;

  /// Marks work in progress, for lists that mix statuses.
  final bool showStatus;

  /// Marks work that has been paid for.
  final bool showPaid;

  /// Off on the project's own page.
  final bool showProject;

  /// The line under the row.
  final bool divider;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final done = task.isDone;
    final picked = this.picked;
    final inset = AppDensity.space(context, 10, compact: 4);
    final height = AppDensity.space(context, 60, compact: 44);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected || picked == true ? AppColors.selected(context) : null,
        borderRadius: selected || picked == true
            ? BorderRadius.circular(AppRadius.md)
            : null,
        border: selected || picked == true || !divider
            ? null
            : Border(bottom: BorderSide(color: AppColors.separator(context))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Without room for a column of its own, the amount joins the text.
          final roomy =
              constraints.maxWidth >=
              MediaQuery.textScalerOf(context).scale(340);
          final text = Row(
            children: [
              Expanded(
                child: TaskRowText(
                  task: task,
                  showProject: showProject,
                  showDueDate: showDueDate,
                  showTime: showTime,
                  showStatus: showStatus,
                  showPaid: showPaid,
                  showFigures: !roomy,
                ),
              ),
              if (roomy) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: _RowFigures(task: task),
                ),
              ],
            ],
          );
          if (picked != null) {
            return Semantics(
              checked: picked,
              enabled: true,
              child: CupertinoButton(
                key: ValueKey('open-${task.id}'),
                padding: EdgeInsetsDirectional.fromSTEB(0, inset, 10, inset),
                minimumSize: Size(44, height),
                onPressed: onOpen,
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Icon(
                        picked
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.circle,
                        size: 24,
                        color: picked
                            ? AppColors.primary(context)
                            : AppColors.controlBorder(context),
                      ),
                    ),
                    Expanded(child: text),
                  ],
                ),
              ),
            );
          }
          return Row(
            children: [
              TaskCheckbox(
                key: ValueKey('toggle-${task.id}'),
                done: done,
                label:
                    '${(done ? 'reopenTask' : 'markTaskDone').tr()}: '
                    '${task.name}',
                onTap: () =>
                    changeTaskStatus(context, task, done ? 'toDo' : 'done'),
              ),
              Expanded(
                child: CupertinoButton(
                  key: ValueKey('open-${task.id}'),
                  padding: EdgeInsets.symmetric(vertical: inset),
                  minimumSize: Size(44, height),
                  onPressed: onOpen,
                  child: text,
                ),
              ),
              if (done) const SizedBox(width: 10) else _TimerButton(task: task),
            ],
          );
        },
      ),
    );
  }
}

/// Starts or pauses a task's timer from its row.
class _TimerButton extends StatelessWidget {
  const _TimerButton({required this.task});

  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    final running = task.isTimerRunning;
    return CupertinoButton(
      key: ValueKey('timer-${task.id}'),
      padding: EdgeInsets.zero,
      minimumSize: Size(44, AppDensity.space(context, 52, compact: 44)),
      onPressed: () => context.read<ProjectProvider>().toggleTaskTimer(
        task.id,
        task.projectId,
      ),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: running ? AppColors.live : null,
        ),
        child: Icon(
          running ? CupertinoIcons.pause_fill : CupertinoIcons.play,
          size: running ? 15 : 19,
          color: running ? AppColors.onLive : AppColors.primaryText(context),
          semanticLabel:
              '${(running ? 'pauseTimer' : 'startTimer').tr()}: ${task.name}',
        ),
      ),
    );
  }
}

/// Recorded time: a clock while it runs, hours and minutes afterwards.
class _RowTime extends StatelessWidget {
  const _RowTime({required this.task, required this.style});

  final ProjectTask task;
  final TextStyle style;

  static bool isShownFor(ProjectTask task) =>
      task.isTimerRunning || task.timeSpentInSeconds >= 60;

  @override
  Widget build(BuildContext context) => TaskSeconds(
    task: task,
    builder: (context, seconds) {
      final text = task.isTimerRunning
          ? formatClock(seconds)
          : formatHoursMinutes(seconds);
      return Text(
        text,
        textDirection: TextDirection.ltr,
        semanticsLabel: '${'recordedTime'.tr()} $text',
        style: style.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    },
  );
}

/// The price over the recorded time, at the end of a row.
class _RowFigures extends StatelessWidget {
  const _RowFigures({required this.task});

  final ProjectTask task;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      if (TaskPrice.isShownFor(task))
        FittedBox(
          fit: BoxFit.scaleDown,
          child: TaskPrice(
            task: task,
            style: AppText.body(context).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      if (_RowTime.isShownFor(task))
        _RowTime(task: task, style: AppText.bodySecondary(context)),
    ],
  );
}

/// A task's name over its project, and what else the list needs to show.
class TaskRowText extends StatelessWidget {
  const TaskRowText({
    super.key,
    required this.task,
    this.showProject = true,
    this.showDueDate = false,
    this.showTime = false,
    this.showStatus = false,
    this.showPaid = false,
    this.showFigures = false,
  });

  final ProjectTask task;
  final bool showProject;
  final bool showDueDate;
  final bool showTime;
  final bool showStatus;
  final bool showPaid;

  /// The price and the recorded time, where they have no column of their own.
  final bool showFigures;

  @override
  Widget build(BuildContext context) {
    final small = AppText.bodySecondary(context);
    final strong = small.copyWith(fontWeight: FontWeight.w600);
    final due = showDueDate
        ? taskDueText(context, task)
        : showTime && task.type == 'meeting'
        ? _clock(task.startDate)
        : null;
    final checked = task.subTasks.where((s) => s['isDone'] == true).length;
    final project = showProject ? _projectOf(context, task.projectId) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          task.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.body(context).copyWith(
            fontWeight: FontWeight.w500,
            height: 1.35,
            decoration: task.isDone ? TextDecoration.lineThrough : null,
            color: task.isDone ? AppColors.secondaryLabel(context) : null,
          ),
        ),
        const SizedBox(height: 3),
        Wrap(
          spacing: 12,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (project != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProjectMark(project: project, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  ),
                ],
              ),
            if (due != null)
              Text(
                due,
                style: isTaskOverdue(task, DateTime.now())
                    ? strong.copyWith(color: AppColors.danger(context))
                    : small,
              ),
            if (showStatus && taskStatusKey(task) == 'inProgress')
              Text('inProgress'.tr(), style: strong),
            if (showPaid && task.isPaid)
              Text(
                'paid'.tr(),
                style: small.copyWith(color: AppColors.success(context)),
              ),
            if (task.subTasks.isNotEmpty)
              Text(
                // Isolated so Arabic does not swap the two numbers.
                '\u2066$checked/${task.subTasks.length}\u2069',
                semanticsLabel:
                    '${'subtasksList'.tr()} $checked/${task.subTasks.length}',
                style: small,
              ),
            if (showFigures && TaskPrice.isShownFor(task))
              TaskPrice(
                task: task,
                style: strong.copyWith(
                  color: AppColors.label.resolveFrom(context),
                ),
              ),
            if (showFigures && _RowTime.isShownFor(task))
              _RowTime(task: task, style: small),
          ],
        ),
      ],
    );
  }
}

/// The day's meetings by time.
class DayMeetings extends StatelessWidget {
  const DayMeetings({super.key, required this.meetings, required this.onOpen});

  final List<ProjectTask> meetings;
  final ValueChanged<ProjectTask> onOpen;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(16, 14, 16, meetings.isEmpty ? 14 : 4),
    decoration: AppCard.container(context, radius: AppRadius.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('meetings'.tr(), style: AppText.cardTitle(context)),
        ),
        const SizedBox(height: 6),
        if (meetings.isEmpty)
          Text('noMeetings'.tr(), style: AppText.bodySecondary(context))
        else
          for (final task in meetings) ...[
            if (task != meetings.first)
              Container(height: 1, color: AppColors.separator(context)),
            _meeting(context, task),
          ],
      ],
    ),
  );

  Widget _meeting(BuildContext context, ProjectTask task) => CupertinoButton(
    key: ValueKey('meeting-${task.id}'),
    padding: EdgeInsets.symmetric(
      vertical: AppDensity.space(context, 12, compact: 6),
    ),
    minimumSize: Size(44, AppDensity.space(context, 48, compact: 44)),
    onPressed: () => onOpen(task),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat('HH:mm', 'en').format(task.startDate),
          textDirection: TextDirection.ltr,
          style: AppText.cardTitle(context).copyWith(
            fontWeight: FontWeight.w500,
            color: task.isDone ? AppColors.secondaryLabel(context) : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(child: TaskRowText(task: task)),
      ],
    ),
  );
}
