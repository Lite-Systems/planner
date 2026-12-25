import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/models/project_task.dart';

void main() {
  final now = DateTime(2026, 12, 25, 0, 5); // Just after midnight.

  ProjectTask task(
    String id, {
    DateTime? start,
    DateTime? end,
    String type = 'bug',
    String status = 'toDo',
  }) => ProjectTask(
    id: id,
    projectId: 'p',
    name: 'Fix $id',
    details: '',
    attachments: const [],
    startDate: start ?? DateTime(2026, 12, 1),
    endDate: end,
    cost: 0,
    type: type,
    status: status,
  );

  test('due days change exactly at midnight', () {
    TaskGroup at(DateTime end) => taskGroupOf(task('t', end: end), now);
    expect(at(DateTime(2026, 12, 24, 23, 59)), TaskGroup.overdue);
    expect(at(DateTime(2026, 12, 25)), TaskGroup.today);
    expect(at(DateTime(2026, 12, 25, 23, 59)), TaskGroup.today);
    expect(at(DateTime(2026, 12, 26)), TaskGroup.upcoming);
  });

  test('tasks without an end date are never overdue', () {
    expect(taskGroupOf(task('old'), now), TaskGroup.noDueDate);
    expect(
      taskGroupOf(task('later', start: DateTime(2027, 1, 3)), now),
      TaskGroup.upcoming,
    );
  });

  test('meetings are due at their start time', () {
    ProjectTask meeting(DateTime start) =>
        task('m', start: start, end: DateTime(2027), type: 'meeting');
    expect(
      taskGroupOf(meeting(DateTime(2026, 12, 24, 10)), now),
      TaskGroup.overdue,
    );
    expect(
      taskGroupOf(meeting(DateTime(2026, 12, 25, 10)), now),
      TaskGroup.today,
    );
  });

  test('finished tasks are done, not overdue', () {
    final done = task('d', end: DateTime(2026, 1, 1), status: 'done');
    expect(taskGroupOf(done, now), TaskGroup.done);
    expect(isTaskOverdue(done, now), isFalse);
  });

  test('groups keep display order, skip empties and sort by due date', () {
    final groups = groupTasks([
      task('done', status: 'done'),
      task('c', end: DateTime(2027, 1, 9)),
      task('b', end: DateTime(2026, 12, 28)),
      task('a', end: DateTime(2026, 12, 20)),
    ], now);
    expect(groups.keys, [
      TaskGroup.overdue,
      TaskGroup.upcoming,
      TaskGroup.done,
    ]);
    expect(groups[TaskGroup.upcoming]!.map((t) => t.id), ['b', 'c']);
  });

  test('search covers task and project names', () {
    expect(taskMatchesQuery(task('login'), ' LOGIN ', 'Shop'), isTrue);
    expect(taskMatchesQuery(task('login'), 'shop', 'Shop'), isTrue);
    expect(taskMatchesQuery(task('login'), 'other', 'Shop'), isFalse);
  });
}
