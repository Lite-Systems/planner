import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;

import '../../models/project_task.dart';
import 'task_grouping.dart';

/// Everything the Today page shows for one day. Two plans are equal when they
/// hold the same task objects, so the page can skip unrelated changes.
@immutable
class DayPlan {
  const DayPlan({
    required this.day,
    required this.isToday,
    this.running = const [],
    this.next,
    this.meetings = const [],
    this.overdue = const [],
    this.tasks = const [],
    this.finished = const [],
  });

  final DateTime day;
  final bool isToday;

  /// Tasks whose timer is running, latest first. Today only.
  final List<ProjectTask> running;

  /// What to start next while no timer runs. Today only.
  final ProjectTask? next;

  /// The day's meetings by start time, finished ones included.
  final List<ProjectTask> meetings;

  /// Open work from earlier days, oldest first. Today only.
  final List<ProjectTask> overdue;

  /// Open work for the day that has no hour.
  final List<ProjectTask> tasks;

  /// Tasks that were due this day or finished on it.
  final List<ProjectTask> finished;

  /// What the meter shows first, then the other running tasks.
  List<ProjectTask> get now => next == null ? running : [next!];

  bool get isEmpty =>
      now.isEmpty &&
      meetings.isEmpty &&
      overdue.isEmpty &&
      tasks.isEmpty &&
      finished.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is DayPlan &&
      other.day == day &&
      other.isToday == isToday &&
      identical(other.next, next) &&
      listEquals(other.running, running) &&
      listEquals(other.meetings, meetings) &&
      listEquals(other.overdue, overdue) &&
      listEquals(other.tasks, tasks) &&
      listEquals(other.finished, finished);

  @override
  int get hashCode =>
      Object.hash(day, isToday, next, meetings.length, tasks.length);
}

/// Plans [day] as seen at [now]. Each open task appears in one place only.
DayPlan buildDayPlan({
  required Iterable<ProjectTask> tasks,
  required DateTime day,
  required DateTime now,
}) {
  final date = DateUtils.dateOnly(day);
  final isToday = DateUtils.isSameDay(date, now);
  // This runs for every task on each change: comparing instants is far cheaper
  // than reading calendar fields.
  final nextDay = addDays(date, 1);
  bool onDay(DateTime? time) =>
      time != null && !time.isBefore(date) && time.isBefore(nextDay);

  final meetings = <ProjectTask>[];
  final overdue = <ProjectTask>[];
  final open = <ProjectTask>[];
  final finished = <ProjectTask>[];
  final running = <ProjectTask>[];
  for (final task in tasks) {
    if (task.isArchived) continue;
    final due = taskDueDate(task);
    if (isToday && task.isTimerRunning && !task.isDone) {
      running.add(task);
    } else if (task.type == 'meeting' && onDay(due)) {
      meetings.add(task);
    } else if (task.isDone) {
      if (onDay(due) || onDay(task.timerEndAt)) finished.add(task);
    } else if (isToday &&
        task.type != 'meeting' &&
        due != null &&
        due.isBefore(date)) {
      overdue.add(task);
    } else if (onDay(due) ||
        (isToday &&
            due == null &&
            // Undated work belongs to today once it is in progress, or when
            // its timer was paused today, so pausing never hides a task.
            (task.status == 'inProgress' || onDay(task.timerEndAt)))) {
      open.add(task);
    }
  }

  // Merge sort keeps equal dates in place, so rows never swap on a change.
  mergeSort(meetings, compare: (a, b) => a.startDate.compareTo(b.startDate));
  mergeSort(
    overdue,
    compare: (a, b) => taskDueDate(a)!.compareTo(taskDueDate(b)!),
  );
  // Due work first; undated work in progress follows, latest first.
  mergeSort(
    open,
    compare: (a, b) {
      if ((a.endDate == null) != (b.endDate == null)) {
        return a.endDate == null ? 1 : -1;
      }
      return a.endDate == null
          ? b.startDate.compareTo(a.startDate)
          : a.endDate!.compareTo(b.endDate!);
    },
  );
  DateTime finishedAt(ProjectTask task) => task.timerEndAt ?? task.startDate;
  mergeSort(
    finished,
    compare: (a, b) => finishedAt(b).compareTo(finishedAt(a)),
  );
  DateTime startedAt(ProjectTask task) => task.lastStartTime ?? task.startDate;
  mergeSort(running, compare: (a, b) => startedAt(b).compareTo(startedAt(a)));

  ProjectTask? next;
  if (isToday && running.isEmpty) {
    // Work paused today stays in front: a break should not swap the task.
    for (final task in overdue.followedBy(open)) {
      if (task.timeSpentInSeconds > 0 &&
          onDay(task.timerEndAt) &&
          (next == null || task.timerEndAt!.isAfter(next.timerEndAt!))) {
        next = task;
      }
    }
    next ??= overdue.firstOrNull ?? open.firstOrNull;
    overdue.remove(next);
    open.remove(next);
  }

  return DayPlan(
    day: date,
    isToday: isToday,
    running: running,
    next: next,
    meetings: meetings,
    overdue: overdue,
    tasks: open,
    finished: finished,
  );
}

/// The Monday that starts the week of [day].
DateTime weekStartOf(DateTime day) =>
    DateTime(day.year, day.month, day.day + 1 - day.weekday);

/// Calendar arithmetic, so days stay correct when the clocks change.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Bits that [openWorkInWeek] uses for each day: one for each project colour.
const weekColorBits = 4;

/// The project colours with open work on each of the seven days from
/// [weekStart], [weekColorBits] for each day. A single number, so the page can
/// tell cheaply whether anything changed.
int openWorkInWeek(
  Iterable<ProjectTask> tasks,
  DateTime weekStart, {
  required int Function(String projectId) colorOf,
  DateTime? now,
}) {
  final starts = [for (var i = 0; i <= 7; i++) addDays(weekStart, i)];
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  var days = 0;
  for (final task in tasks) {
    if (task.isDone || task.isArchived) continue;
    final due = taskDueDate(task);
    DateTime? onCalendar;
    if (due != null) {
      onCalendar = DateUtils.dateOnly(due);
    } else if (task.status == 'inProgress' ||
        DateUtils.isSameDay(task.timerEndAt, today)) {
      // As in [buildDayPlan]: undated work only ever shows on today, so an
      // older pause must not mark a day that opens empty.
      onCalendar = today;
    }
    if (onCalendar == null ||
        onCalendar.isBefore(starts.first) ||
        !onCalendar.isBefore(starts[7])) {
      continue;
    }
    var day = 0;
    while (!onCalendar.isBefore(starts[day + 1])) {
      day++;
    }
    days |= 1 << (day * weekColorBits + colorOf(task.projectId));
  }
  return days;
}
