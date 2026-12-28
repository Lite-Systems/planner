import '../../models/project_task.dart';
import 'task_grouping.dart';

/// What the user should know at the start of a day.
class MorningBrief {
  const MorningBrief({
    this.overdue = const [],
    this.meetings = const [],
    this.dueToday = const [],
    this.runningTimers = const [],
    this.awaitingPayment = const [],
  });

  final List<ProjectTask> overdue;

  /// Today's unfinished meetings, earliest first.
  final List<ProjectTask> meetings;
  final List<ProjectTask> dueToday;
  final List<ProjectTask> runningTimers;

  /// Finished, priced tasks that are not marked paid.
  final List<ProjectTask> awaitingPayment;

  /// Tasks that need attention today, most urgent first.
  List<ProjectTask> get agenda => [...overdue, ...meetings, ...dueToday];

  bool get isEmpty =>
      agenda.isEmpty && runningTimers.isEmpty && awaitingPayment.isEmpty;
}

/// The brief for the day of [now]. Pass a future [now] to prepare that day's
/// brief from what is known today.
MorningBrief buildMorningBrief({
  required Iterable<ProjectTask> tasks,
  required DateTime now,
}) {
  final active = tasks.where((task) => !task.isArchived).toList();
  final groups = groupTasks(active, now);
  final today = groups[TaskGroup.today] ?? const <ProjectTask>[];
  return MorningBrief(
    overdue: groups[TaskGroup.overdue] ?? const [],
    meetings: today.where((task) => task.type == 'meeting').toList(),
    dueToday: today.where((task) => task.type != 'meeting').toList(),
    runningTimers: active.where((task) => task.isTimerRunning).toList(),
    awaitingPayment: active
        .where((task) => task.isDone && !task.isPaid && task.cost > 0)
        .toList(),
  );
}

/// The next delivery on each chosen weekday (`DateTime.monday`..`sunday`),
/// soonest first. [minutes] counts from local midnight.
List<DateTime> nextBriefTimes({
  required DateTime now,
  required Set<int> days,
  required int minutes,
}) {
  final times = <DateTime>[];
  final seen = <int>{};
  // Today's weekday comes round again on day 7 when its time has passed.
  for (var offset = 0; offset <= 7; offset++) {
    // Calendar arithmetic, not Duration, so clock changes keep the wall time.
    final time = DateTime(
      now.year,
      now.month,
      now.day + offset,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!days.contains(time.weekday) || !time.isAfter(now)) continue;
    if (seen.add(time.weekday)) times.add(time);
  }
  return times;
}
