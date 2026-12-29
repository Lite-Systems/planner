import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/projects/screens/project_detail_screen.dart';
import 'package:planner/screens/projects/screens/projects_screen.dart';
import 'package:planner/screens/projects/widgets/deadline_line.dart';
import 'package:planner/screens/projects/widgets/project_card.dart';
import 'package:planner/screens/projects/widgets/project_dialog.dart';
import 'package:planner/screens/projects/widgets/project_side.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planner/core/widgets/app_alert.dart';

void main() {
  for (final (width, language, scale, perRow) in [
    (320.0, 'en', 1.6, 1),
    (320.0, 'ar', 1.6, 1),
    (700.0, 'ar', 1.0, 2),
    (768.0, 'ar', 1.6, 2),
    (1044.0, 'en', 1.0, 4),
  ]) {
    testWidgets('cards fit in rows at $width/$language/$scale', (tester) async {
      await _pump(
        tester,
        _Projects(),
        width: width,
        language: language,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      final cards = find.byType(ProjectCard);
      final first = tester.getRect(cards.first);
      final gutter = AppColumns(width).gutter;
      final inRow = [
        for (var i = 0; i < cards.evaluate().length; i++)
          if (tester.getRect(cards.at(i)).top == first.top)
            tester.getRect(cards.at(i)),
      ];
      expect(inRow, hasLength(perRow));
      for (final card in inRow) {
        expect(card.height, first.height, reason: 'One height in a row.');
        expect(card.left, greaterThanOrEqualTo(gutter - 0.01));
        expect(card.right, lessThanOrEqualTo(width - gutter + 0.01));
      }
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('the main and side columns scroll apart, and each project opens '
      'at its top', (tester) async {
    await _pump(tester, _Projects(), width: 1044);
    await _tap(tester, 'project-p0');
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    ScrollPosition main() =>
        tester.widget<ListView>(find.byType(ListView)).controller!.position;
    final about = find.text('About p0');
    final before = tester.getTopLeft(about);
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(main().pixels, greaterThan(0));
    expect(tester.getTopLeft(about), before);

    await _tap(tester, 'nav-back');
    await _tap(tester, 'project-p1');
    expect(main().pixels, 0);
    expect(find.text('About p1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('finishing a task on its project page can be undone', (
    tester,
  ) async {
    final projects = _Projects();
    await _pump(tester, projects, width: 390);
    await _tap(tester, 'project-p0');
    await tester.ensureVisible(_key('toggle-p0-0'));
    await tester.pumpAndSettle();
    await tester.tap(_key('toggle-p0-0'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(projects.getTasks('p0').first.isDone, isTrue);
    await tester.tap(_key('undo'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(projects.undone, ['p0-0']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('a task opens beside the list on wide pages, without a link to '
      'the page it is on', (tester) async {
    await _pump(tester, _Projects(), width: 1044);
    await _tap(tester, 'project-p0');
    await _tap(tester, 'open-p0-0');
    expect(_key('task-details'), findsOneWidget);
    expect(_key('details-project'), findsNothing);
    expect(find.text('About p0'), findsNothing);
    await _tap(tester, 'details-close');
    expect(find.text('About p0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('selecting picks whole rows and deletes only those', (
    tester,
  ) async {
    final projects = _Projects();
    await _pump(tester, projects, width: 1044);
    await _tap(tester, 'project-p0');
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskCheckbox), findsNothing);
    await _tap(tester, 'open-p0-1');
    await _tap(tester, 'open-p0-2');
    await _tap(tester, 'open-p0-2');
    expect(_key('task-details'), findsNothing);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(_key('open-p0-1')),
      isSemantics(isChecked: true, isButton: true),
    );
    semantics.dispose();
    await tester.tap(find.byTooltip('Delete Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppAlertAction, 'Delete'));
    await tester.pumpAndSettle();
    expect(projects.deleted, ['p0-1']);
    expect(find.byType(TaskCheckbox), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('hidden amounts stay hidden on cards and the project page', (
    tester,
  ) async {
    Iterable<String> amounts() => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((text) => text.text.toPlainText())
        .where(RegExp(r'(USD|EGP|SAR)\s*[0-9]|\$\s*[0-9]').hasMatch);
    for (final hide in [false, true]) {
      await _pump(tester, _Projects(), width: 1044, hide: hide);
      expect(amounts(), hide ? isEmpty : isNotEmpty, reason: 'cards');
      await _tap(tester, 'project-p0');
      expect(_key('project-total-unpaid'), findsOneWidget);
      expect(amounts(), hide ? isEmpty : isNotEmpty, reason: 'page');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('each colour has a spoken name and says which is chosen', (
    tester,
  ) async {
    await _pump(tester, _Projects(), width: 1044);
    ProjectDialog.show(tester.element(find.byType(ProjectsScreen)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('project-color-3'));
    await tester.pumpAndSettle();
    await _tap(tester, 'project-color-3');
    final semantics = tester.ensureSemantics();
    for (final (i, name) in ['Blue', 'Amber', 'Green', 'Pink'].indexed) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)),
        isSemantics(
          label: name,
          isButton: true,
          hasCheckedState: true,
          isChecked: i == 3,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      final size = tester.getSize(_key('project-color-$i'));
      expect(size.shortestSide, greaterThanOrEqualTo(44));
    }
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('the line takes active projects that end within 30 days', () {
    final today = DateTime(2026, 3, 20, 15);
    Project ending(String id, int? days, {String status = 'active'}) => Project(
      id: id,
      name: id,
      description: '',
      status: status,
      endDate: days == null ? null : DateTime(2026, 3, 20 + days),
    );
    expect(
      projectsEndingSoon([
        ending('last', 30),
        ending('late', -1),
        ending('today', 0),
        ending('after', 31),
        ending('undated', null),
        ending('old', 5, status: 'archived'),
        ending('mid', 9),
      ], today).map((p) => p.id),
      ['today', 'mid', 'last'],
    );
  });

  test('names on the line never cover each other', () {
    for (final days in [
      [5, 9, 22],
      [0, 0, 0, 0],
      [1, 2, 3, 4, 5, 6, 7, 8],
      [28, 29, 30, 30, 30],
      List.generate(31, (i) => i),
    ]) {
      final spots = placeDeadlines(days, width: 700, nameWidth: 160);
      expect(spots, hasLength(days.length));
      expect(spots.first.below, isTrue);
      for (final below in [true, false]) {
        var free = 0.0;
        for (final spot in spots.where((s) => s.below == below)) {
          expect(spot.dot, greaterThanOrEqualTo(free));
          free = spot.dot + spot.nameWidth;
          expect(free, lessThanOrEqualTo(700.01));
        }
      }
      for (var i = 1; i < spots.length; i++) {
        expect(spots[i].dot, greaterThanOrEqualTo(spots[i - 1].dot + 12));
      }
    }
  });

  test('time against estimate leads with what used the most of it', () {
    ProjectTask task(String id, double hours, int seconds) => ProjectTask(
      id: id,
      projectId: 'p',
      name: id,
      details: '',
      attachments: const [],
      startDate: DateTime(2026),
      cost: 0,
      estimatedTime: hours,
      timeSpentInSeconds: seconds,
    );
    expect(
      tasksAgainstEstimate([
        task('half', 2, 3600),
        task('unmeasured', 2, 0),
        task('unplanned', 0, 3600),
        task('over', 1, 7200),
      ]).map((t) => t.id),
      ['over', 'half'],
    );
  });
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  _Projects projects, {
  required double width,
  String language = 'en',
  double scale = 1,
  bool hide = false,
}) async {
  SharedPreferences.setMockInitialValues({'currency': 'USD'});
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = SettingsProvider();
  addTearDown(settings.dispose);
  addTearDown(projects.dispose);
  if (hide) await settings.setHideAmounts(true);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        startLocale: Locale(language),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => CupertinoApp(
            theme: AppThems.lightTheme(),
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            scrollBehavior: const AppScrollBehavior(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const AppLayoutHost(child: ProjectsScreen()),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _Projects extends ProjectProvider {
  final undone = <String>[];
  final deleted = <String>[];

  @override
  final List<Project> projects = List.generate(
    14,
    (i) => Project(
      id: 'p$i',
      name: i == 1
          ? 'A project whose name is far too long for one line of its card'
          : 'Project ${'$i'.padLeft(2, '0')}',
      description: 'About p$i',
      customer: i.isEven ? 'Client $i' : null,
      endDate: DateTime.now().add(Duration(days: i * 3)),
    ),
  );

  late final Map<String, List<ProjectTask>> _tasks = {
    for (final project in projects)
      project.id: List.generate(
        30,
        (i) => ProjectTask(
          id: '${project.id}-$i',
          projectId: project.id,
          name: 'Task $i',
          details: '',
          attachments: const [],
          startDate: DateTime(2026, 10, 18),
          cost: 12500,
          currency: 'USD',
          estimatedTime: 2,
          timeSpentInSeconds: i * 600,
        ),
      ),
  };

  @override
  List<ProjectTask> getTasks(String projectId) => _tasks[projectId] ?? const [];

  @override
  Future<void> loadTasks(String projectId) async {}

  @override
  Future<void> updateTask(ProjectTask task) async {
    final tasks = _tasks[task.projectId]!;
    tasks[tasks.indexWhere((t) => t.id == task.id)] = task;
    notifyListeners();
  }

  @override
  Future<void> undoFinish(ProjectTask before) async {
    undone.add(before.id);
    await updateTask(before);
  }

  @override
  Future<void> deleteTask(String taskId, String projectId) async {
    deleted.add(taskId);
    _tasks[projectId]!.removeWhere((t) => t.id == taskId);
    notifyListeners();
  }
}
