import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/day_plan.dart';
import 'package:planner/models/project_task.dart';

// A Wednesday.
final _now = DateTime(2026, 10, 21, 13, 20);

ProjectTask _task(
  String name, {
  DateTime? start,
  DateTime? end,
  String type = 'newFeature',
  String status = 'toDo',
  bool done = false,
  bool archived = false,
  DateTime? runningSince,
  DateTime? stopped,
}) => ProjectTask(
  id: name,
  projectId: 'p',
  name: name,
  details: '',
  attachments: [],
  startDate: start ?? DateTime(2026, 10, 1, 9),
  endDate: end,
  type: type,
  cost: 0,
  status: status,
  isCompleted: done,
  isArchived: archived,
  isTimerRunning: runningSince != null,
  lastStartTime: runningSince,
  timerEndAt: stopped,
);

DayPlan _plan(List<ProjectTask> tasks, {DateTime? day, DateTime? now}) =>
    buildDayPlan(tasks: tasks, day: day ?? now ?? _now, now: now ?? _now);

List<String> _names(List<ProjectTask> tasks) => [for (final t in tasks) t.name];

void main() {
  test('sorts today into meetings, overdue, open and finished work', () {
    final plan = _plan([
      _task('late', end: DateTime(2026, 10, 19)),
      _task('later', end: DateTime(2026, 10, 20)),
      _task('due', end: DateTime(2026, 10, 21)),
      _task('undated idle'),
      _task('undated active', status: 'inProgress'),
      _task('paused today', stopped: DateTime(2026, 10, 21, 8)),
      _task('paused before', stopped: DateTime(2026, 10, 20, 8)),
      _task('tomorrow', end: DateTime(2026, 10, 22)),
      _task('hidden', end: DateTime(2026, 10, 21), archived: true),
      _task('late call', type: 'meeting', start: DateTime(2026, 10, 21, 16)),
      _task('call', type: 'meeting', start: DateTime(2026, 10, 21, 10)),
      _task('old call', type: 'meeting', start: DateTime(2026, 10, 18, 10)),
      _task('due and done', end: DateTime(2026, 10, 21), done: true),
      _task('done today', done: true, stopped: DateTime(2026, 10, 21, 12)),
      _task('done before', done: true, stopped: DateTime(2026, 10, 20)),
    ]);
    expect(plan.isToday, isTrue);
    expect(plan.next!.name, 'late', reason: 'Skips the older meeting.');
    expect(_names(plan.now), ['late']);
    expect(_names(plan.overdue), ['later']);
    expect(_names(plan.meetings), ['call', 'late call']);
    expect(_names(plan.tasks), hasLength(3));
    expect(plan.tasks.first.name, 'due');
    expect(_names(plan.tasks), containsAll(['undated active', 'paused today']));
    expect(_names(plan.finished), ['done today', 'due and done']);
  });

  test('past meetings never sit in overdue', () {
    final plan = _plan([
      _task('old call', type: 'meeting', start: DateTime(2026, 10, 18, 10)),
      _task('late', end: DateTime(2026, 10, 19)),
    ]);
    expect(plan.next!.name, 'late');
    expect(plan.overdue, isEmpty);
    expect(plan.meetings, isEmpty);
  });

  test('running timers replace the suggestion and appear once', () {
    final plan = _plan([
      _task('late', end: DateTime(2026, 10, 19)),
      _task('first', runningSince: DateTime(2026, 10, 21, 9)),
      _task(
        'second',
        end: DateTime(2026, 10, 20),
        runningSince: DateTime(2026, 10, 21, 11),
      ),
      _task(
        'call',
        type: 'meeting',
        start: DateTime(2026, 10, 21, 13),
        runningSince: DateTime(2026, 10, 21, 13),
      ),
    ]);
    expect(plan.next, isNull);
    expect(_names(plan.now), ['call', 'second', 'first']);
    expect(_names(plan.overdue), ['late']);
    expect(plan.meetings, isEmpty);
  });

  test('suggests due work when nothing is overdue, and never a meeting', () {
    final due = _task('due', end: DateTime(2026, 10, 21, 18));
    final call = _task(
      'call',
      type: 'meeting',
      start: DateTime(2026, 10, 21, 10),
    );
    expect(_plan([call, due]).next, same(due));
    expect(_plan([call, due]).tasks, isEmpty);
    expect(_plan([call]).next, isNull);
    expect(_plan([call]).now, isEmpty);
    expect(_plan([]).isEmpty, isTrue);
    expect(_plan([_task('undated')]).isEmpty, isTrue);
  });

  test('other days show only what belongs to them', () {
    final tasks = [
      _task('late', end: DateTime(2026, 10, 19)),
      _task('running', runningSince: DateTime(2026, 10, 21, 9)),
      _task('active', status: 'inProgress'),
      _task('friday', end: DateTime(2026, 10, 23)),
      _task('friday call', type: 'meeting', start: DateTime(2026, 10, 23, 9)),
    ];
    final friday = _plan(tasks, day: DateTime(2026, 10, 23, 17));
    expect(friday.isToday, isFalse);
    expect(friday.day, DateTime(2026, 10, 23));
    expect(friday.now, isEmpty);
    expect(friday.overdue, isEmpty);
    expect(_names(friday.tasks), ['friday']);
    expect(_names(friday.meetings), ['friday call']);
    // A past day keeps its unfinished work without repeating the overdue list.
    final monday = _plan(tasks, day: DateTime(2026, 10, 19));
    expect(_names(monday.tasks), ['late']);
    expect(monday.overdue, isEmpty);
  });

  test('midnight moves due work to overdue', () {
    final tasks = [
      _task('due', end: DateTime(2026, 10, 21)),
      _task('due too', end: DateTime(2026, 10, 21)),
    ];
    final before = _plan(tasks, now: DateTime(2026, 10, 21, 23, 59));
    expect(before.overdue, isEmpty);
    expect(before.tasks, hasLength(1));
    final after = _plan(tasks, now: DateTime(2026, 10, 22));
    expect(after.overdue, hasLength(1));
    expect(after.tasks, isEmpty);
  });

  test('the task paused last today stays in front', () {
    ProjectTask worked(String name, {DateTime? end, required DateTime at}) =>
        _task(name, end: end, stopped: at).copyWith(timeSpentInSeconds: 900);
    final late = _task('late', end: DateTime(2026, 10, 19));
    final morning = worked(
      'morning',
      end: DateTime(2026, 10, 20),
      at: DateTime(2026, 10, 21, 9),
    );
    final noon = worked('noon', at: DateTime(2026, 10, 21, 12));
    final plan = _plan([late, morning, noon]);
    expect(plan.next, same(noon));
    expect(_names(plan.overdue), ['late', 'morning']);
    expect(plan.tasks, isEmpty);
    expect(_plan([late, morning]).next, same(morning));

    // Yesterday's break does not hold the place.
    final yesterday = worked(
      'yesterday',
      end: DateTime(2026, 10, 21),
      at: DateTime(2026, 10, 20, 17),
    );
    expect(_plan([late, yesterday]).next, same(late));
  });

  test('plans are equal only while they hold the same tasks', () {
    final tasks = [
      _task('due', end: DateTime(2026, 10, 21)),
      _task('due too', end: DateTime(2026, 10, 21)),
    ];
    expect(_plan(tasks), _plan(tasks));
    expect(_plan(tasks).hashCode, _plan(tasks).hashCode);
    final changed = [tasks.first, tasks.last.copyWith(name: 'renamed')];
    expect(_plan(changed), isNot(_plan(tasks)));
  });

  test('tasks due on the same day keep their order', () {
    final tasks = [
      for (var i = 0; i < 60; i++) _task('$i', end: DateTime(2026, 10, 21)),
    ];
    final plan = _plan(tasks);
    expect(_names([plan.next!, ...plan.tasks]), [
      for (var i = 0; i < 60; i++) '$i',
    ]);
  });

  test('weeks start on Monday and mark days with open work', () {
    expect(weekStartOf(_now), DateTime(2026, 10, 19));
    expect(weekStartOf(DateTime(2026, 10, 25)), DateTime(2026, 10, 19));
    expect(weekStartOf(DateTime(2026, 10, 19)), DateTime(2026, 10, 19));
    expect(addDays(DateTime(2026, 12, 31), 1), DateTime(2027));
    int colorOf(String project) => project == 'blue' ? 3 : 1;
    final bits = openWorkInWeek(
      [
        _task('monday, too', end: DateTime(2026, 10, 19)),
        _task(
          'monday, other project',
          end: DateTime(2026, 10, 19),
        ).copyWith(projectId: 'blue'),
        _task('monday', end: DateTime(2026, 10, 19, 23)),
        _task('sunday', type: 'meeting', start: DateTime(2026, 10, 25, 9)),
        _task('done', end: DateTime(2026, 10, 20), done: true),
        _task('archived', end: DateTime(2026, 10, 21), archived: true),
        _task('undated', start: DateTime(2026, 10, 22)),
        _task(
          'active today',
          status: 'inProgress',
          start: DateTime(2026, 9, 1),
        ),
        _task('next week', end: DateTime(2026, 10, 26)),
      ],
      DateTime(2026, 10, 19),
      colorOf: colorOf,
      now: _now,
    );
    int dot(int day, int color) => 1 << (day * weekColorBits + color);
    expect(bits, dot(0, 1) | dot(0, 3) | dot(2, 1) | dot(6, 1));
  });

  test('a dot never marks a day that opens without open work', () {
    final tasks = [
      _task('paused monday', stopped: DateTime(2026, 10, 19, 15)),
      _task('paused today', stopped: DateTime(2026, 10, 21, 9)),
      _task('due friday', end: DateTime(2026, 10, 23)),
    ];
    final monday = DateTime(2026, 10, 19);
    final bits = openWorkInWeek(tasks, monday, colorOf: (_) => 0, now: _now);
    for (var i = 0; i < 7; i++) {
      final plan = buildDayPlan(
        tasks: tasks,
        day: addDays(monday, i),
        now: _now,
      );
      final dots = bits >> (i * weekColorBits) & (1 << weekColorBits) - 1;
      expect(dots != 0, !plan.isEmpty, reason: 'day $i');
    }
  });
}
