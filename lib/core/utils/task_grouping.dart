import 'package:flutter/material.dart' show DateUtils;

import '../../models/project_task.dart';

/// To-Do sections, in display order.
enum TaskGroup { overdue, today, upcoming, noDueDate, done }

/// The day a task is due: meetings happen at their start, other tasks are due
/// only when the user set an end date.
DateTime? taskDueDate(ProjectTask task) =>
    task.type == 'meeting' ? task.startDate : task.endDate;

/// The day a task sits on in the calendar; undated tasks use their start.
DateTime taskCalendarDay(ProjectTask task) =>
    DateUtils.dateOnly(taskDueDate(task) ?? task.startDate);

/// One of `toDo`, `inProgress` or `done`, also for the legacy status values.
String taskStatusKey(ProjectTask task) {
  if (task.isDone) return 'done';
  return task.status == 'inProgress' ? 'inProgress' : 'toDo';
}

bool isTaskOverdue(ProjectTask task, DateTime now) =>
    taskGroupOf(task, now) == TaskGroup.overdue;

TaskGroup taskGroupOf(ProjectTask task, DateTime now) {
  if (task.isDone) return TaskGroup.done;
  final today = DateUtils.dateOnly(now);
  final due = taskDueDate(task);
  if (due == null) {
    return DateUtils.dateOnly(task.startDate).isAfter(today)
        ? TaskGroup.upcoming
        : TaskGroup.noDueDate;
  }
  final day = DateUtils.dateOnly(due);
  if (day.isBefore(today)) return TaskGroup.overdue;
  return day == today ? TaskGroup.today : TaskGroup.upcoming;
}

/// Splits [tasks] into non-empty groups in [TaskGroup] order. Dated groups list
/// the nearest date first; undated and finished tasks list the latest first.
Map<TaskGroup, List<ProjectTask>> groupTasks(
  Iterable<ProjectTask> tasks,
  DateTime now,
) {
  final groups = {for (final group in TaskGroup.values) group: <ProjectTask>[]};
  for (final task in tasks) {
    groups[taskGroupOf(task, now)]!.add(task);
  }
  groups.removeWhere((_, items) => items.isEmpty);
  groups.forEach((group, items) {
    DateTime key(ProjectTask t) => switch (group) {
      TaskGroup.noDueDate => t.startDate,
      TaskGroup.done => t.timerEndAt ?? t.endDate ?? t.startDate,
      _ => taskDueDate(t) ?? t.startDate,
    };
    final latestFirst = group == TaskGroup.noDueDate || group == TaskGroup.done;
    items.sort(
      (a, b) =>
          latestFirst ? key(b).compareTo(key(a)) : key(a).compareTo(key(b)),
    );
  });
  return groups;
}

/// Case-insensitive search over the task and its project's name.
bool taskMatchesQuery(ProjectTask task, String query, String projectName) {
  final needle = query.trim().toLowerCase();
  return needle.isEmpty ||
      task.name.toLowerCase().contains(needle) ||
      projectName.toLowerCase().contains(needle);
}
