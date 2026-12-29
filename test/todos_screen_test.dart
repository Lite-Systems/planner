import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/home/widgets/task_details.dart';
import 'package:planner/screens/todos/todos_screen.dart';
import 'package:planner/screens/todos/widgets/open_work.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (width, language, scale, dark) in [
    (320.0, 'en', 1.6, false),
    (360.0, 'ar', 1.3, true),
    (1440.0, 'en', 1.0, false),
  ]) {
    final label = '$width/$language';

    testWidgets('list groups, searches and completes tasks at $label', (
      tester,
    ) async {
      final projects = await _pump(tester, width, language, scale, dark);
      expect(_key('todo-group-overdue'), findsOneWidget);
      expect(_key('todo-late'), findsOneWidget);
      expect(_key('todo-finished'), findsNothing); // Done starts collapsed.

      await tester.enterText(_key('todo-search'), 'shop');
      await tester.pumpAndSettle();
      expect(find.byType(DayTaskRow), findsNWidgets(1));
      expect(_key('todo-finished'), findsOneWidget);
      await tester.enterText(_key('todo-search'), 'nothing');
      await tester.pumpAndSettle();
      expect(find.byType(DayTaskRow), findsNothing);
      await tester.enterText(_key('todo-search'), '');
      await tester.pumpAndSettle();

      await tester.tap(_key('toggle-late'));
      await tester.pumpAndSettle();
      expect(projects.moves, [('late', 'done')]);
      expect(_key('todo-group-overdue'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tapped task opens its details at $label', (tester) async {
      await _pump(tester, width, language, scale, dark);
      final wide = width >= 1024;
      // Nothing chosen leaves room for the work that is left.
      expect(_key('open-work'), wide ? findsOneWidget : findsNothing);
      expect(find.byType(TaskDetails), findsNothing);
      await tester.tap(_key('open-late'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskDetails), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TaskDetailsCard),
          matching: find.byType(TaskDetails),
        ),
        wide ? findsOneWidget : findsNothing,
      );

      // A task that a filter hides stays open beside the list.
      if (wide) {
        await tester.tap(_key('todo-status-inProgress'));
        await tester.pumpAndSettle();
        expect(_key('todo-late'), findsNothing);
        expect(_key('todo-someday'), findsOneWidget);
        expect(find.byType(TaskDetails), findsOneWidget);
        await tester.tap(_key('details-close'));
        await tester.pumpAndSettle();
        expect(find.byType(TaskDetails), findsNothing);
        expect(_key('open-work'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('board moves a task without dragging at $label', (
      tester,
    ) async {
      final projects = await _pump(tester, width, language, scale, dark);
      await tester.tap(_key('todo-view-board'));
      await tester.pumpAndSettle();
      expect(_key('todo-status-done'), findsNothing);
      await tester.tap(_key('board-move-late'));
      await tester.pumpAndSettle();
      // Choosing the column it is already in changes nothing.
      Finder option(String status) => find.descendant(
        of: find.byWidgetPredicate((w) => w is ListView && w.shrinkWrap),
        matching: find.text(status.tr()),
      );
      await tester.tap(option('toDo'));
      await tester.pumpAndSettle();
      expect(projects.moves, isEmpty);

      await tester.tap(_key('board-move-late'));
      await tester.pumpAndSettle();
      await tester.tap(option('inProgress'));
      await tester.pumpAndSettle();
      expect(projects.moves, [('late', 'inProgress')]);
      expect(
        find.descendant(
          of: _key('board-inProgress'),
          matching: _key('board-task-late'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('board moves a dropped task at $label', (tester) async {
      // Phones drag after a long press, desktops straight away.
      debugDefaultTargetPlatformOverride = width < 600
          ? TargetPlatform.android
          : TargetPlatform.macOS;
      try {
        final projects = await _pump(tester, width, language, scale, dark);
        await tester.tap(_key('todo-view-board'));
        await tester.pumpAndSettle();
        for (final (status, task) in [
          ('toDo', 'late'),
          ('inProgress', 'someday'),
          ('done', 'finished'),
        ]) {
          expect(
            find.descendant(
              of: _key('board-$status'),
              matching: _key('board-task-$task'),
            ),
            findsOneWidget,
          );
        }

        final gesture = await tester.startGesture(
          tester.getCenter(_key('board-task-late')),
          kind: width < 600 ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
        );
        if (width < 600) await tester.pump(const Duration(seconds: 1));
        if (width < 600) {
          // Done is off screen: holding the card at the edge scrolls to it.
          final edge = language == 'ar' ? 8.0 : width - 8;
          await gesture.moveTo(Offset(edge + 1, 450));
          for (var i = 0; i < 120; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          await gesture.moveTo(tester.getCenter(_key('board-done')));
        } else {
          final target = tester.getCenter(_key('board-done'));
          await gesture.moveBy(const Offset(40, 0));
          await tester.pump();
          await gesture.moveTo(target);
        }
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(projects.moves, [('late', 'done')]);
        expect(
          find.descendant(
            of: _key('board-done'),
            matching: _key('board-task-late'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    // Phones show the edge of the next column, where the board also scrolls.
    if (width < 600) {
      testWidgets('board takes a card dropped while it scrolls at $label', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          final projects = await _pump(tester, width, language, scale, dark);
          await tester.tap(_key('todo-view-board'));
          await tester.pumpAndSettle();
          final gesture = await tester.startGesture(
            tester.getCenter(_key('board-task-late')),
          );
          await tester.pump(const Duration(seconds: 1));
          final edge = Offset(language == 'ar' ? 6 : width - 6, 500);
          await gesture.moveTo(edge);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          final next = tester.getRect(_key('board-inProgress'));
          expect(next.contains(edge), isTrue);
          await gesture.moveTo(edge + const Offset(0, 2));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(projects.moves, [('late', 'inProgress')]);
          expect(tester.takeException(), isNull);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      testWidgets('a card dropped outside the columns stays at $label', (
        tester,
      ) async {
        final projects = await _pump(tester, width, language, scale, dark);
        await tester.tap(_key('todo-view-board'));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(
          tester.getCenter(_key('board-task-late')),
        );
        await tester.pump(const Duration(seconds: 1));
        await gesture.moveTo(tester.getCenter(_key('todo-search')));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(projects.moves, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('calendar lists the tapped day at $label', (tester) async {
      await _pump(tester, width, language, scale, dark);
      await tester.tap(_key('todo-view-calendar'));
      await tester.pumpAndSettle();
      expect(_key('todo-now'), findsOneWidget); // Today is preselected.
      expect(_key('todo-late'), findsNothing);

      final late = DateTime.now().subtract(const Duration(days: 2));
      if (late.month != DateTime.now().month) {
        await tester.tap(_key('calendar-previousMonth'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(_key('calendar-day-${late.day}'));
      await tester.pumpAndSettle();
      await tester.tap(_key('calendar-day-${late.day}'));
      await tester.pumpAndSettle();
      expect(_key('todo-late'), findsOneWidget);
      expect(_key('todo-now'), findsNothing);

      // A day without tasks says so; only days to come offer to add one.
      await tester.tap(_key('calendar-nextMonth'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_key('calendar-day-28'));
      await tester.pumpAndSettle();
      await tester.tap(_key('calendar-day-28'));
      await tester.pumpAndSettle();
      expect(find.byType(DayTaskRow), findsNothing);
      expect(find.text('noTasksOnDay'.tr()), findsOneWidget);
      final chosen = DateTime(
        late.year,
        late.month + 1,
        28,
      ).isBefore(DateUtils.dateOnly(DateTime.now()));
      expect(_key('calendar-add'), chosen ? findsNothing : findsOneWidget);

      // Undated tasks sit on their start day, and a search goes there.
      await tester.enterText(_key('todo-search'), 'someday');
      await tester.pumpAndSettle();
      expect(_key('todo-someday'), findsOneWidget);
      expect(
        tester.widget<Text>(_key('calendar-month')).data,
        DateFormat.yMMMM(language).format(DateTime(2026, 1)),
      );
      await tester.tap(_key('calendar-today'));
      await tester.pumpAndSettle();
      expect(_key('todo-someday'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  test('open work adds up the hours left by project, the most first', () {
    final now = DateTime(2026, 5, 1, 12);
    ProjectTask task(
      String project,
      double estimate, {
      int spent = 0,
      bool running = false,
      String status = 'toDo',
    }) => ProjectTask(
      id: '$project$estimate$status',
      projectId: project,
      name: 'Task',
      details: '',
      attachments: const [],
      startDate: now,
      cost: 0,
      status: status,
      isCompleted: status == 'done',
      estimatedTime: estimate,
      timeSpentInSeconds: spent,
      isTimerRunning: running,
      lastStartTime: running ? now.subtract(const Duration(hours: 1)) : null,
    );
    final hours = openHours([
      task('a', 3, spent: 3600),
      task('a', 5, status: 'done'),
      task('b', 4, spent: 3600, running: true),
      task('b', 1.5),
      task('b', 0), // No estimate.
      task('c', 1, spent: 9000), // Over its estimate.
    ], now);
    expect(hours, [(projectId: 'b', hours: 3.5), (projectId: 'a', hours: 2.0)]);
  });

  testWidgets('screen readers get each control once, and as usable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, 390, 'en', 1, false);
    expect(
      tester.getSemantics(_key('weekly-report')),
      isSemantics(label: 'weeklyTasksReport'.tr(), isButton: true, tooltip: ''),
    );
    expect(
      tester.getSemantics(_key('toggle-late')),
      isSemantics(
        hasCheckedState: true,
        isChecked: false,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('unrelated provider changes do not rebuild the rows', (
    tester,
  ) async {
    final projects = await _pump(tester, 390, 'en', 1, false);
    final rebuilt = <Type>{};
    debugOnRebuildDirtyWidget = (element, _) =>
        rebuilt.add(element.widget.runtimeType);
    try {
      projects.touch();
      await tester.pump();
      expect(rebuilt, isNot(contains(TodosScreen)));
      expect(rebuilt, isNot(contains(DayTaskRow)));
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
  });
}

Finder _key(String value) => find.byKey(ValueKey(value));

Future<_Projects> _pump(
  WidgetTester tester,
  double width,
  String language,
  double scale,
  bool dark,
) async {
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final projects = _Projects();
  addTearDown(projects.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        startLocale: Locale(language),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => CupertinoApp(
            theme: dark ? AppThems.darkTheme() : AppThems.lightTheme(),
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            scrollBehavior: const AppScrollBehavior(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: AppLayoutHost(child: child!),
            ),
            home: const TodosScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return projects;
}

class _Projects extends ProjectProvider {
  static final _today = DateTime.now();

  final moves = <(String, String)>[];
  final _items = [
    _task(
      'late',
      'p',
      end: DateTime(_today.year, _today.month, _today.day - 2),
    ),
    _task('now', 'p', end: _today),
    _task('someday', 'p', status: 'inProgress'),
    _task('finished', 'shop', status: 'done'),
  ];

  static ProjectTask _task(
    String id,
    String project, {
    DateTime? end,
    String status = 'toDo',
  }) => ProjectTask(
    id: id,
    projectId: project,
    name: 'Task $id with a fairly long name',
    details: 'Details',
    attachments: const [],
    startDate: DateTime(2026, 1, 1),
    endDate: end,
    cost: 10,
    status: status,
    isCompleted: status == 'done',
  );

  @override
  List<Project> get projects => [
    Project(id: 'p', name: 'Website', description: ''),
    Project(id: 'shop', name: 'Shop', description: ''),
  ];

  @override
  List<ProjectTask> getTasks(String projectId) =>
      _items.where((t) => t.projectId == projectId).toList();

  void touch() => notifyListeners();

  @override
  Future<void> updateTask(ProjectTask task) async {
    moves.add((task.id, task.status));
    _items[_items.indexWhere((t) => t.id == task.id)] = task;
    notifyListeners();
  }
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}
