import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/income_category.dart';
import 'package:planner/models/project.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/expenses/add_expense_screen.dart';
import 'package:planner/screens/expenses/expense_categories_screen.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/income/add_income_screen.dart';
import 'package:planner/screens/income/income_categories_screen.dart';
import 'package:planner/screens/projects/screens/projects_screen.dart';
import 'package:planner/screens/projects/widgets/project_dialog.dart';
import 'package:planner/screens/projects/widgets/project_groups.dart';
import 'package:planner/screens/shell/app_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:planner/core/widgets/app_alert.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late IncomeProvider income;
  late ExpensesProvider expenses;
  late ProjectProvider projects;
  late SettingsProvider settings;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    root = await Directory.systemTemp.createTemp('planner_forms_');
    await DatabaseHelper.instance.close();
    await databaseFactory.setDatabasesPath(root.path);
    SharedPreferences.setMockInitialValues({
      'currency': 'USD',
      'expensesCurrency': 'USD',
      'usdToEgp': 50.0,
      'usdToSar': 3.75,
      'lastRatesUpdate': DateTime.now().toString(),
      'isExpensesEnabled': true,
    });
    await EasyLocalization.ensureInitialized();
    income = IncomeProvider();
    expenses = ExpensesProvider();
    projects = ProjectProvider();
    settings = SettingsProvider();
    await Future.wait([
      income.loadData(),
      expenses.loadData(),
      projects.loadData(),
    ]);
    while (!settings.areSettingsLoaded) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });

  tearDown(() async {
    income.dispose();
    expenses.dispose();
    projects.dispose();
    settings.dispose();
    await DatabaseHelper.instance.close();
    await root.delete(recursive: true);
  });

  Future<void> pumpApp(
    WidgetTester tester,
    Widget home, {
    String language = 'en',
    double width = 1280,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: income),
          ChangeNotifierProvider.value(value: expenses),
          ChangeNotifierProvider.value(value: projects),
          ChangeNotifierProvider(create: (_) => WalletProvider()..loadData()),
          ChangeNotifierProvider(
            create: (_) => StickyNotesProvider()..loadData(),
          ),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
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
              home: AppLayoutHost(child: home),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openIncomeEditor(WidgetTester tester, {Income? existing}) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpApp(
      tester,
      Navigator(
        onGenerateRoute: (_) => CupertinoPageRoute(
          builder: (_) => AddIncomeScreen(income: existing),
        ),
      ),
    );
  }

  testWidgets('edited income keeps its date and saves a newly picked one', (
    tester,
  ) async {
    final original = DateTime(2026, 3, 15);
    final incomeRow = Income(
      id: 'i-edit',
      title: 'Retainer',
      amount: 400,
      date: original,
      categoryId: 'inc_projects',
      currency: 'USD',
    );
    await DatabaseHelper.instance.insertIncome(incomeRow);
    await income.loadData();

    await openIncomeEditor(tester, existing: incomeRow);
    await tester.tap(find.byType(AppPickerField).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      DateUtils.dateOnly(
        (await DatabaseHelper.instance.getIncomes()).single.date,
      ),
      DateUtils.dateOnly(original),
    );

    final updated = (await DatabaseHelper.instance.getIncomes()).single;
    await openIncomeEditor(tester, existing: updated);
    await tester.tap(find.byType(AppPickerField).first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoDatePicker), const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = (await DatabaseHelper.instance.getIncomes()).single;
    expect(saved.date.isAfter(updated.date), isTrue);
  });

  testWidgets('project end date can be set, changed, cleared and sorts', (
    tester,
  ) async {
    await projects.addProject(
      Project(id: 'p-sort', name: 'Alpha', description: ''),
    );
    await pumpApp(tester, const AppShell());
    final shellNav = tester.state<NavigatorState>(
      find
          .descendant(
            of: find.byType(AppShell),
            matching: find.byType(Navigator),
          )
          .first,
    );
    ProjectDialog.show(shellNav.context, project: projects.projects.single);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Not set'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await projects.loadData();
    expect(projects.projects.single.endDate, isNotNull);
    expect(
      groupProjects(projects.projects, byDate: true).single.heading,
      isNull,
      reason: 'It stands among the projects with an end date.',
    );

    ProjectDialog.show(shellNav.context, project: projects.projects.single);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.clear_circled_solid));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await projects.loadData();
    expect(projects.projects.single.endDate, isNull);
  });

  testWidgets('a project colour can be chosen, changed and kept', (
    tester,
  ) async {
    await pumpApp(tester, const AppShell());
    final pages = tester
        .state<NavigatorState>(
          find
              .descendant(
                of: find.byType(AppShell),
                matching: find.byType(Navigator),
              )
              .first,
        )
        .context;
    Future<void> save({int? color, String? name}) async {
      if (name != null) {
        await tester.enterText(find.byType(CupertinoTextField).first, name);
      }
      if (color != null) {
        final choice = find.byKey(ValueKey('project-color-$color'));
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AppAlert), findsNothing);
    }

    ProjectDialog.show(pages);
    await tester.pumpAndSettle();
    await save(name: 'First', color: 3);
    final id = projects.projects.single.id;
    expect(projects.projectColor(id), 3);

    // Changing something else keeps the colour, also after a restart.
    ProjectDialog.show(pages, project: projects.projects.single);
    await tester.pumpAndSettle();
    await save(name: 'Renamed');
    await projects.loadData();
    expect(projects.projects.single.name, 'Renamed');
    expect(projects.projectColor(id), 3);

    ProjectDialog.show(pages, project: projects.projects.single);
    await tester.pumpAndSettle();
    await save(color: 0);
    expect(await DatabaseHelper.instance.getProjectColors(), {id: 0});

    // A second project starts with a colour the first does not have.
    ProjectDialog.show(pages);
    await tester.pumpAndSettle();
    await save(name: 'Second');
    final second = projects.projects.firstWhere((p) => p.id != id);
    expect(projects.projectColor(second.id), isNot(0));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('editors show errors when required fields are missing', (
    tester,
  ) async {
    await openIncomeEditor(tester);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a name'), findsOneWidget);
    expect(find.text('Invalid Input'), findsOneWidget);
    expect((await DatabaseHelper.instance.getIncomes()), isEmpty);

    await pumpApp(
      tester,
      Navigator(
        onGenerateRoute: (_) =>
            CupertinoPageRoute(builder: (_) => const AddExpenseScreen()),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a name'), findsOneWidget);
    expect((await DatabaseHelper.instance.getExpenses()), isEmpty);
  });

  testWidgets('unchanged income closes; changed income asks on leave paths', (
    tester,
  ) async {
    await pumpApp(tester, const AppShell());
    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-income')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-income')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AppField),
            matching: find.byType(CupertinoTextField),
          )
          .at(1),
      'Draft',
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-projects')));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsNothing);
    expect(find.byType(ProjectsScreen), findsOneWidget);
  });

  testWidgets('date picker cancel leaves value unchanged', (tester) async {
    await openIncomeEditor(tester);
    await tester.tap(find.byType(AppPickerField).first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoDatePicker), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await DatabaseHelper.instance.getIncomes()), isEmpty);
  });

  testWidgets('double tap on Save creates one income record', (tester) async {
    await openIncomeEditor(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(AppAmountField),
        matching: find.byType(CupertinoTextField),
      ),
      '99',
    );
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AppField),
            matching: find.byType(CupertinoTextField),
          )
          .at(1),
      'Consulting',
    );
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    final save = find.text('Save');
    await tester.tap(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect((await DatabaseHelper.instance.getIncomes()).length, 1);
  });

  testWidgets('failed expense save keeps the editor open', (tester) async {
    final failing = _FailingExpenses();
    await failing.loadData();
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: income),
          ChangeNotifierProvider<ExpensesProvider>.value(value: failing),
          ChangeNotifierProvider.value(value: projects),
          ChangeNotifierProvider(create: (_) => WalletProvider()..loadData()),
          ChangeNotifierProvider(
            create: (_) => StickyNotesProvider()..loadData(),
          ),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ],
        child: EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          assetLoader: _Translations(),
          child: Builder(
            builder: (context) => CupertinoApp(
              theme: AppThems.lightTheme(),
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: AppLayoutHost(
                child: Navigator(
                  onGenerateRoute: (_) => CupertinoPageRoute(
                    builder: (_) => const AddExpenseScreen(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AppAmountField),
        matching: find.byType(CupertinoTextField),
      ),
      '12',
    );
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AppField),
            matching: find.byType(CupertinoTextField),
          )
          .at(1),
      'Snack',
    );
    await tester.ensureVisible(find.text('Tools & Software'));
    await tester.tap(find.text('Tools & Software'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(AddExpenseScreen), findsOneWidget);
    expect(find.text('Could not save. Try again.'), findsOneWidget);
    failing.dispose();
  });

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openFromAdd(WidgetTester tester, String key) async {
    await press(tester, find.byKey(const ValueKey('nav-add')));
    await press(tester, find.byKey(ValueKey(key)));
  }

  Future<void> type(WidgetTester tester, int field, String text) async {
    await tester.enterText(find.byType(CupertinoTextField).at(field), text);
    await tester.pumpAndSettle();
  }

  final question = find.text('Discard changes?');

  testWidgets('system back and Esc ask before losing edits', (tester) async {
    await pumpApp(tester, const AppShell());
    await openFromAdd(tester, 'add-income');
    await type(tester, 1, 'Draft');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(question, findsOneWidget);
    await press(tester, find.text('Keep editing'));
    expect(find.text('Draft'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(question, findsOneWidget);
    await press(tester, find.text('Discard'));
    expect(find.byType(AddIncomeScreen), findsNothing);
  });

  testWidgets('an edit to any field alone is noticed', (tester) async {
    await pumpApp(tester, const AppShell());
    for (final (key, fields) in [
      ('add-income', 3),
      ('add-expense', 3),
      ('add-project', 3),
    ]) {
      for (var field = 0; field < fields; field++) {
        await openFromAdd(tester, key);
        // A choice that changes nothing redraws the form as unchanged.
        if (key != 'add-project') {
          await press(tester, find.byType(AppPickerField).first);
          await press(tester, find.text('Done'));
        }
        await type(tester, field, '7');
        await press(tester, find.text('Cancel'));
        expect(question, findsOneWidget, reason: '$key field $field');
        await press(tester, find.text('Discard'));
        expect(find.byType(AppFormPage), findsNothing);
      }
    }
  });

  testWidgets('an untouched form can be swiped away', (tester) async {
    await pumpApp(tester, const AppShell());
    await openFromAdd(tester, 'add-income');
    bool canPop() => tester
        .widgetList<PopScope>(
          find.descendant(
            of: find.byType(AppFormPage),
            matching: find.byWidgetPredicate((w) => w is PopScope),
          ),
        )
        .first
        .canPop;
    expect(canPop(), isTrue);
    await type(tester, 2, 'note');
    expect(canPop(), isFalse);
    await type(tester, 2, '');
    expect(canPop(), isTrue);
  });

  testWidgets('navigation asks once, also for a form underneath', (
    tester,
  ) async {
    await pumpApp(tester, const AppShell());
    await openFromAdd(tester, 'add-income');
    await type(tester, 1, 'Draft');
    await openFromAdd(tester, 'add-expense');
    await press(tester, find.byKey(const ValueKey('nav-projects')));
    expect(question, findsOneWidget);
    await press(tester, find.byKey(const ValueKey('nav-projects')));
    expect(question, findsOneWidget);

    await press(tester, find.text('Keep editing'));
    expect(find.byType(AddExpenseScreen), findsOneWidget);
    // The form underneath shows around this one.
    await press(tester, find.text('Cancel').last);
    expect(find.text('Draft'), findsOneWidget);

    await press(tester, find.text('Cancel'));
    await press(tester, find.byKey(const ValueKey('nav-projects')));
    expect(question, findsOneWidget);
    await press(tester, find.text('Discard'));
    expect(find.byType(AddIncomeScreen), findsNothing);
  });

  for (final width in [390.0, 768.0, 1280.0]) {
    testWidgets('every way out of a form asks once at ${width.toInt()}', (
      tester,
    ) async {
      await pumpApp(tester, const AppShell(), width: width);
      final panel = width >= AppLayout.compactMax;
      final form = find.byType(AppFormPage);
      final ways = <String, Future<void> Function()>{
        'Cancel': () => press(tester, find.text('Cancel')),
        'Esc': () async {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        },
        'back': () async {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        },
        'navigation': () =>
            press(tester, find.byKey(const ValueKey('nav-money'))),
        if (panel) ...{
          'close button': () =>
              press(tester, find.byKey(const ValueKey('form-close'))),
          'outside': () async {
            await tester.tapAt(
              tester.getTopLeft(form) - const Offset(12, -200),
            );
            await tester.pumpAndSettle();
          },
        },
      };
      for (final MapEntry(key: way, value: leave) in ways.entries) {
        // An untouched form just closes.
        await openFromAdd(tester, 'add-project');
        expect(form, findsOneWidget);
        await leave();
        expect(question, findsNothing, reason: way);
        expect(form, findsNothing, reason: way);

        await openFromAdd(tester, 'add-project');
        await tester.enterText(
          find
              .descendant(of: form, matching: find.byType(CupertinoTextField))
              .first,
          'Draft',
        );
        await tester.pumpAndSettle();
        await leave();
        expect(question, findsOneWidget, reason: way);
        await press(tester, find.text('Keep editing'));
        expect(find.text('Draft'), findsOneWidget, reason: way);
        await leave();
        await press(tester, find.text('Discard'));
        expect(form, findsNothing, reason: way);
      }
      expect(projects.projects, isEmpty);
    });
  }

  testWidgets('a form is a page on phones and a panel on wide windows, and '
      'keeps what is typed when that changes', (tester) async {
    await pumpApp(tester, const AppShell(), width: 390);
    await openFromAdd(tester, 'add-income');
    final form = find.byType(AppFormPage);
    expect(tester.getSize(form).width, 390);
    expect(find.byType(HomeScreen), findsNothing, reason: 'It is covered.');
    await type(tester, 1, 'Draft');

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.getSize(form).width, AppLayout.formMaxWidth);
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'Shows around it.');
    expect(find.text('Draft'), findsOneWidget);

    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpAndSettle();
    expect(tester.getSize(form).width, 390);
    expect(find.text('Draft'), findsOneWidget);
    await press(tester, find.text('Cancel'));
    expect(question, findsOneWidget);
    await press(tester, find.text('Discard'));
    expect(tester.takeException(), isNull);
  });

  test('editing an income category keeps id and default flag', () async {
    final original = income.categories.first;
    await income.updateCategory(
      IncomeCategory(
        id: original.id,
        name: 'Renamed category',
        color: original.color,
        icon: original.icon,
        isDefault: original.isDefault,
      ),
    );
    final updated = income.categories.firstWhere((c) => c.id == original.id);
    expect(updated.name, 'Renamed category');
    expect(updated.isDefault, original.isDefault);
    final row = await DatabaseHelper.instance.database.then(
      (db) => db.query(
        'income_categories',
        where: 'id = ?',
        whereArgs: [original.id],
      ),
    );
    expect(row.first['name'], 'Renamed category');
    final incomeId = 'income-cat-link';
    await income.addIncome(
      Income(
        id: incomeId,
        title: 'Linked',
        amount: 42,
        date: DateTime(2026, 1, 1),
        categoryId: original.id,
        currency: 'USD',
      ),
    );
    expect(
      income.incomes.firstWhere((i) => i.id == incomeId).categoryId,
      original.id,
    );
  });

  testWidgets('Save runs once and stays a pill while saving', (tester) async {
    final slow = _SlowIncome(
      await DatabaseHelper.instance.getIncomeCategories(),
    );
    income.dispose();
    income = slow;
    await pumpApp(tester, const AppShell());
    await openFromAdd(tester, 'add-income');
    await type(tester, 0, '99');
    await type(tester, 1, 'Consulting');
    await press(tester, find.text(slow.categories.first.name));
    final pill = find.byKey(const ValueKey('form-save'));
    final size = tester.getSize(pill);
    // Two taps before the next frame can disable the button.
    await tester.tap(pill);
    await tester.tap(pill);
    await tester.pump();
    expect(slow.saves, 1);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(tester.getSize(pill), size);
    slow.done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsNothing);
  });

  testWidgets('without categories the form offers to add one', (tester) async {
    income.categories.clear();
    expenses.categories.clear();
    await pumpApp(tester, const AppShell());
    for (final (key, page) in [
      ('add-income', IncomeCategoriesScreen),
      ('add-expense', ExpenseCategoriesScreen),
    ]) {
      await openFromAdd(tester, key);
      await type(tester, 0, '10');
      await type(tester, 1, 'Title');
      await press(tester, find.text('Save'));
      expect(find.text('No categories yet'), findsOneWidget);
      await press(tester, find.text('Add Category'));
      expect(find.byType(page), findsOneWidget);
      if (key == 'add-income') {
        await income.addCategory(
          IncomeCategory(id: 'new', name: 'Fresh', color: 0, icon: 0),
        );
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      if (key == 'add-income') expect(find.text('Fresh'), findsOneWidget);
      await press(tester, find.text('Cancel'));
      await press(tester, find.text('Discard'));
    }
  });

  testWidgets('fields line up in Arabic', (tester) async {
    await pumpApp(tester, const AppShell(), language: 'ar');
    await openFromAdd(tester, 'add-income');
    final amount = find.byType(AppAmountField);
    expect(
      tester
          .getSize(
            find.descendant(
              of: amount,
              matching: find.byType(CupertinoTextField),
            ),
          )
          .height,
      tester
          .getSize(
            find.descendant(of: amount, matching: find.byType(CupertinoButton)),
          )
          .height,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await openFromAdd(tester, 'add-project');
    expect(
      tester.getSize(find.byKey(const ValueKey('project-image'))).width,
      tester.getSize(find.byType(AppPickerField)).width,
    );
  });
}

class _SlowIncome extends IncomeProvider {
  _SlowIncome(this.categories);
  @override
  final List<IncomeCategory> categories;
  final done = Completer<void>();
  var saves = 0;
  @override
  Future<void> addIncome(Income income) {
    saves++;
    return done.future;
  }
}

class _FailingExpenses extends ExpensesProvider {
  @override
  Future<void> addExpense(Expense expense) async {
    throw StateError('db down');
  }
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}
