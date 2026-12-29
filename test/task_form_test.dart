import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/widgets/task_form/task_form_fold.dart';
import 'package:planner/screens/projects/widgets/voice_task_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _TestWallets extends WalletProvider {
  _TestWallets(this._methods);
  final List<PaymentMethod> _methods;
  @override
  List<PaymentMethod> get paymentMethods => _methods;
}

class _MemoryProjects extends ProjectProvider {
  _MemoryProjects(this._tasks);
  final List<ProjectTask> _tasks;
  ProjectTask? updated;

  @override
  List<Project> get projects => [
        Project(id: 'p1', name: 'Demo', description: ''),
      ];

  @override
  List<ProjectTask> getTasks(String projectId) => _tasks;

  @override
  Future<void> loadTasks(String projectId) async {}

  @override
  Future<void> updateTask(ProjectTask task) async {
    updated = task;
    final i = _tasks.indexWhere((t) => t.id == task.id);
    if (i >= 0) _tasks[i] = task;
    notifyListeners();
  }
}

Future<void> _pumpTaskEditor(
  WidgetTester tester,
  Widget child, {
  ProjectProvider? projects,
  WalletProvider? wallets,
  String language = 'en',
  double width = 1280,
}) async {
  SharedPreferences.setMockInitialValues({'currency': 'EGP'});
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final projectProvider =
      projects ?? _MemoryProjects([]);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<ProjectProvider>.value(value: projectProvider),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider<WalletProvider>.value(
          value: wallets ?? WalletProvider(),
        ),
        ChangeNotifierProvider(create: (_) => StickyNotesProvider()),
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
            home: AppLayoutHost(child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump();
}

ProjectTask _sampleTask({
  String id = 't1',
  String type = 'newFeature',
  double cost = 250,
  double estimatedTime = 5,
  int timeSpent = 10800,
  List<String> assignees = const ['m1'],
  bool isPaid = true,
}) =>
    ProjectTask(
      id: id,
      projectId: 'p1',
      name: 'Ship feature',
      details: 'Notes',
      attachments: const [],
      startDate: DateTime(2026, 1, 10, 9),
      endDate: DateTime(2026, 1, 20),
      cost: cost,
      currency: 'EGP',
      status: 'inProgress',
      type: type,
      subTasks: const [
        {'title': 'One', 'isDone': false},
      ],
      isPaid: isPaid,
      paymentMethodId: null,
      timeSpentInSeconds: timeSpent,
      estimatedTime: estimatedTime,
      hourlyRate: 50,
      reminderOffsetMinutes: 30,
      assigneeIds: assignees,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('saving without edits keeps task fields', (tester) async {
    final original = _sampleTask();
    final provider = _MemoryProjects([original]);
    await _pumpTaskEditor(
      tester,
      AddTaskScreen(task: original, projectId: 'p1'),
      projects: provider,
      width: 390,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(provider.updated, isNotNull);
    final saved = provider.updated!;
    expect(saved.name, original.name);
    expect(saved.details, original.details);
    expect(saved.cost, closeTo(original.cost, 0.02));
    expect(saved.endDate, original.endDate);
    expect(saved.estimatedTime, original.estimatedTime);
    expect(saved.timeSpentInSeconds, original.timeSpentInSeconds);
    expect(saved.assigneeIds, original.assigneeIds);
    expect(saved.reminderOffsetMinutes, original.reminderOffsetMinutes);
  });

  testWidgets('folded sections show summaries and open saved values', (
    tester,
  ) async {
    final task = _sampleTask();
    final provider = _MemoryProjects([task]);
    await _pumpTaskEditor(
      tester,
      AddTaskScreen(task: task, projectId: 'p1'),
      projects: provider,
      width: 390,
    );
    expect(find.byType(TaskFormFold), findsWidgets);
    expect(find.textContaining('250'), findsWidgets);
    expect(find.text('recordedTime'.tr()), findsOneWidget);
    expect(find.text('3 ${'hours'.tr()}'), findsOneWidget);
    expect(find.text('isPaid'.tr()), findsWidgets);
  });

  testWidgets('validation error in payment fold opens it', (tester) async {
    final wallets = _TestWallets([
      PaymentMethod(id: 'w1', name: 'Cash', color: 0xFF10B981, icon: 0),
    ]);
    final task = _sampleTask(isPaid: true).copyWith(paymentMethodId: null);
    await _pumpTaskEditor(
      tester,
      AddTaskScreen(task: task, projectId: 'p1'),
      wallets: wallets,
      width: 390,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('selectPaymentMethod'.tr()), findsWidgets);
  });

  testWidgets('meeting preset shows schedule fields at once', (tester) async {
    await _pumpTaskEditor(
      tester,
      const AddTaskScreen(projectId: 'p1', initialType: 'meeting'),
      width: 390,
    );
    expect(find.text('meetingTime'.tr()), findsOneWidget);
    expect(find.text('notifyBeforeMeeting'.tr()), findsOneWidget);
    expect(find.text('taskFoldStartReminder'.tr()), findsNothing);
  });

  testWidgets('initial due date preset appears on Due', (tester) async {
    final due = DateTime(2026, 10, 23);
    await _pumpTaskEditor(
      tester,
      AddTaskScreen(projectId: 'p1', initialDueDate: due),
      width: 390,
    );
    expect(find.text('2026-10-23'), findsOneWidget);
  });

  testWidgets('voice sheet has no hard-coded English in Arabic', (tester) async {
    await _pumpTaskEditor(
      tester,
      const VoiceTaskSheet(projectId: 'p1'),
      language: 'ar',
    );
    expect(find.text('tapMicToSpeak'.tr()), findsOneWidget);
    expect(find.text('Tap mic to speak'), findsNothing);
    expect(find.text('subtasksList'.tr()), findsOneWidget);
    expect(find.text('Subtasks'), findsNothing);
  });
}