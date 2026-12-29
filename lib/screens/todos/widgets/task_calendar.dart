import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/project_task.dart';

/// Month view of the To-Do module. Weeks start on Monday, like the weekly
/// report; tapping a day lists its tasks.
class TaskCalendar extends StatefulWidget {
  const TaskCalendar({
    super.key,
    required this.tasks,
    required this.query,
    required this.taskBuilder,
  });

  final List<ProjectTask> tasks;
  final String query;
  final Widget Function(ProjectTask task) taskBuilder;

  @override
  State<TaskCalendar> createState() => _TaskCalendarState();
}

class _TaskCalendarState extends State<TaskCalendar> {
  static const _sideBySideWidth = 800.0;

  late DateTime _day;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _select(DateUtils.dateOnly(DateTime.now()));
    if (widget.query.isNotEmpty) _showNearestMatch();
  }

  @override
  void didUpdateWidget(TaskCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query && widget.query.isNotEmpty) {
      _showNearestMatch();
    }
  }

  void _select(DateTime day) {
    _day = day;
    _month = DateTime(day.year, day.month);
  }

  /// A search result in another month would otherwise look like no result.
  void _showNearestMatch() {
    final days = widget.tasks.map(taskCalendarDay).toList();
    if (days.isEmpty || days.contains(_day)) return;
    Duration distance(DateTime d) => d.difference(_day).abs();
    _select(days.reduce((a, b) => distance(b) < distance(a) ? b : a));
  }

  void _moveMonth(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final byDay = <DateTime, List<ProjectTask>>{};
    for (final task in widget.tasks) {
      (byDay[taskCalendarDay(task)] ??= []).add(task);
    }
    final selected = groupTasks(
      byDay[_day] ?? const [],
      DateTime.now(),
    ).values.expand((items) => items).toList();
    final month = _monthCard(context, byDay);

    // Measured here because the details pane may take part of the page.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _sideBySideWidth) {
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [month, ..._dayTasks(context, selected)],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 24),
                child: month,
              ),
            ),
            Expanded(
              flex: 4,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: _dayTasks(context, selected),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _dayTasks(BuildContext context, List<ProjectTask> tasks) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Text(
        DateFormat.yMMMMEEEEd(context.locale.toString()).format(_day),
        style: AppText.cardTitle(context),
      ),
    ),
    if (tasks.isEmpty)
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Text('noTasksOnDay'.tr(), style: AppText.bodySecondary(context)),
      )
    else
      ...tasks.map(widget.taskBuilder),
  ];

  Widget _monthCard(
    BuildContext context,
    Map<DateTime, List<ProjectTask>> byDay,
  ) {
    final locale = context.locale.toString();
    final today = DateUtils.dateOnly(DateTime.now());
    // Calendar arithmetic, not durations, so clock changes can't shift a day.
    DateTime cell(int index) =>
        DateTime(_month.year, _month.month, 2 - _month.weekday + index);
    final cells =
        _month.weekday -
        1 +
        DateUtils.getDaysInMonth(_month.year, _month.month);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: AppCard.container(context),
      child: Column(
        children: [
          Row(
            children: [
              _monthButton('previousMonth', CupertinoIcons.back, -1),
              Expanded(
                child: Text(
                  DateFormat.yMMMM(locale).format(_month),
                  key: const ValueKey('calendar-month'),
                  textAlign: TextAlign.center,
                  style: AppText.cardTitle(context),
                ),
              ),
              if (_day != today || !DateUtils.isSameMonth(_month, today))
                CupertinoButton(
                  key: const ValueKey('calendar-today'),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 44),
                  onPressed: () => setState(() => _select(today)),
                  child: Text(
                    'today'.tr(),
                    style: AppText.bodySecondary(context).copyWith(
                      color: AppColors.primaryText(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              _monthButton('nextMonth', CupertinoIcons.forward, 1),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 6,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        DateFormat.E(locale).format(cell(i)),
                        style: AppText.caption(context),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (var week = 0; week < (cells / 7).ceil(); week++)
            Row(
              children: [
                for (var i = week * 7; i < week * 7 + 7; i++)
                  Expanded(
                    child: cell(i).month != _month.month
                        ? const SizedBox.shrink()
                        : _DayCell(
                            key: ValueKey('calendar-day-${cell(i).day}'),
                            day: cell(i),
                            tasks: byDay[cell(i)] ?? const [],
                            selected: cell(i) == _day,
                            isToday: cell(i) == today,
                            onTap: () => setState(() => _day = cell(i)),
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _monthButton(String label, IconData icon, int by) => CupertinoButton(
    key: ValueKey('calendar-$label'),
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: () => _moveMonth(by),
    child: Icon(icon, size: 20, semanticLabel: label.tr()),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.tasks,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final List<ProjectTask> tasks;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final now = DateTime.now();
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${DateFormat.MMMMd(locale).format(day)}, '
          '${'tasksCount'.tr()}: ${tasks.length}',
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 52,
            margin: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.16)
                  : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected || isToday
                    ? AppColors.primary
                    : CupertinoColors.transparent,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat.d(locale).format(day),
                    style: AppText.body(context).copyWith(
                      fontWeight: isToday || selected
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 12,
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
                              color: isTaskOverdue(task, now)
                                  ? AppColors.danger
                                  : taskStatusColor(taskStatusKey(task)),
                            ),
                          ),
                        if (tasks.length > 3)
                          Text(
                            '+${tasks.length - 3}',
                            textScaler: TextScaler.noScaling,
                            style: AppText.micro(context),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
