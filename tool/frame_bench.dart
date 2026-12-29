// Frame-time benchmark for Today, Projects and Money. Provider overrides keep
// list data in memory, but BROWSE saves still go through SQLite — main()
// points the database at a new temp folder so they never touch planner.db.
//
//   flutter run --profile -d macos -t tool/frame_bench.dart
//
// Add --dart-define=BROWSE=true to explore the app with the sample data
// instead of measuring it.
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:planner/providers/agent_provider.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/projects/screens/projects_screen.dart';
import 'package:planner/screens/shell/app_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _projects = _Projects();
final _today = DateTime.now();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final dbDir = await Directory.systemTemp.createTemp('planner_frame_bench_');
  await databaseFactory.setDatabasesPath(dbDir.path);
  // ignore: avoid_print
  print('frame_bench database path: ${dbDir.path}');
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'usdToEgp': 50.0,
    'usdToSar': 3.75,
    'lastRatesUpdate': DateTime.now().toString(),
    'isExpensesEnabled': true,
    'isTodosEnabled': true,
  });
  await EasyLocalization.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<IncomeProvider>(create: (_) => _Income()),
        ChangeNotifierProvider<ExpensesProvider>(create: (_) => _Expenses()),
        ChangeNotifierProvider<ProjectProvider>.value(value: _projects),
        ChangeNotifierProvider<WalletProvider>(create: (_) => _Wallet()),
        ChangeNotifierProvider<StickyNotesProvider>(create: (_) => _Notes()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(
          create: (context) => AgentProvider(
            projects: context.read(),
            settings: context.read(),
            income: context.read(),
            expenses: context.read(),
            wallets: context.read(),
            notes: context.read(),
            locale: context.read(),
          )..loadData(),
        ),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        startLocale: const Locale('ar'),
        path: 'assets/translations',
        child: Builder(
          builder: (context) => CupertinoApp(
            theme: context.watch<SettingsProvider>().isDarkMode
                ? AppThems.darkTheme()
                : AppThems.lightTheme(),
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            scrollBehavior: const AppScrollBehavior(),
            home: const AppLayoutHost(child: AppShell()),
          ),
        ),
      ),
    ),
  );
  if (const bool.fromEnvironment('BROWSE')) return;
  await _run();
  exit(0);
}

final _frames = <FrameTiming>[];

Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

Element _find(bool Function(Widget) test) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (test(element.widget)) {
      found = element;
    } else {
      element.visitChildren(visit);
    }
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found!;
}

Future<void> _measure(String name, Future<void> Function() action) async {
  await _pause(700);
  _frames.clear();
  await action();
  // Timings are delivered in batches, up to a second late.
  await _pause(1300);
  String stats(Duration Function(FrameTiming) value) {
    final ms = [for (final f in _frames) value(f).inMicroseconds / 1000]
      ..sort();
    if (ms.isEmpty) return 'none';
    String at(double q) => ms[((ms.length - 1) * q).round()].toStringAsFixed(2);
    return 'p50=${at(.5)} p90=${at(.9)} p99=${at(.99)} max=${at(1)}';
  }

  final late = _frames
      .where(
        (f) =>
            f.buildDuration.inMicroseconds > 8333 ||
            f.rasterDuration.inMicroseconds > 8333,
      )
      .length;
  debugPrint(
    'BENCH $name frames=${_frames.length} over8.3ms=$late '
    '| build ${stats((f) => f.buildDuration)} '
    '| raster ${stats((f) => f.rasterDuration)}',
  );
}

Future<void> _run() async {
  WidgetsBinding.instance.addTimingsCallback(_frames.addAll);
  await _pause(3000);
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  debugPrint(
    'BENCH window ${view.physicalSize.width / view.devicePixelRatio}x'
    '${view.physicalSize.height / view.devicePixelRatio}',
  );
  // Finds the shell with read(): maybeOf() would subscribe the pages to it, and
  // every switch would then rebuild them, which the app itself never does.
  for (var round = 1; round <= 3; round++) {
    await _measure('open-home#$round', () async {
      for (var i = 0; i < 8; i++) {
        AppShellScope.read(
          _find((w) => w is HomeScreen),
        )!.goTo(AppSection.projects);
        await _pause(180);
        AppShellScope.read(
          _find((w) => w is ProjectsScreen),
        )!.goTo(AppSection.home);
        await _pause(180);
      }
    });
    await _measure('scroll-home#$round', () async {
      final scroll =
          _find((w) => w is CustomScrollView && w.key is PageStorageKey).widget
              as CustomScrollView;
      final position = scroll.controller!.position;
      for (var i = 0; i < 2; i++) {
        for (final to in [position.maxScrollExtent, 0.0]) {
          await position.animateTo(
            to,
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeInOut,
          );
        }
      }
    });
    await _measure('task-change#$round', () async {
      for (var i = 0; i < 20; i++) {
        _projects.touch();
        await _pause(50);
      }
    });
    void go(AppSection section) =>
        AppShellScope.read(_find((w) => w is HomeScreen))!.goTo(section);
    go(AppSection.projects);
    await _measure('scroll-projects#$round', () async {
      final list = _find((w) => w is ProjectsScreen);
      ScrollPosition? position;
      void visit(Element e) {
        final widget = e.widget;
        if (position == null && widget is CustomScrollView) {
          position = widget.controller?.position;
        }
        e.visitChildren(visit);
      }

      list.visitChildren(visit);
      for (final to in [position!.maxScrollExtent, 0.0]) {
        await position!.animateTo(
          to,
          duration: const Duration(milliseconds: 1500),
          curve: Curves.easeInOut,
        );
      }
    });
    await _measure('one-task-on-projects#$round', () async {
      for (var i = 0; i < 20; i++) {
        final task = _projects.getTasks('p1')[2];
        await _projects.updateTask(
          task.copyWith(status: i.isEven ? 'done' : 'toDo'),
        );
        await _pause(50);
      }
    });
    await _measure('open-money#$round', () async {
      for (var i = 0; i < 6; i++) {
        go(AppSection.money);
        await _pause(180);
        go(AppSection.projects);
        await _pause(180);
      }
    });
    go(AppSection.home);
  }
}

