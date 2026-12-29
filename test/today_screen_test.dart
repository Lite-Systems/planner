import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/timer_ticker.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/home/widgets/task_meter.dart';
import 'package:planner/screens/home/widgets/week_strip.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/screens/project_detail_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A Wednesday.
final _start = DateTime(2026, 10, 21, 13, 20);
late DateTime _now;

ProjectTask _task(
  String name, {
  DateTime? start,
  DateTime? end,
  String type = 'newFeature',
  double cost = 0,
}) => ProjectTask(
  id: name,
  projectId: 'p',
  name: name,
  details: '',
  attachments: [],
  startDate: start ?? DateTime(2026, 10, 1, 9),
  endDate: end,
  type: type,
  cost: cost,
);

ProjectTask _meeting(String name, DateTime start) =>
    _task(name, type: 'meeting', start: start);

/// Keeps changes in memory; the real provider writes to the database.
class _Projects extends ProjectProvider {
  _Projects(this.tasks);
  List<ProjectTask> tasks;
  @override
  List<Project> get projects => [
    Project(id: 'p', name: 'Work', description: ''),
  ];
  @override
  List<ProjectTask> getTasks(String projectId) => tasks;
  @override
  Future<void> loadTasks(String projectId) async {}
  @override
  Future<void> updateTask(ProjectTask task) async {
    tasks = [
      for (final t in tasks)
        if (t.id != task.id)
          t
        else if (task.isDone)
          task.copyWith(isTimerRunning: false, timerEndAt: _now)
        else
          task,
    ];
    notifyListeners();
  }

  @override
  Future<void> toggleTaskTimer(String taskId, String projectId) async {
    final task = tasks.firstWhere((t) => t.id == taskId);
    await updateTask(
      task.isTimerRunning
          ? task.copyWith(isTimerRunning: false, timerEndAt: _now)
          : task.copyWith(isTimerRunning: true, lastStartTime: DateTime.now()),
    );
  }

  final undone = <String>[];
  @override
  Future<void> undoFinish(ProjectTask before) {
    undone.add(before.id);
    return updateTask(before);
  }

