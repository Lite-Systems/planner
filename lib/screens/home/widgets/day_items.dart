import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';

/// Muted text on the orange "now" card.
const _onPrimaryMuted = Color(0xFF4A2204);

String projectNameOf(BuildContext context, String projectId) =>
    context.select<ProjectProvider, String>(
      (p) => p.projects.where((x) => x.id == projectId).firstOrNull?.name ?? '',
    );

/// One stop on the day's line: the hour, a dot, then [child]. Large text moves
/// the hour above the child, where it has room.
class TimelineStop extends StatelessWidget {
  const TimelineStop({
    super.key,
    required this.time,
    required this.child,
    this.isNow = false,
    this.first = false,
    this.last = false,
  });

  final DateTime time;
  final Widget child;
  final bool isNow;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final hour = Text(
      DateFormat('HH:mm', 'en').format(time),
      textDirection: TextDirection.ltr,
      semanticsLabel: isNow
          ? '${'now'.tr()} ${DateFormat('HH:mm', 'en').format(time)}'
          : null,
      style: AppText.body(context).copyWith(
        fontWeight: FontWeight.w700,
        color: isNow ? AppColors.primaryText(context) : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    const axis = 28.0;
    final gutter = largeText ? 0.0 : 48.0;
    final dot = isNow ? 19.0 : 13.0;
    const dotCentre = 23.0;
    return Stack(
      children: [
        PositionedDirectional(
          start: gutter + axis / 2 - 1.5,
          top: first ? dotCentre : 0,
          bottom: last ? null : 0,
          height: last ? dotCentre : null,
          width: 3,
          child: ColoredBox(color: AppColors.separator(context)),
        ),
        PositionedDirectional(
          start: gutter + (axis - dot) / 2,
          top: dotCentre - dot / 2,
          width: dot,
          height: dot,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isNow
                  ? AppColors.primary
                  : AppColors.backgroundColor(context),
              border: isNow
                  ? null
                  : Border.all(
                      width: 3,
                      color: AppColors.secondaryLabel(context),
                    ),
            ),
          ),
        ),
        if (!largeText) PositionedDirectional(top: 13, child: hour),
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: gutter + axis + 6,
            bottom: 14,
          ),
          child: largeText
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: hour,
                      ),
                    ),
                    child,
                  ],
                )
              : child,
        ),
      ],
    );
  }
}

/// Marks the current time when there is nothing to work on beside it.
class NowLine extends StatelessWidget {
  const NowLine({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    key: ValueKey('now-line'),
    height: 46,
    child: Align(
      child: SizedBox(
        height: 3,
        width: double.infinity,
        child: ColoredBox(color: AppColors.primary),
      ),
    ),
  );
}

/// The running task with its timer, or the next task to start.
class NowCard extends StatelessWidget {
  const NowCard({super.key, required this.task, required this.onOpen});

  final ProjectTask task;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ProjectProvider>();
    final running = task.isTimerRunning;
    final muted = AppText.bodySecondary(
      context,
    ).copyWith(color: _onPrimaryMuted);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 8),
              minimumSize: const Size(44, 44),
              onPressed: onOpen,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (running ? 'workingOnNow' : 'nextUp').tr(),
                      style: muted,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      task.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.heading(
                        context,
                      ).copyWith(color: AppColors.onPrimary, height: 1.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      projectNameOf(context, task.projectId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
            if (running)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TaskElapsed(
                    task: task,
                    builder: (context, elapsed) => Text(
                      elapsed,
                      key: const ValueKey('now-timer'),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: AppText.family,
                        fontSize: 36,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TaskActionButton(
                  buttonKey: ValueKey('now-timer-${task.id}'),
                  icon: running
                      ? CupertinoIcons.pause_fill
                      : CupertinoIcons.play_fill,
                  label: (running ? 'pauseTimer' : 'startTimer').tr(),
                  background: AppColors.onPrimary,
                  foreground: CupertinoColors.white,
                  onTap: () =>
                      provider.toggleTaskTimer(task.id, task.projectId),
                ),
                TaskActionButton(
                  buttonKey: ValueKey('now-done-${task.id}'),
                  icon: CupertinoIcons.checkmark,
                  label: 'done'.tr(),
                  semanticLabel: 'markTaskDone'.tr(),
                  foreground: AppColors.onPrimary,
                  onTap: () => provider.setTaskStatus(task, 'done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Filled when it has a [background], outlined otherwise.
class TaskActionButton extends StatelessWidget {
  const TaskActionButton({
    super.key,
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.foreground,
    required this.onTap,
    this.semanticLabel,
    this.background,
  });

  final Key? buttonKey;
  final IconData icon;
  final String label;
  final String? semanticLabel;
  final Color foreground;
  final Color? background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: buttonKey,
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: background ?? foreground, width: 1.5),
      ),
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
              ).copyWith(fontWeight: FontWeight.w700, color: foreground),
            ),
          ),
        ],
      ),
    ),
  );
}

class MeetingCard extends StatelessWidget {
  const MeetingCard({
    super.key,
    required this.task,
    required this.selected,
    required this.onOpen,
  });

  final ProjectTask task;
  final bool selected;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 46),
    onPressed: onOpen,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          width: 1.5,
          color: selected
              ? AppColors.primaryText(context)
              : AppColors.cardBackground(context),
        ),
      ),
      child: _TaskText(task: task),
    ),
  );
}

/// A task without an hour: one tap finishes or reopens it, the rest of the row
/// opens its details.
class DayTaskRow extends StatelessWidget {
  const DayTaskRow({
    super.key,
    required this.task,
    required this.selected,
    required this.onOpen,
    this.showDueDate = false,
  });

  final ProjectTask task;
  final bool selected;
  final bool showDueDate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final done = task.isDone;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? AppColors.cardBackground(context) : null,
        borderRadius: selected ? BorderRadius.circular(AppRadius.md) : null,
        border: selected
            ? null
            : Border(bottom: BorderSide(color: AppColors.separator(context))),
      ),
      child: Row(
        children: [
          CupertinoButton(
            key: ValueKey('toggle-${task.id}'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 52),
            onPressed: () => context.read<ProjectProvider>().setTaskStatus(
              task,
              done ? 'toDo' : 'done',
            ),
            child: Icon(
              done
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              size: 25,
              color: done
                  ? AppColors.success
                  : AppColors.secondaryLabel(context),
              semanticLabel: (done ? 'reopenTask' : 'markTaskDone').tr(),
            ),
          ),
          Expanded(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: const Size(44, 56),
              onPressed: onOpen,
              child: Row(
                children: [
                  Expanded(
                    child: _TaskText(task: task, showDueDate: showDueDate),
                  ),
                  const SizedBox(width: 8),
                  const CupertinoListTileChevron(),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskText extends StatelessWidget {
  const _TaskText({required this.task, this.showDueDate = false});

  final ProjectTask task;
  final bool showDueDate;

  @override
  Widget build(BuildContext context) {
    final small = AppText.bodySecondary(context);
    final due = showDueDate ? taskDueDate(task) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          task.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.body(context).copyWith(
            fontWeight: FontWeight.w700,
            height: 1.35,
            decoration: task.isDone ? TextDecoration.lineThrough : null,
            color: task.isDone ? AppColors.secondaryLabel(context) : null,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 12,
          children: [
            Text(
              projectNameOf(context, task.projectId),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
            if (due != null)
              Text(
                DateFormat.MMMd(context.locale.toString()).format(due),
                style: small.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppText.amount(context, AppColors.danger).color,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