class _Projects extends ProjectProvider {
  @override
  final List<Project> projects = [
    for (var p = 0; p < 20; p++)
      Project(
        id: 'p$p',
        name: 'Sample project $p',
        description: 'Benchmark data',
        customer: 'Client $p',
        endDate: _today.add(Duration(days: p)),
      ),
  ];

  late final Map<String, List<ProjectTask>> _all = {
    for (var p = 0; p < 20; p++)
      'p$p': [
        for (var t = 0; t < 15; t++)
          ProjectTask(
            id: 't$p-$t',
            projectId: 'p$p',
            name: 'Sample task $t of project $p',
            details: '',
            attachments: const [],
            startDate: _today,
            endDate: _today.add(Duration(days: t % 6 - 1)),
            cost: 40.0 + t,
            type: t == 0 && p < 5 ? 'meeting' : 'newFeature',
            status: t % 5 == 4 ? 'done' : 'toDo',
            isTimerRunning: p == 0 && t == 1,
            lastStartTime: p == 0 && t == 1 ? _today : null,
          ),
      ],
  };

  void touch() => notifyListeners();
  @override
  Future<void> loadTasks(String projectId) async {}
  @override
  Future<void> loadData() async {}
  @override
  List<ProjectTask> getTasks(String projectId) => _all[projectId] ?? const [];

  // Changes stay in memory too, so browsing can start, finish and add tasks.
  @override
  Future<void> addTask(ProjectTask task) async {
    _all[task.projectId]!.add(task);
    notifyListeners();
  }

  @override
  Future<void> updateTask(ProjectTask task) async {
    final tasks = _all[task.projectId]!;
    tasks[tasks.indexWhere((t) => t.id == task.id)] = task.isDone
        ? task.copyWith(isTimerRunning: false, timerEndAt: DateTime.now())
        : task;
    notifyListeners();
  }

  @override
  Future<void> toggleTaskTimer(String taskId, String projectId) {
    final task = _all[projectId]!.firstWhere((t) => t.id == taskId);
    final now = DateTime.now();
    return updateTask(
      task.isTimerRunning
          ? task.copyWith(
              isTimerRunning: false,
              timerEndAt: now,
              timeSpentInSeconds:
                  task.timeSpentInSeconds +
                  now.difference(task.lastStartTime ?? now).inSeconds,
            )
          : task.copyWith(isTimerRunning: true, lastStartTime: now),
    );
  }

  @override
  int get totalTasksCount => 300;
  @override
  int get completedTasksCount => 60;
  @override
  int get pendingTasksCount => 240;
}

class _Income extends IncomeProvider {
  @override
  final List<Income> incomes = [
    for (var i = 0; i < 100; i++)
      Income(
        id: 'i$i',
        title: 'Sample income $i',
        amount: 100.0 + i,
        date: _today.subtract(Duration(days: i)),
        categoryId: 'c',
        currency: 'USD',
      ),
  ];
  @override
  Future<void> loadData() async {}
  @override
  List<Income> recentIncomes([int count = 5]) => incomes.take(count).toList();
}

class _Expenses extends ExpensesProvider {
  @override
  final List<Expense> expenses = [
    for (var i = 0; i < 100; i++)
      Expense(
        id: 'e$i',
        title: 'Sample expense $i',
        amount: 10.0 + i,
        date: _today.subtract(Duration(days: i)),
        categoryId: 'c',
        currency: 'USD',
      ),
  ];
  @override
  Future<void> loadData() async {}
  @override
  List<Expense> recentExpenses([int count = 5]) =>
      expenses.take(count).toList();
}

class _Wallet extends WalletProvider {
  @override
  final List<PaymentMethod> paymentMethods = [
    for (var i = 0; i < 4; i++)
      PaymentMethod(
        id: 'w$i',
        name: 'Wallet $i',
        color: 0xFFF97316,
        icon: 0xe8cc,
      ),
  ];
  @override
  Future<void> loadData() async {}
  @override
  double balanceFor(
    PaymentMethod method, {
    required SettingsProvider settings,
  }) => 1000;
}

class _Notes extends StickyNotesProvider {
  @override
  final List<StickyNote> notes = [
    for (var i = 0; i < 6; i++)
      StickyNote(
        id: 'n$i',
        content: 'Sample note $i',
        colorIndex: i % 4,
        createdAt: _today,
        updatedAt: _today,
      ),
  ];
  @override
  Future<void> loadData() async {}
}
