import 'dart:ui' as ui;
import 'package:planner/core/utils/app_colors.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/core/utils/timer_ticker.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

class TaskCard extends StatefulWidget {
  const TaskCard({
    super.key,
    required this.onTap,
    required this.task,
    this.isSelectionMode = false,
    this.selectedTaskIds = const {},
    this.onToggleDone,
  });
  final Function()? onTap;
  final bool isSelectionMode;
  final Set<String> selectedTaskIds;
  final ProjectTask task;

  /// Shows a one-tap complete/reopen button when set.
  final VoidCallback? onToggleDone;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    // Subscribe only to the settings that affect this card's amounts;
    // unrelated settings churn (theme, rate refresh, …) must not rebuild it.
    context.select<SettingsProvider, (bool, String)>(
      (s) => (s.hideAmounts, s.currency),
    );
    final settings = context.read<SettingsProvider>();
    final selected =
        widget.isSelectionMode && widget.selectedTaskIds.contains(task.id);
    final status = task.isDone
        ? 'done'
        : (task.status == 'todo' ? 'toDo' : task.status);
    final statusColor = taskStatusColor(status);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    AppColors.primary.withValues(alpha: 0.06),
                    AppColors.cardBackground(context),
                  )
                : AppColors.cardBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : (_hovered
                        ? AppColors.primary.withValues(alpha: 0.35)
                        : AppColors.separator(context)),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: AppShadows.card(context),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg - 1),
            child: Stack(
              children: [
                // Status accent on the leading edge.
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 4, color: statusColor),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 14, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.isSelectionMode)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: 12,
                            top: 2,
                          ),
                          child: FaIcon(
                            selected
                                ? FontAwesomeIcons.solidCircleCheck
                                : FontAwesomeIcons.circle,
                            color: selected
                                ? AppColors.primary
                                : CupertinoColors.systemGrey,
                            size: 20,
                          ),
                        ),
                      if (widget.onToggleDone != null &&
                          !widget.isSelectionMode)
                        _DoneButton(
                          done: task.isDone,
                          onPressed: widget.onToggleDone!,
                        ),
                      Expanded(
                        child: _content(context, task, settings, status),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    ProjectTask task,
    SettingsProvider settings,
    String status,
  ) {
    final muted = AppColors.secondaryLabel(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                task.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  decoration: task.isDone ? TextDecoration.lineThrough : null,
                  decorationColor: muted,
                  color: task.isDone ? muted : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  settings.formatMoney(task.cost, task.currency),
                  textDirection: ui.TextDirection.ltr,
                  style: AppText.amount(
                    context,
                    task.isPaid
                        ? AppColors.success
                        : AppColors.label.resolveFrom(context),
                  ).copyWith(fontSize: 14),
                ),
                if (task.estimatedTime > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${task.estimatedTime} ${'hours'.tr()}',
                    style: AppText.micro(context),
                  ),
                ],
              ],
            ),
          ],
        ),
        if (task.details.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            task.details,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.bodySecondary(context),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppBadge(
                    label: status.tr(),
                    color: taskStatusColor(status),
                    dot: true,
                  ),
                  buildTypeTag(task.type),
                  if (!task.isDone && taskDueDate(task) != null)
                    TaskDueBadge(task: task),
                  buildPaymentTag(context, task),
                  // Ticks itself every second; only this chip rebuilds.
                  TaskTimerChip(task: task),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _TimerButton(task: task),
          ],
        ),
        if (task.timerStartAt != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              FaIcon(FontAwesomeIcons.clockRotateLeft, size: 10, color: muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${'timerStart'.tr()}: ${DateFormat('HH:mm', 'en').format(task.timerStartAt!)}'
                  '${task.timerEndAt != null ? '  ·  ${'timerEnd'.tr()}: ${DateFormat('HH:mm', 'en').format(task.timerEndAt!)}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.micro(context),
                ),
              ),
            ],
          ),
        ],
        if (task.subTasks.isNotEmpty) ...[
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final doneCount = task.subTasks
                  .where((s) => s['isDone'] == true)
                  .length;
              final totalCount = task.subTasks.length;
              final progress = doneCount / totalCount;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.checkmark_square,
                        size: 13,
                        color: muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'todoList'.tr(),
                          style: AppText.caption(context),
                        ),
                      ),
                      Text(
                        '$doneCount/$totalCount · ${(progress * 100).toStringAsFixed(0)}%',
                        style: AppText.caption(context).copyWith(
                          fontWeight: FontWeight.w800,
                          color: progress >= 1
                              ? AppColors.success
                              : AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppProgressBar(value: progress, height: 5),
                ],
              );
            },
          ),
        ],
        _TaskAssigneeChips(task: task),
      ],
    );
  }

  Widget buildPaymentTag(BuildContext context, ProjectTask task) {
    return Selector<WalletProvider, String?>(
      selector: (_, walletProvider) => walletProvider.paymentMethods
          .where((m) => m.id == task.paymentMethodId)
          .firstOrNull
          ?.name,
      builder: (context, paymentName, _) => AppBadge(
        icon: task.isPaid
            ? CupertinoIcons.checkmark_circle_fill
            : CupertinoIcons.clock,
        label: task.isPaid ? (paymentName ?? 'paid'.tr()) : 'unpaid'.tr(),
        color: task.isPaid ? AppColors.success : AppColors.warning,
      ),
    );
  }
}