  void remove(String id) {
    tasks = [...tasks.where((t) => t.id != id)];
    notifyListeners();
  }
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

Future<_Projects> _pump(
  WidgetTester tester,
  List<ProjectTask> tasks, {
  double width = 390,
  double scale = 1,
  String language = 'en',
  bool hideAmounts = false,
}) async {
  _now = _start;
  SharedPreferences.setMockInitialValues({
    'isTodosEnabled': true,
    'hideAmounts': hideAmounts,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final projects = _Projects(tasks);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => StickyNotesProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        startLocale: Locale(language),
        saveLocale: false,
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => CupertinoApp(
            theme: AppThems.lightTheme(),
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: AppLayoutHost(child: child!),
            ),
            home: HomeScreen(clock: () => _now),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return projects;
}

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _inNow(String text) =>
    find.descendant(of: find.byType(TaskMeter), matching: find.text(text));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, String key) => tester.getTopLeft(_key(key)).dy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await (FontLoader(AppText.family)
          ..addFont(
            rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
          )
          ..addFont(
            rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'),
          )
          ..addFont(
            rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'),
          ))
        .load();
  });

  test('the ruler has a few round steps and always fits the work', () {
    expect(meterScaleFor(0), (max: 1.0, step: 0.5));
    expect(meterScaleFor(1.5), (max: 1.5, step: 0.5));
    expect(meterScaleFor(1.6), (max: 2.0, step: 1.0));
    expect(meterScaleFor(3), (max: 3.0, step: 1.0));
    expect(meterScaleFor(3.01), (max: 4.0, step: 1.0));
    expect(meterScaleFor(7), (max: 8.0, step: 2.0));
    expect(meterScaleFor(20), (max: 20.0, step: 4.0));
    for (var hours = 0.0; hours < 400; hours += 0.37) {
      final (:max, :step) = meterScaleFor(hours);
      expect(max, greaterThanOrEqualTo(hours - 1e-5));
      expect(max / step, inInclusiveRange(2, 5));
    }
  });

  testWidgets('the meter counts time and money together', (tester) async {
    ProjectTask hourly({required bool running, int seconds = 5400}) =>
        _task('work', end: DateTime(2026, 10, 21)).copyWith(
          hourlyRate: 60,
          estimatedTime: 3,
          timeSpentInSeconds: seconds,
          isTimerRunning: running,
          lastStartTime: running
              ? DateTime.now().subtract(const Duration(minutes: 30))
              : null,
        );
    final projects = await _pump(tester, [hourly(running: true)]);
    String text(String key) => tester.widget<Text>(_key(key)).data!;
    // The drawn bar, from the start of the ruler.
    double filled() {
      final track = tester.getRect(_key('now-track'));
      final bar = tester.getRect(
        find.descendant(
          of: _key('now-track'),
          matching: find.byType(DecoratedBox),
        ),
      );
      final meter = tester.getRect(find.byType(TaskMeter));
      expect(track.width, meter.width - 40);
      expect(bar.left, track.left);
      return bar.width / track.width;
    }

    expect(text('now-timer'), startsWith('02:00:'));
    expect(text('now-earned'), startsWith('USD 120.'));
    expect(text('now-rest'), contains('of the estimate'));
    expect(filled(), closeTo(2 / 3, 0.01));
    for (final mark in ['0h', '1h', '2h', '3h']) {
      expect(_inNow(mark), findsOneWidget);
    }

    // Stopped: the same sum, standing still.
    await projects.updateTask(hourly(running: false));
    await tester.pumpAndSettle();
    expect(_inNow('Paused'), findsOneWidget);
    expect(text('now-timer'), '01:30:00');
    expect(text('now-earned'), 'USD 90.00');
    expect(text('now-rest'), contains('1:30'));
    expect(filled(), closeTo(0.5, 0.01));

    // Past the estimate the ruler grows.
    await projects.updateTask(hourly(running: false, seconds: 4 * 3600));
    await tester.pumpAndSettle();
    expect(text('now-rest'), contains('over the estimate'));
    expect(_inNow('4h'), findsOneWidget);
    expect(filled(), closeTo(1, 0.01));

    // Paid work and work without a rate have a price of their own.
    await projects.updateTask(hourly(running: false).copyWith(isPaid: true));
    await tester.pumpAndSettle();
    expect(_key('now-earned'), findsNothing);
    await projects.updateTask(hourly(running: false).copyWith(hourlyRate: 0));
    await tester.pumpAndSettle();
    expect(_key('now-earned'), findsNothing);
    expect(_key('now-timer'), findsOneWidget);
  });

  testWidgets('each second repaints the numbers and nothing else', (
    tester,
  ) async {
    await _pump(tester, [
      _task('work').copyWith(
        hourlyRate: 60,
        isTimerRunning: true,
        lastStartTime: DateTime.now(),
      ),
      _task('other', end: DateTime(2026, 10, 21)),
    ], width: 1200);
    final rebuilt = <Type>{};
    debugOnRebuildDirtyWidget = (element, _) =>
        rebuilt.add(element.widget.runtimeType);
    try {
      TimerTicker.instance.tick.value++;
      await tester.pump();
      expect(rebuilt, isNotEmpty);
      for (final type in [HomeScreen, TaskMeter, DayTaskRow, WeekStrip]) {
        expect(rebuilt, isNot(contains(type)));
      }
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
  });

  testWidgets('a changed task rebuilds its own row only', (tester) async {
    final projects = await _pump(tester, [
      _task('next', end: DateTime(2026, 10, 21)),
      for (final name in ['one', 'two', 'three'])
        _task(name, end: DateTime(2026, 10, 21)),
    ], width: 1200);
    final rows = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is DayTaskRow) rows.add(element.widget);
    };
    try {
      await projects.updateTask(projects.tasks.last.copyWith(name: 'renamed'));
      await tester.pump();
      expect([for (final row in rows) (row as DayTaskRow).task.id], ['three']);
      expect(find.text('renamed'), findsOneWidget);
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
  });

  testWidgets('hidden amounts stay hidden on Today', (tester) async {
    await _pump(tester, [
      _task(
        'work',
        end: DateTime(2026, 10, 21),
        cost: 777,
      ).copyWith(hourlyRate: 60, timeSpentInSeconds: 5400),
      _task('other', end: DateTime(2026, 10, 21), cost: 888),
      _task('unpaid', cost: 999).copyWith(status: 'done', isCompleted: true),
    ], hideAmounts: true);
    expect(tester.widget<Text>(_key('now-earned')).data, '••••');
    expect(find.textContaining(RegExp('USD|777|888|999|90')), findsNothing);
    expect(find.textContaining('••••'), findsWidgets);
  });

  testWidgets('meetings are listed by time', (tester) async {
    await _pump(tester, [
      _meeting('late', DateTime(2026, 10, 21, 16)),
      _meeting('early', DateTime(2026, 10, 21, 10, 5)),
    ]);
    expect(find.text('10:05'), findsOneWidget);
    expect(find.text('16:00'), findsOneWidget);
    expect(
      _top(tester, 'meeting-early'),
      lessThan(_top(tester, 'meeting-late')),
    );
    expect(find.text('No tasks for today'), findsOneWidget);

    await _tap(tester, _key('day-2026-10-22'));
    expect(find.text('No meetings'), findsOneWidget);
  });

  testWidgets('finishing a task can be undone for a few seconds', (
    tester,
  ) async {
    final projects = await _pump(tester, [
      _task('first', end: DateTime(2026, 10, 21)),
      _task('second', end: DateTime(2026, 10, 21)),
    ]);
    await _tap(tester, _key('toggle-second'));
    expect(projects.tasks.last.isDone, isTrue);
    expect(find.text('Task marked done'), findsOneWidget);
    await _tap(tester, _key('undo'));
    expect(projects.undone, ['second']);
    expect(projects.tasks.last.isDone, isFalse);
    expect(_key('undo-toast'), findsNothing);

    await _tap(tester, _key('now-done-first'));
    expect(_key('undo-toast'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(_key('undo-toast'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(_key('undo-toast'), findsNothing);

    // Reopening is its own undo.
    await _tap(tester, _key('toggle-first'));
    expect(projects.tasks.first.isDone, isFalse);
    expect(_key('undo-toast'), findsNothing);
  });

  testWidgets('subtasks are ticked in the details', (tester) async {
    final projects = await _pump(tester, [
      _task('work', end: DateTime(2026, 10, 21)).copyWith(
        subTasks: [
          {'title': 'draft', 'isDone': true},
          {'title': 'review', 'isDone': false},
        ],
      ),
    ]);
    await _tap(tester, _inNow('work'));
    await _tap(tester, _key('subtask-1'));
    await _tap(tester, _key('subtask-0'));
    expect(
      [for (final s in projects.tasks.single.subTasks) s['isDone']],
      [false, true],
    );
  });

  testWidgets('starts, pauses and finishes the suggested task', (tester) async {
    final projects = await _pump(tester, [
      _task('late', end: DateTime(2026, 10, 19)),
      _task('due', end: DateTime(2026, 10, 21)),
    ]);
    expect(_inNow('Next up'), findsOneWidget);
    expect(_inNow('late'), findsOneWidget);
    expect(_key('task-due'), findsOneWidget);

    await _tap(tester, _key('now-timer-late'));
    expect(_inNow('Working on now'), findsOneWidget);
    expect(_key('now-timer'), findsOneWidget);
    await _tap(tester, _key('now-timer-late'));
    expect(_inNow('Next up'), findsOneWidget);

    await _tap(tester, _key('now-done-late'));
    expect(_inNow('due'), findsOneWidget);
    expect(_key('task-late'), findsOneWidget, reason: 'Listed under Done.');
    await _tap(tester, _key('toggle-late'));
    expect(_inNow('late'), findsOneWidget);
    expect(projects.tasks.first.isDone, isFalse);
  });

  testWidgets('several running timers stack', (tester) async {
    await _pump(tester, [
      for (final name in ['one', 'two'])
        _task(name).copyWith(
          isTimerRunning: true,
          lastStartTime: DateTime.now().subtract(
            Duration(minutes: name == 'one' ? 5 : 1),
          ),
        ),
    ]);
    expect(_inNow('two'), findsOneWidget, reason: 'Started last.');
    expect(find.byType(RunningTaskRow), findsOneWidget);
    await _tap(tester, _key('now-timer-one'));
    expect(find.byType(RunningTaskRow), findsNothing);
    expect(_inNow('two'), findsOneWidget);
    expect(_key('task-one'), findsOneWidget, reason: 'Paused, not hidden.');
  });

  testWidgets('moves by week, marks open work and returns to today', (
    tester,
  ) async {
    await _pump(tester, [_task('next', end: DateTime(2026, 10, 28))]);
    expect(find.text('Wednesday, October 21'), findsOneWidget);
    expect(find.text('Nothing planned today'), findsOneWidget);
    expect(_key('go-today'), findsNothing);
    await _tap(tester, _key('week-next'));
    expect(find.text('Wednesday, October 28'), findsOneWidget);
    expect(find.text('Due this day'), findsOneWidget);
    expect(_key('task-next'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('October 28.*has open tasks')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('October 27.*has open tasks')),
      findsNothing,
    );
    await _tap(tester, _key('go-today'));
    expect(find.text('Wednesday, October 21'), findsOneWidget);
    await _tap(tester, _key('week-previous'));
    expect(find.text('Wednesday, October 14'), findsOneWidget);
    expect(find.text('Nothing planned on this day'), findsOneWidget);
    expect(find.text('Add Task'), findsNothing, reason: 'The day has passed.');
  });

  testWidgets('swiping follows the reading direction', (tester) async {
    for (final (language, day) in [('en', 28), ('ar', 14)]) {
      await _pump(tester, [], language: language);
      await tester.fling(_key('day-2026-10-21'), const Offset(-200, 0), 1200);
      await tester.pumpAndSettle();
      expect(_key('day-2026-10-$day'), findsOneWidget, reason: language);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('midnight and resume move to the new day', (tester) async {
    await _pump(tester, [
      _task('due', end: DateTime(2026, 10, 21)),
      _task('due too', end: DateTime(2026, 10, 21)),
    ]);
    expect(find.text('Overdue'), findsNothing);
    _now = DateTime(2026, 10, 22, 0, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Thursday, October 22'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);

    // A day chosen by hand stays put.
    await _tap(tester, _key('day-2026-10-20'));
    _now = DateTime(2026, 10, 23, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, October 20'), findsOneWidget);
    await _tap(tester, _key('go-today'));
    expect(find.text('Friday, October 23'), findsOneWidget);
  });

  testWidgets('phones open details in a sheet with every action', (
    tester,
  ) async {
    final projects = await _pump(tester, [
      _task('first', end: DateTime(2026, 10, 21)),
      _task('second', end: DateTime(2026, 10, 21), cost: 50),
    ]);
    expect(_key('task-details'), findsNothing);
    await _tap(tester, find.text('second'));
    expect(_key('task-details'), findsOneWidget);
    await _tap(tester, _key('details-timer'));
    expect(projects.tasks.last.isTimerRunning, isTrue);
    await _tap(tester, _key('details-done'));
    expect(projects.tasks.last.isDone, isTrue);
    expect(_key('details-timer'), findsNothing);
    await _tap(tester, _key('details-done'));
    expect(projects.tasks.last.isDone, isFalse);
    await _tap(tester, _key('details-edit'));
    expect(_key('task-details'), findsNothing);
    final editor = tester.widget<AddTaskScreen>(find.byType(AddTaskScreen));
    expect(editor.task!.id, 'second');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wide screens open details in place of the side column', (
    tester,
  ) async {
    final projects = await _pump(tester, [
      _task('first', end: DateTime(2026, 10, 21)),
      _task('second', end: DateTime(2026, 10, 21)),
      _meeting('call', DateTime(2026, 10, 21, 16)),
    ], width: 1200);
    Finder shown(String name) =>
        find.descendant(of: _key('task-details'), matching: find.text(name));
    expect(_key('task-details'), findsNothing);
    expect(find.byType(WeekStrip), findsOneWidget);
    await _tap(tester, find.text('second'));
    expect(shown('second'), findsOneWidget);
    expect(find.byType(WeekStrip), findsNothing);
    await _tap(tester, _key('details-close'));
    expect(_key('task-details'), findsNothing);
    await _tap(tester, find.text('call'));
    expect(shown('call'), findsOneWidget);
    expect(shown('Meeting time'), findsOneWidget);
    projects.remove('call');
    await tester.pumpAndSettle();
    expect(_key('task-details'), findsNothing, reason: 'It was deleted.');
    expect(find.byType(WeekStrip), findsOneWidget);
    await _tap(tester, find.text('second'));
    await _tap(tester, _key('details-project'));
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('long overdue lists start folded', (tester) async {
    await _pump(tester, [
      for (var i = 0; i < 9; i++) _task('late $i', end: DateTime(2026, 10, 19)),
    ]);
    expect(find.byType(DayTaskRow), findsNWidgets(5));
    await _tap(tester, _key('show-all-overdue'));
    expect(find.byType(DayTaskRow), findsNWidgets(8), reason: 'One is next.');
    expect(_key('show-all-overdue'), findsNothing);
  });

  testWidgets('an empty day adds a task due that day', (tester) async {
    await _pump(tester, []);
    await _tap(tester, _key('day-2026-10-23'));
    await _tap(tester, find.text('Add Task'));
    final editor = tester.widget<AddTaskScreen>(find.byType(AddTaskScreen));
    expect(editor.initialDueDate, DateTime(2026, 10, 23));
    expect(find.text('2026-10-23'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (width, language, scale) in [
    (320.0, 'en', 1.0),
    (320.0, 'ar', 2.0),
    (768.0, 'ar', 1.6),
    (1024.0, 'en', 1.6),
  ]) {
    testWidgets('long content fits $width/$language/$scale', (tester) async {
      const long =
          'A deliberately long task name that never fits on a single line';
      await _pump(
        tester,
        [
          _meeting('$long call', DateTime(2026, 10, 21, 10)),
          _task('$long late', end: DateTime(2026, 10, 19)),
          _task('$long later', end: DateTime(2026, 10, 20)),
          _task('$long now').copyWith(
            isTimerRunning: true,
            lastStartTime: DateTime.now(),
            timeSpentInSeconds: 400000,
            hourlyRate: 1250,
            estimatedTime: 90,
          ),
          _task('$long due', end: DateTime(2026, 10, 21), cost: 12345678),
        ],
        width: width,
        language: language,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      // Large text pushes the task below what the list has built so far.
      await tester.scrollUntilVisible(
        find.text('$long due'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _tap(tester, find.text('$long due'));
      expect(_key('task-details'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
