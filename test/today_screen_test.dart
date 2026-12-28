import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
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
}) async {
  _now = _start;
  SharedPreferences.setMockInitialValues({'isTodosEnabled': true});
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
    find.descendant(of: find.byType(NowCard), matching: find.text(text));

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
    await (FontLoader('Almarai')
          ..addFont(rootBundle.load('assets/fonts/Almarai-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Almarai-Bold.ttf')))
        .load();
  });

  testWidgets('now sits between meetings and moves with the clock', (
    tester,
  ) async {
    await _pump(tester, [
      _meeting('early', DateTime(2026, 10, 21, 10)),
      _meeting('soon', DateTime(2026, 10, 21, 13, 21)),
      _meeting('late', DateTime(2026, 10, 21, 16)),
    ]);
    expect(find.text('13:20'), findsOneWidget);
    expect(_key('now-line'), findsOneWidget);
    expect(_top(tester, 'meeting-early'), lessThan(_top(tester, 'now-marker')));
    expect(_top(tester, 'now-marker'), lessThan(_top(tester, 'meeting-soon')));
    _now = DateTime(2026, 10, 21, 13, 21);
    await tester.pump(const Duration(minutes: 1));
    expect(_top(tester, 'meeting-soon'), lessThan(_top(tester, 'now-marker')));
    expect(_top(tester, 'now-marker'), lessThan(_top(tester, 'meeting-late')));

    await _tap(tester, _key('day-2026-10-22'));
    expect(_key('now-marker'), findsNothing);
  });

  testWidgets('starts, pauses and finishes the suggested task', (tester) async {
    final projects = await _pump(tester, [
      _task('late', end: DateTime(2026, 10, 19)),
      _task('due', end: DateTime(2026, 10, 21)),
    ]);
    expect(_inNow('Next up'), findsOneWidget);
    expect(_inNow('late'), findsOneWidget);
    expect(_key('now-marker'), findsNothing, reason: 'No meetings, no line.');
    expect(_key('task-due'), findsOneWidget);

    await _tap(tester, _key('now-timer-late'));
    expect(_inNow('Working on now'), findsOneWidget);
    expect(_key('now-timer'), findsOneWidget);
    await _tap(tester, _key('now-timer-late'));
    expect(_inNow('Next up'), findsOneWidget);
    expect(_key('now-timer'), findsNothing);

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
        _task(
          name,
        ).copyWith(isTimerRunning: true, lastStartTime: DateTime.now()),
    ]);
    expect(find.byType(NowCard), findsNWidgets(2));
    await _tap(tester, _key('now-timer-one'));
    expect(find.byType(NowCard), findsOneWidget);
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

  testWidgets('wide screens keep details beside the day', (tester) async {
    final projects = await _pump(tester, [
      _task('first', end: DateTime(2026, 10, 21)),
      _task('second', end: DateTime(2026, 10, 21)),
      _meeting('call', DateTime(2026, 10, 21, 16)),
    ], width: 1200);
    Finder shown(String name) =>
        find.descendant(of: _key('task-details'), matching: find.text(name));
    expect(shown('first'), findsOneWidget);
    await _tap(tester, find.text('second'));
    expect(shown('second'), findsOneWidget);
    await _tap(tester, find.text('call'));
    expect(shown('call'), findsOneWidget);
    expect(shown('Meeting time'), findsOneWidget);
    projects.remove('call');
    await tester.pumpAndSettle();
    expect(shown('first'), findsOneWidget, reason: 'Falls back when deleted.');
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
          ),
          _task('$long due', end: DateTime(2026, 10, 21), cost: 12345678),
        ],
        width: width,
        language: language,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      await _tap(tester, find.text('$long due'));
      expect(_key('task-details'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
