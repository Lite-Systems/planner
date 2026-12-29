import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/project_colors.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';

/// A month of tasks in their projects' colours. Weeks start on Monday, like
/// the weekly report. The page lists the tasks of the chosen [day].
class TaskCalendar extends StatelessWidget {
  const TaskCalendar({
    super.key,
    required this.tasks,
    required this.day,
    required this.month,
    required this.onDay,
    required this.onMonth,
  });

  final List<ProjectTask> tasks;
  final DateTime day;

  /// The first day of the month shown.
  final DateTime month;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DateTime> onMonth;

  static const _line = 1.0;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final byDay = <DateTime, List<ProjectTask>>{};
    for (final MapEntry(value: items) in groupTasks(tasks, now).entries) {
      for (final task in items) {
        (byDay[taskCalendarDay(task)] ??= []).add(task);
      }
    }
    final colors = context.select<ProjectProvider, Map<String, int>>(
      (p) => {
        for (final project in p.projects)
          project.id: p.projectColor(project.id),
      },
    );
    final header = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              DateFormat.yMMMM(locale).format(month),
              key: const ValueKey('calendar-month'),
              style: AppText.cardTitle(context),
            ),
          ),
        ),
        if (day != today || !DateUtils.isSameMonth(month, today))
          CupertinoButton(
            key: const ValueKey('calendar-today'),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(44, 44),
            onPressed: () => onDay(today),
            child: Text(
              'today'.tr(),
              style: AppText.body(context).copyWith(
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        _monthButton(context, 'previousMonth', CupertinoIcons.back, -1),
        _monthButton(context, 'nextMonth', CupertinoIcons.forward, 1),
      ],
    );
    // Calendar arithmetic, not durations, so clock changes can't shift a day.
    DateTime cell(int index) =>
        DateTime(month.year, month.month, 2 - month.weekday + index);
    final weeks =
        ((month.weekday -
                    1 +
                    DateUtils.getDaysInMonth(month.year, month.month)) /
                7)
            .ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        header,
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final scaler = MediaQuery.textScalerOf(context);
            // Narrow days have room for dots, wider ones for names.
            final named = constraints.maxWidth / 7 >= scaler.scale(70);
            final height = named
                ? scaler.scale(90) + 20
                : scaler.scale(34) + 24;
            // The lines are the surface behind the days.
            return Container(
              padding: const EdgeInsets.all(_line),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.separator(context),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              // Again on top, where the round corners cut into the days.
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: AppColors.separator(context)),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Column(
                spacing: _line,
                children: [
                  ColoredBox(
                    color: AppColors.cardBackground(context),
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 8,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  DateFormat.E(locale).format(cell(i)),
                                  style: AppText.bodySecondary(context),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (var week = 0; week < weeks; week++)
                    SizedBox(
                      height: height,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: _line,
                        children: [
                          for (var i = week * 7; i < week * 7 + 7; i++)
                            Expanded(
                              child: cell(i).month != month.month
                                  ? ColoredBox(
                                      color: AppColors.cardBackground(context),
                                    )
                                  : _DayCell(
                                      key: ValueKey(
                                        'calendar-day-${cell(i).day}',
                                      ),
                                      day: cell(i),
                                      tasks: byDay[cell(i)] ?? const [],
                                      colors: colors,
                                      named: named,
                                      selected: cell(i) == day,
                                      isToday: cell(i) == today,
                                      now: now,
                                      onTap: () => onDay(cell(i)),
                                    ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _monthButton(
    BuildContext context,
    String label,
    IconData icon,
    int by,
  ) => CupertinoButton(
    key: ValueKey('calendar-$label'),
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: () => onMonth(DateTime(month.year, month.month + by)),
    child: Icon(
      icon,
      size: 18,
      color: AppColors.label.resolveFrom(context),
      semanticLabel: label.tr(),
    ),
  );
}

class _DayCell extends StatefulWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.tasks,
    required this.colors,
    required this.named,
    required this.selected,
    required this.isToday,
    required this.now,
    required this.onTap,
  });

  final DateTime day;
  final List<ProjectTask> tasks;

  /// The colour of each project, by id.
  final Map<String, int> colors;

  /// Shows the names of the first tasks, not just dots.
  final bool named;
  final bool selected;
  final bool isToday;
  final DateTime now;
  final VoidCallback onTap;

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> {
  bool _focused = false;

  Color _hue(ProjectTask task) =>
      ProjectColors.hue(context, widget.colors[task.projectId] ?? 0);

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final tasks = widget.tasks;
    final number = Container(
      constraints: BoxConstraints(
        minWidth: MediaQuery.textScalerOf(context).scale(26),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: widget.isToday ? AppColors.primary(context) : null,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        DateFormat.d(locale).format(widget.day),
        style: AppText.body(context).copyWith(
          fontSize: 14,
          height: 1.7,
          fontWeight: widget.isToday || widget.selected
              ? FontWeight.w600
              : FontWeight.w400,
          color: widget.isToday ? AppColors.onPrimary(context) : null,
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      label: [
        DateFormat.MMMMEEEEd(locale).format(widget.day),
        if (widget.isToday) 'today'.tr(),
        '${'tasksCount'.tr()}: ${tasks.length}',
      ].join(', '),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        borderRadius: BorderRadius.zero,
        // Its own ring would be hidden behind the days around it.
        focusColor: const Color(0x00000000),
        onFocusChange: (focused) => setState(() => _focused = focused),
        onPressed: widget.onTap,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          padding: EdgeInsets.all(widget.named ? 7 : 4),
          color: widget.selected
              ? AppColors.selected(context)
              : AppColors.backgroundColor(context),
          foregroundDecoration: _focused
              ? BoxDecoration(
                  border: Border.all(color: AppColors.live, width: 2),
                )
              : null,
          child: Column(
            crossAxisAlignment: widget.named
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              // As wide as the number, not as the day.
              FittedBox(fit: BoxFit.scaleDown, child: number),
              if (tasks.isNotEmpty) const SizedBox(height: 4),
              if (tasks.isNotEmpty)
                if (widget.named) ..._names(tasks) else _dots(tasks),
            ],
          ),
        ),
      ),
    );
  }

  static const _shown = 2;

  List<Widget> _names(List<ProjectTask> tasks) {
    final style = AppText.caption(context).copyWith(height: 1.35);
    return [
      for (final task in tasks.take(_shown))
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 3),
          padding: const EdgeInsetsDirectional.only(start: 5),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(width: 3, color: _hue(task)),
            ),
          ),
          child: Text(
            task.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(
              decoration: task.isDone ? TextDecoration.lineThrough : null,
              color: task.isDone
                  ? null
                  : isTaskOverdue(task, widget.now)
                  ? AppColors.danger(context)
                  : AppColors.label.resolveFrom(context),
            ),
          ),
        ),
      if (tasks.length > _shown)
        Text(
          '+${tasks.length - _shown}',
          textDirection: TextDirection.ltr,
          style: style,
        ),
    ];
  }

  Widget _dots(List<ProjectTask> tasks) => Flexible(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (final task in tasks.take(3))
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _hue(task),
              ),
            ),
          if (tasks.length > 3)
            Text(
              '+${tasks.length - 3}',
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.noScaling,
              style: AppText.micro(context),
            ),
        ],
      ),
    ),
  );
}