/// The task's due day, highlighted once it has passed. Needs a due date.
class TaskDueBadge extends StatelessWidget {
  const TaskDueBadge({super.key, required this.task});

  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    final overdue = isTaskOverdue(task, DateTime.now());
    final date = DateFormat.MMMd(
      context.locale.toString(),
    ).format(taskDueDate(task)!);
    return AppBadge(
      icon: overdue
          ? CupertinoIcons.exclamationmark_circle_fill
          : CupertinoIcons.calendar,
      // Not a middle dot: next to Arabic digits it reads as a zero.
      label: overdue ? '${'overdue'.tr()}: $date' : date,
      color: overdue ? AppColors.danger : CupertinoColors.systemGrey,
    );
  }
}

Widget buildTypeTag(String type) {
  final color = switch (type) {
    'bug' => AppColors.danger,
    'meeting' => AppColors.accent,
    'enhancement' => AppColors.info,
    _ => AppColors.primary,
  };
  final icon = switch (type) {
    'bug' => CupertinoIcons.ant,
    'meeting' => CupertinoIcons.person_2,
    'enhancement' => CupertinoIcons.wand_stars,
    _ => CupertinoIcons.sparkles,
  };
  return AppBadge(label: type.tr(), color: color, icon: icon);
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.done, required this.onPressed});

  final bool done;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 4),
    child: CupertinoButton(
      key: const ValueKey('task-toggle-done'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(40, 40),
      onPressed: onPressed,
      child: Icon(
        done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
        size: 24,
        color: done ? AppColors.success : AppColors.secondaryLabel(context),
        semanticLabel: (done ? 'reopenTask' : 'markTaskDone').tr(),
      ),
    ),
  );
}

class _TimerButton extends StatelessWidget {
  const _TimerButton({required this.task});

  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    final running = task.isTimerRunning;
    final color = running ? AppColors.danger : AppColors.primary;
    return Semantics(
      button: true,
      label: (running ? 'timerEnd' : 'timerStart').tr(),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Provider.of<ProjectProvider>(
            context,
            listen: false,
          ).toggleTaskTimer(task.id, task.projectId),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: running ? color : color.withValues(alpha: 0.12),
              boxShadow: running
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: FaIcon(
                running ? FontAwesomeIcons.stop : FontAwesomeIcons.play,
                size: 12,
                color: running ? CupertinoColors.white : color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Assignee avatar chips for a task. Isolated into its own widget so a member
/// change rebuilds only these chips instead of the entire task card.
class _TaskAssigneeChips extends StatelessWidget {
  const _TaskAssigneeChips({required this.task});

  final ProjectTask task;

  @override
  Widget build(BuildContext context) {
    final assignees = context.watch<ProjectProvider>().assigneesFor(task);
    if (assignees.isEmpty) return const SizedBox.shrink();
    final visible = assignees.take(3).toList();
    final overflow = assignees.length - visible.length;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...visible.map((m) {
            final color = Color(m.color);
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(
                  m.initials,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            );
          }),
          if (overflow > 0)
            Text(
              '+$overflow',
              style: const TextStyle(
                fontSize: 11,
                color: CupertinoColors.systemGrey,
              ),
            ),
        ],
      ),
    );
  }
}

/// Elapsed-time chip for a task. Runs its own one-second ticker so only this
/// chip rebuilds per tick — the surrounding card stays static, which matters
/// on desktop where many cards can be visible at once.
class TaskTimerChip extends StatefulWidget {
  const TaskTimerChip({super.key, required this.task});

  final ProjectTask task;

  @override
  State<TaskTimerChip> createState() => _TaskTimerChipState();
}

class _TaskTimerChipState extends State<TaskTimerChip> {
  bool _attached = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TaskTimerChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.task.isTimerRunning != oldWidget.task.isTimerRunning) _sync();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  /// Attaches to the shared one-second ticker only while this task's timer is
  /// running. The ticker stops itself once the last chip detaches — on pause,
  /// completion, archive, deletion, or when the card leaves the viewport.
  void _sync() {
    if (widget.task.isTimerRunning) {
      if (!_attached) {
        _attached = true;
        TimerTicker.instance.acquire();
      }
    } else {
      _detach();
    }
  }

  void _detach() {
    if (!_attached) return;
    _attached = false;
    TimerTicker.instance.release();
  }

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(duration.inHours)}:'
        '${twoDigits(duration.inMinutes.remainder(60))}:'
        '${twoDigits(duration.inSeconds.remainder(60))}';
  }

  int get _currentSeconds {
    final task = widget.task;
    var seconds = task.timeSpentInSeconds;
    if (task.isTimerRunning && task.lastStartTime != null) {
      seconds += DateTime.now().difference(task.lastStartTime!).inSeconds;
    }
    return seconds;
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    // Only running-timer chips listen to the shared ticker, so a static chip
    // never rebuilds while some other task's timer is ticking.
    if (!task.isTimerRunning) return _buildChip(context, task);
    return ValueListenableBuilder<int>(
      valueListenable: TimerTicker.instance.tick,
      builder: (context, _, _) => _buildChip(context, task),
    );
  }

  Widget _buildChip(BuildContext context, ProjectTask task) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: task.isTimerRunning
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.elevatedBackground(context),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: task.isTimerRunning
              ? AppColors.primary.withValues(alpha: 0.5)
              : AppColors.separator(context),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(
            FontAwesomeIcons.clock,
            size: 10,
            color: task.isTimerRunning
                ? AppColors.primary
                : CupertinoColors.systemGrey,
          ),
          const SizedBox(width: 4),
          Text(
            _formatDuration(_currentSeconds),
            style: TextStyle(
              fontFamily: AppText.family,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: task.isTimerRunning
                  ? AppColors.primary
                  : CupertinoColors.label.resolveFrom(context),
            ),
          ),
        ],
      ),
    );
  }
}
