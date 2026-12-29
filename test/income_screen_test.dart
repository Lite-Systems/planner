import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/income_category.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/income/income_records.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planner/core/widgets/app_alert.dart';

void main() {
  for (final (width, language, scale) in [
    (360.0, 'ar', 1.3),
    (1280.0, 'en', 1.0),
  ]) {
    testWidgets('filters change the list and total at $width/$language', (
      tester,
    ) async {
      await _pump(tester, width, language, scale);
      expect(find.text('EGP 600.00'), findsOneWidget);

      await _tap(tester, const ValueKey('month-2026-11'));
      expect(find.text('Design'), findsNothing);
      expect(find.text('EGP 500.00'), findsOneWidget);

      await _tap(tester, const ValueKey('income-category-b'));
      expect(find.text('Hosting'), findsOneWidget);
      expect(find.text('Website'), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('income-search')), 'x');
      await tester.pumpAndSettle();
      expect(find.text('Hosting'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.text(language == 'en' ? 'Clear filters' : 'مسح عوامل التصفية'),
      );
      await tester.pumpAndSettle();
      expect(find.text('EGP 600.00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('deleting plain income asks first', (tester) async {
    final (income, projects) = await _pump(tester, 1280, 'en', 1);
    await _delete(tester, 'hosting', confirm: false);
    expect(income.deleted, isEmpty);
    await _delete(tester, 'hosting', confirm: true);
    expect(income.deleted, ['hosting']);
    expect(projects.updated, isEmpty);
  });

  testWidgets('deleting task income marks the task unpaid instead', (
    tester,
  ) async {
    final (income, projects) = await _pump(tester, 1280, 'en', 1);
    await _delete(tester, 'site', confirm: true, expectText: 'Build site');
    expect(income.deleted, isEmpty);
    expect(projects.updated.single.id, 'task');
    expect(projects.updated.single.isPaid, isFalse);
  });
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _delete(
  WidgetTester tester,
  String id, {
  required bool confirm,
  String? expectText,
}) async {
  await _tap(tester, ValueKey('delete-income-$id'));
  if (expectText != null) {
    expect(find.textContaining(expectText), findsOneWidget);
  }
  await tester.tap(find.text(confirm ? 'Delete' : 'Cancel'));
  await tester.pumpAndSettle();
  expect(find.byType(AppAlert), findsNothing);
}

Future<(_Incomes, _Projects)> _pump(
  WidgetTester tester,
  double width,
  String language,
  double scale,
) async {
  SharedPreferences.setMockInitialValues({'currency': 'EGP'});
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final income = _Incomes();
  final projects = _Projects();
  addTearDown(income.dispose);
  addTearDown(projects.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<IncomeProvider>.value(value: income),
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        startLocale: Locale(language),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => CupertinoApp(
            theme: AppThems.darkTheme(),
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
            home: const CupertinoPageScaffold(
              child: CustomScrollView(slivers: [IncomeRecords()]),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (income, projects);
}

class _Incomes extends IncomeProvider {
  final deleted = <String>[];

  @override
  List<IncomeCategory> get categories => [
    for (final id in ['a', 'b'])
      IncomeCategory(id: id, name: 'Category $id', color: 0, icon: 0),
  ];

  @override
  List<Income> get incomes => [
    Income(
      id: 'design',
      title: 'Design',
      amount: 100,
      date: DateTime(2026, 12, 2),
      categoryId: 'a',
    ),
    Income(
      id: 'site',
      title: 'Website',
      amount: 300,
      date: DateTime(2026, 11, 30),
      categoryId: 'a',
      taskId: 'task',
    ),
    Income(
      id: 'hosting',
      title: 'Hosting',
      amount: 200,
      date: DateTime(2026, 11, 1),
      categoryId: 'b',
    ),
  ];

  @override
  Future<void> deleteIncome(String id) async => deleted.add(id);
}

class _Projects extends ProjectProvider {
  final updated = <ProjectTask>[];

  @override
  List<Project> get projects => [Project(id: 'p', name: 'P', description: '')];

  @override
  List<ProjectTask> getTasks(String projectId) => [
    ProjectTask(
      id: 'task',
      projectId: 'p',
      name: 'Build site',
      details: '',
      attachments: const [],
      startDate: DateTime(2026, 11, 1),
      cost: 300,
      isPaid: true,
    ),
  ];

  @override
  Future<void> updateTask(ProjectTask task) async => updated.add(task);
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}
