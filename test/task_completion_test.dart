import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_member.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseHelper.instance;
  late Directory root;
  late ProjectProvider provider;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    root = await Directory.systemTemp.createTemp('planner_completion_');
    await db.close();
    await databaseFactory.setDatabasesPath(root.path);
    await db.insertProject(Project(id: 'p', name: 'P', description: ''));
    provider = ProjectProvider();
    await provider.loadData();
  });
  tearDown(() async {
    provider.dispose();
    await db.close();
    await root.delete(recursive: true);
  });

  ProjectTask task({
    String id = 't',
    bool paid = false,
    double hourlyRate = 0,
    bool running = false,
    DateTime? timerEndAt,
    List<String> assignees = const [],
  }) => ProjectTask(
    id: id,
    projectId: 'p',
    name: 'Landing page',
    details: '',
    attachments: const [],
    startDate: DateTime(2026, 1, 1),
    cost: 200,
    currency: 'USD',
    isPaid: paid,
    hourlyRate: hourlyRate,
    timeSpentInSeconds: 3725,
    isTimerRunning: running,
    lastStartTime: running
        ? DateTime.now().subtract(const Duration(hours: 1))
        : null,
    timerEndAt: timerEndAt,
    assigneeIds: assignees,
  );
  ProjectTask stored() => provider.getTasks('p').single;

  test('editing a paid task updates its income and reloads finances', () async {
    await provider.addTask(task(paid: true));
    var reloads = 0;
    provider.onFinancialDataChanged = () async => reloads++;

    await provider.updateTask(
      stored().copyWith(cost: 350, currency: 'EGP', name: 'New name'),
    );
    final income = (await db.getIncomeByTaskId('t'))!;
    expect(income.amount, 350);
    expect(income.currency, 'EGP');
    expect(income.title, 'New name');
    expect(reloads, 1);

    await provider.updateTask(stored().copyWith(details: 'Only a note'));
    expect(reloads, 1);
  });

  test('marking a task paid creates exactly one income', () async {
    await provider.addTask(task());
    var reloads = 0;
    provider.onFinancialDataChanged = () async => reloads++;

    await provider.markTaskPaid('t', 'p', 'w1');
    await provider.markTaskPaid('t', 'p', 'w2');
    await provider.markTaskPaid('missing', 'p', 'w1');

    final income = (await db.getIncomes()).single;
    expect(income.taskId, 't');
    expect(income.amount, 200);
    expect(income.currency, 'USD');
    expect(income.paymentMethodId, 'w1');
    expect(stored().isPaid, isTrue);
    expect(reloads, 1);
  });

  test('paying for old work does not make it look finished today', () async {
    // Saved as done, so no finish time was ever recorded.
    await provider.addTask(task().copyWith(status: 'done', isCompleted: true));
    await provider.markTaskPaid('t', 'p', 'w1');
    expect(stored().isPaid, isTrue);
    expect(stored().timerEndAt, isNull);
    expect((await db.getTasks('p')).single.timerEndAt, isNull);
  });

  test('manual income edits survive unrelated task edits', () async {
    await provider.addTask(task(paid: true));
    final income = (await db.getIncomeByTaskId('t'))!;
    await db.updateIncome(
      Income.fromMap({
        ...income.toMap(),
        'amount': 180.0,
        'title': 'After fees',
      }),
    );
    await provider.updateTask(stored().copyWith(paymentMethodId: 'cash'));
    final after = (await db.getIncomeByTaskId('t'))!;
    expect(after.amount, 180);
    expect(after.title, 'After fees');
    expect(after.paymentMethodId, 'cash');
  });

  test(
    'completing a task stops its timer and keeps the elapsed time',
    () async {
      await provider.addTask(task(running: true, hourlyRate: 10));
      await provider.updateTask(
        stored().copyWith(status: 'done', isCompleted: true),
      );
      expect(stored().isTimerRunning, isFalse);
      expect(stored().timeSpentInSeconds, closeTo(3725 + 3600, 5));
      expect(stored().cost, closeTo(20.35, 0.05));
      expect((await db.getTasks('p')).single.isTimerRunning, isFalse);
    },
  );

  test('stopping a timer never reprices a paid task', () async {
    await provider.addTask(task(running: true, hourlyRate: 10, paid: true));
    await provider.toggleTaskTimer('t', 'p');
    expect(stored().isTimerRunning, isFalse);
    expect(stored().cost, 200);
    expect((await db.getIncomeByTaskId('t'))!.amount, 200);
  });

  test(
    'completion replaces an old pause time but later edits do not',
    () async {
      final paused = DateTime(2026, 1, 5);
      await provider.addTask(task(timerEndAt: paused));
      await provider.updateTask(
        stored().copyWith(status: 'done', isCompleted: true),
      );
      final finished = stored().timerEndAt!;
      expect(finished.isAfter(paused), isTrue);
      await provider.updateTask(stored().copyWith(details: 'Edited'));
      expect(stored().timerEndAt, finished);
    },
  );

  test('recorded seconds survive unless hours or minutes change', () {
    expect(task().recordedSecondsFor(1, 2), 3725);
    expect(task().recordedSecondsFor(1, 3), 3780);
    expect(task().recordedSecondsFor(0, 0), 0);
  });

  test('assignees load for more tasks than one SQL statement allows', () async {
    await db.insertProjectMember(
      ProjectMember(id: 'm', projectId: 'p', name: 'Mona', color: 0),
    );
    final raw = await db.database;
    final batch = raw.batch();
    for (var i = 0; i < 1201; i++) {
      batch.insert('tasks', task(id: '$i').toMap());
      batch.insert('task_assignees', {'taskId': '$i', 'memberId': 'm'});
    }
    await batch.commit(noResult: true);
    final tasks = await db.getAllTasks();
    expect(tasks, hasLength(1201));
    expect(tasks.every((t) => t.assigneeIds.single == 'm'), isTrue);
  });

  test('undo puts a finished task back and its timer runs on', () async {
    await provider.addTask(task(running: true, hourlyRate: 10));
    final before = stored();
    await provider.setTaskStatus(before, 'done');
    expect(stored().isTimerRunning, isFalse);
    expect(stored().timeSpentInSeconds, greaterThanOrEqualTo(3725 + 3600));
    expect(stored().cost, isNot(before.cost));

    await provider.undoFinish(before);
    for (final after in [stored(), (await db.getTasks('p')).single]) {
      expect(after.isDone, isFalse);
      expect(after.status, before.status);
      expect(after.isTimerRunning, isTrue);
      expect(after.lastStartTime, before.lastStartTime);
      expect(after.timeSpentInSeconds, before.timeSpentInSeconds);
      expect(after.cost, before.cost);
      expect(after.timerEndAt, isNull, reason: 'It was never finished.');
    }
  });

  test('undo keeps what changed after finishing', () async {
    await provider.addTask(task(hourlyRate: 10));
    final before = stored();
    await provider.setTaskStatus(before, 'done');
    await provider.updateTask(stored().copyWith(name: 'Renamed'));
    await provider.markTaskPaid('t', 'p', 'w1');
    final paid = stored().cost;

    await provider.undoFinish(before);
    expect(stored().isDone, isFalse);
    expect(stored().name, 'Renamed');
    expect(stored().isPaid, isTrue);
    expect(stored().cost, paid);
    expect((await db.getIncomeByTaskId('t'))!.amount, paid);

    // Reopened by hand already: nothing left to undo.
    await provider.updateTask(stored().copyWith(status: 'inProgress'));
    await provider.undoFinish(before);
    expect(stored().status, 'inProgress');
  });

  test('a pause saves the price the meter was showing', () async {
    await provider.addTask(task(running: true, hourlyRate: 37.5));
    await provider.toggleTaskTimer('t', 'p');
    final paused = stored();
    expect(paused.cost, paused.earnedIn(paused.timeSpentInSeconds));
    expect(paused.earnedIn(3600), 37.5);
    expect(paused.earnedIn(100), 1.04);
    expect(paused.earnsByTime, isTrue);
    expect(paused.copyWith(isPaid: true).earnsByTime, isFalse);
    expect(paused.copyWith(hourlyRate: 0).earnsByTime, isFalse);
  });

  test('quick subtask ticks are all kept', () async {
    await provider.addTask(
      task().copyWith(
        subTasks: [
          for (final title in ['a', 'b', 'c'])
            {'title': title, 'isDone': false},
        ],
      ),
    );
    await Future.wait([
      provider.setSubtaskDone('t', 'p', 0, true),
      provider.setSubtaskDone('t', 'p', 2, true),
      provider.setSubtaskDone('t', 'p', 9, true),
    ]);
    expect(
      [for (final s in (await db.getTasks('p')).single.subTasks) s['isDone']],
      [true, false, true],
    );
  });
}
