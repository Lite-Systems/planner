// Opens every main page of the calm studio design, and writes review
// screenshots when given a folder:
//
//   flutter test test/calm_capture_test.dart \
//     --dart-define=DASHBOARD_CAPTURE_DIR=<folder>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_member.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:planner/models/expense_category.dart';
import 'package:planner/models/income_category.dart';
import 'package:planner/providers/account_provider.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/projects/widgets/project_card.dart';
import 'package:planner/screens/shell/app_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('calm-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Future<void> load(String family, List<String> assets) {
      final loader = FontLoader(family);
      assets.map(rootBundle.load).forEach(loader.addFont);
      return loader.load();
    }

    await load(AppText.family, [
      for (final weight in ['Regular', 'Medium', 'SemiBold'])
        'assets/fonts/IBMPlexSansArabic-$weight.ttf',
    ]);
    await load('packages/cupertino_icons/CupertinoIcons', [
      'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    ]);
    for (final (family, file) in [
      ('FontAwesomeSolid', 'Font-Awesome-7-Free-Solid-900.otf'),
      ('FontAwesomeRegular', 'Font-Awesome-7-Free-Regular-400.otf'),
      ('FontAwesomeBrands', 'Font-Awesome-7-Brands-Regular-400.otf'),
    ]) {
      await load('packages/font_awesome_flutter/$family', [
        'packages/font_awesome_flutter/lib/fonts/$file',
      ]);
    }
  });

  for (final width in [390.0, 768.0, 1280.0]) {
    for (final (language, dark) in [('en', false), ('ar', true)]) {
      final suffix = '${width.toInt()}-$language-${dark ? 'dark' : 'light'}';
      testWidgets('calm studio pages $suffix', (tester) async {
        await _pump(tester, width, language, dark);
        Future<void> shot(String name) async {
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: name);
          await _capture(tester, '$name-$suffix');
        }

        Future<void> open(String key) async {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        final arabic = language == 'ar';
        await shot('1-today');
        // The rest of Today, and a chosen task's details.
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -760),
        );
        await shot('1b-today-end');
        await open('toggle-3');
        await shot('1c-today-undo');
        await tester.pump(const Duration(seconds: 7));
        await open('open-4');
        await shot('1d-today-details');
        if (width < 780) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await tester.tap(find.byKey(const ValueKey('details-close')));
        }
        await tester.pumpAndSettle();
        await open('all-tasks');
        await shot('2-tasks');
        await open('open-4');
        await shot('2b-tasks-details');
        if (width < 780) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
        await open('todo-view-board');
        await shot('2c-tasks-board');
        await open('board-move-4');
        await shot('2d-tasks-move');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await open('todo-view-calendar');
        await shot('2e-tasks-calendar');
        if (width < 780) {
          await tester.drag(
            find.byType(CustomScrollView).last,
            const Offset(0, -600),
          );
          await shot('2f-tasks-calendar-end');
        }
        await open('nav-home');
        await open('app-search');
        await shot('2g-search');
        await tester.enterText(
          find.byKey(const ValueKey('search-field')),
          arabic ? 'ا' : 'ho',
        );
        await shot('2h-search-results');
        await tester.enterText(
          find.byKey(const ValueKey('search-field')),
          'zzz',
        );
        await shot('2i-search-nothing');
        await open('search-close');
        await open('nav-projects');
        await shot('3-projects');
        await open('project-clinic');
        await shot('4-project');
        await open('open-0');
        await shot('4b-project-details');
        if (width < 780) {
          tester.state<NavigatorState>(find.byType(Navigator).last).pop();
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView).last, const Offset(0, -900));
          await tester.pumpAndSettle();
          await shot('4c-project-end');
        }
        await open('nav-add');
        await shot('8-add');
        await open('add-project');
        await tester.tap(
          find
              .descendant(
                of: find.byType(AppFormPage),
                matching: find.byType(CupertinoTextField),
              )
              .first,
        );
        await shot('9-project-form');
        await tester.ensureVisible(
          find.text(language == 'ar' ? 'أيقونة' : 'Icon'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(language == 'ar' ? 'أيقونة' : 'Icon'));
        await tester.pumpAndSettle();
        await open('project-color-2');
        await shot('9b-project-colour');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await shot('9c-discard-question');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  for (final width in [390.0, 768.0, 1280.0]) {
    for (final (language, dark) in [('en', false), ('ar', true)]) {
      final suffix = '${width.toInt()}-$language-${dark ? 'dark' : 'light'}';
      testWidgets('calm studio money, more and forms $suffix', (tester) async {
        await _pump(tester, width, language, dark);
        Future<void> shot(String name) async {
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: name);
          await _capture(tester, '$name-$suffix');
        }

        Future<void> open(String key) async {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await open('nav-money');
        await shot('5-money');
        final page = find
            .descendant(
              of: find.byKey(const PageStorageKey('money-scroll')),
              matching: find.byType(Scrollable),
            )
            .first;
        Future<void> down() async {
          await tester.drag(page, const Offset(0, -760));
          await tester.pumpAndSettle();
        }

        await down();
        await shot('5b-money-records');
        await down();
        await shot('5c-money-end');
        tester.state<ScrollableState>(page).position.jumpTo(0);
        await tester.pumpAndSettle();
        await open('cash-flow-table');
        await shot('5d-money-table');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('money-tab-expenses')),
          200,
          scrollable: page,
        );
        await open('money-tab-expenses');
        await shot('5e-money-expenses');
        tester.state<ScrollableState>(page).position.jumpTo(0);
        await tester.pumpAndSettle();
        final markPaid = find.text(
          language == 'ar' ? 'تحديد كمدفوع' : 'Mark paid',
        );
        await tester.scrollUntilVisible(
          markPaid.first,
          200,
          scrollable: width == 1280
              ? find
                    .descendant(
                      of: find.byKey(const PageStorageKey('money-side')),
                      matching: find.byType(Scrollable),
                    )
                    .first
              : page,
        );
        await tester.ensureVisible(markPaid.first);
        await tester.pumpAndSettle();
        await tester.tap(markPaid.first);
        await shot('5f-money-wallet');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);

        await open('nav-more');
        if (width < 780) await shot('6-more');
        for (final (index, name) in [
          'wallets',
          'categories',
          'archive',
          'account',
          'settings',
        ].indexed) {
          await open('more-$name');
          await shot('6${'bcdef'[index]}-more-$name');
          if (name == 'settings') {
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -760),
            );
            await shot('6g-more-settings-end');
          }
          if (width < 780) await open('nav-back');
        }

        await open('nav-add');
        await open('add-income');
        await shot('7-income-form');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await open('nav-add');
        await open('add-task');
        await open('add-to-clinic');
        await shot('7b-task-form');
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, -700),
        );
        await shot('7c-task-form-end');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await open('nav-projects');
        await open('project-clinic');
        if (width < 600) {
          await open('project-more-actions');
          await shot('7d-project-actions');
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  for (final (width, language, dark, scale) in [
    (1280.0, 'en', false, 1.0),
    (1280.0, 'ar', true, 1.0),
    (768.0, 'ar', false, 1.6),
    (320.0, 'en', true, 1.6),
  ]) {
    testWidgets('compact density tightens lists '
        '${width.toInt()}/$language/$scale', (tester) async {
      await _pump(tester, width, language, dark, scale: scale);
      final settings = tester
          .element(find.byType(AppShell))
          .read<SettingsProvider>();
      final suffix = '${width.toInt()}-$language-${dark ? 'dark' : 'light'}';

      // The height of a row or card on each page, without and with the setting.
      Future<void> page(String name, String nav, Finder item) async {
        if (nav.isNotEmpty) {
          await tester.ensureVisible(find.byKey(ValueKey(nav)));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey(nav)));
          await tester.pumpAndSettle();
        }
        final heights = <double>[];
        for (final compact in [false, true]) {
          await settings.setCompactDensity(compact);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Narrow pages build their lists only once they are scrolled to.
          for (var i = 0; i < 20 && item.evaluate().isEmpty; i++) {
            await tester.drag(
              find.byType(CustomScrollView).first,
              const Offset(0, -300),
            );
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(item.first);
          await tester.pumpAndSettle();
          heights.add(tester.getSize(item.first).height);
          for (final button
              in find
                  .descendant(
                    of: item,
                    matching: find.byType(CupertinoButton),
                    matchRoot: true,
                  )
                  .evaluate()) {
            expect(button.size!.height, greaterThanOrEqualTo(44), reason: name);
          }
          await _capture(
            tester,
            '10-$name-${compact ? 'compact' : 'normal'}-$suffix',
          );
        }
        expect(heights[1], lessThan(heights[0]), reason: name);
        await settings.setCompactDensity(false);
        await tester.pumpAndSettle();
      }

      await page('today', '', find.byType(DayTaskRow));
      if (width >= 600) {
        await page('tasks', 'nav-tasks', find.byType(DayTaskRow));
        await page(
          'board',
          'todo-view-board',
          find.byWidgetPredicate(
            (widget) => switch (widget.key) {
              ValueKey(value: final String key) => key.startsWith(
                'board-task-',
              ),
              _ => false,
            },
          ),
        );
      }
      await page('projects', 'nav-projects', find.byType(ProjectCard));
      await page('money', 'nav-money', find.byType(AppRow));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

Future<void> _pump(
  WidgetTester tester,
  double width,
  String language,
  bool dark, {
  double scale = 1,
}) async {
  final arabic = language == 'ar';
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'usdToEgp': 50.0,
    'usdToSar': 3.75,
    'lastRatesUpdate': DateTime.now().toString(),
    'isDarkMode': dark,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider<IncomeProvider>(create: (_) => _Income(arabic)),
        ChangeNotifierProvider<ExpensesProvider>(
          create: (_) => _Expenses(arabic),
        ),
        ChangeNotifierProvider<ProjectProvider>(
          create: (_) => _Projects(arabic),
        ),
        ChangeNotifierProvider<WalletProvider>(create: (_) => _Wallet(arabic)),
        ChangeNotifierProvider<StickyNotesProvider>(
          create: (_) => _Notes(arabic),
        ),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => AccountProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        startLocale: Locale(language),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) => CupertinoApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppThems.darkTheme() : AppThems.lightTheme(),
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            scrollBehavior: const AppScrollBehavior(),
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: scale,
              maxScaleFactor: scale,
              child: child!,
            ),
            home: const RepaintBoundary(
              key: _captureKey,
              child: AppLayoutHost(child: AppShell()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (_captureDirectory.isEmpty) return;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_captureKey))
        .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$_captureDirectory/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

DateTime _day(int offset, [int hour = 0]) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset, hour);
}

class _Projects extends ProjectProvider {
  _Projects(this.arabic);
  final bool arabic;

  static const _ids = ['clinic', 'coffee', 'school', 'studio'];

  // Shown side by side, so each gets a colour of its own.
  @override
  int projectColor(String projectId) =>
      _ids.contains(projectId) ? _ids.indexOf(projectId) : 0;

  @override
  late final projects = [
    for (final (id, en, ar, client, clientAr, end, icon) in [
      (
        'clinic',
        'Clinic booking app',
        'تطبيق حجز عيادة',
        'Nour Dental',
        'عيادة نور للأسنان',
        9,
        0xe332,
      ),
      (
        'coffee',
        'Coffee shop website',
        'موقع متجر قهوة',
        'Rukn Coffee',
        'قهوة ركن',
        5,
        0xe8cc,
      ),
      (
        'school',
        'School portal',
        'بوابة مدرسة',
        'Al Amal School',
        'مدرسة الأمل',
        -3,
        0xe406,
      ),
      (
        'studio',
        'Photographer portfolio',
        'معرض أعمال مصوّر',
        'Studio Lama',
        'ستوديو لمى',
        22,
        0xe54c,
      ),
    ])
      Project(
        id: id,
        name: arabic ? ar : en,
        description: id != 'clinic'
            ? ''
            : arabic
            ? 'يحجز المرضى مواعيدهم ويؤكدونها من الهاتف.'
            : 'Patients book, move and confirm appointments from their phone.',
        customer: arabic ? clientAr : client,
        endDate: _day(end),
        coverType: Project.coverIcon,
        icon: icon,
      ),
  ];

  late final _tasks = [
    for (final (i, (project, en, ar, type, status, due, paid)) in [
      (
        'clinic',
        'Appointment confirmation screen',
        'شاشة تأكيد الموعد',
        'newFeature',
        'inProgress',
        0,
        false,
      ),
      (
        'coffee',
        'Send the revised contract',
        'إرسال العقد المعدل',
        'bug',
        'toDo',
        -2,
        false,
      ),
      (
        'clinic',
        'Weekly review call',
        'مكالمة المراجعة الأسبوعية',
        'meeting',
        'toDo',
        0,
        false,
      ),
      (
        'school',
        'Speed up the search',
        'تحسين سرعة البحث',
        'enhancement',
        'toDo',
        0,
        false,
      ),
      (
        'coffee',
        'Prepare the menu page',
        'تجهيز صفحة القائمة',
        'newFeature',
        'toDo',
        0,
        false,
      ),
      (
        'clinic',
        'Design the home screen',
        'تصميم الشاشة الرئيسية',
        'newFeature',
        'done',
        -1,
        true,
      ),
      (
        'coffee',
        'Set up the domain',
        'ربط النطاق',
        'newFeature',
        'done',
        -4,
        false,
      ),
      (
        'studio',
        'Choose the photo gallery layout',
        'اختيار شكل معرض الصور',
        'newFeature',
        'toDo',
        6,
        false,
      ),
    ].indexed)
      ProjectTask(
        id: '$i',
        projectId: project,
        name: arabic ? ar : en,
        details: arabic
            ? 'حسب الاتفاق مع العميل.'
            : 'As agreed with the client.',
        attachments: const [],
        startDate: _day(due, 16),
        endDate: type == 'meeting' ? null : _day(due),
        type: type,
        status: status,
        isCompleted: status == 'done',
        isPaid: paid,
        cost: 120.0 + i * 40,
        currency: 'USD',
        hourlyRate: i == 0 ? 60 : 0,
        estimatedTime: i == 0
            ? 3
            : i == 5
            ? 2
            : i == 3
            ? 10
            : i == 1
            ? 4.3
            : i == 7
            ? 3
            : 0,
        timeSpentInSeconds: i == 0
            ? 5050
            : i == 1
            ? 1800
            : i == 5
            ? 9000
            : 0,
        isTimerRunning: i == 0,
        subTasks: i == 0 || i == 4
            ? const [
                {'title': 'A', 'isDone': true},
                {'title': 'B', 'isDone': false},
              ]
            : const [],
      ),
  ];

  @override
  int get totalTasksCount => 9;
  @override
  int get completedTasksCount => 3;
  @override
  int get pendingTasksCount => 5;
  @override
  int get inProgressTasksCount => 1;

  @override
  Future<void> loadTasks(String projectId) async {}

  @override
  List<ProjectMember> getMembers(String projectId) => [
    if (projectId == 'clinic')
      for (final (name, nameAr, color) in const [
        ('Omar Said', 'عمر سعيد', 0xFF6366F1),
        ('Laila Adel', 'ليلى عادل', 0xFFF97316),
      ])
        ProjectMember(
          id: name,
          projectId: projectId,
          name: arabic ? nameAr : name,
          color: color,
        ),
  ];

  @override
  List<ProjectTask> getTasks(String projectId) =>
      _tasks.where((t) => t.projectId == projectId).toList();

  @override
  Future<void> updateTask(ProjectTask task) async {
    _tasks[_tasks.indexWhere((t) => t.id == task.id)] = task;
    notifyListeners();
  }
}

class _Income extends IncomeProvider {
  _Income(this.arabic);
  final bool arabic;

  @override
  late final categories = [
    IncomeCategory(
      id: 'work',
      name: arabic ? 'مشاريع' : 'Projects',
      color: 0xFF14B8A6,
      icon: CupertinoIcons.briefcase.codePoint,
      isDefault: true,
    ),
    IncomeCategory(
      id: 'support',
      name: arabic ? 'دعم ومتابعة' : 'Support',
      color: 0xFF6366F1,
      icon: CupertinoIcons.tag.codePoint,
    ),
  ];

  @override
  late final incomes = [
    for (var i = 0; i < 5; i++)
      Income(
        id: 'i$i',
        title: arabic ? 'دفعة من العميل ${i + 1}' : 'Client payment ${i + 1}',
        amount: 900.0 - i * 120,
        date: _day(-i * 24),
        categoryId: i.isEven ? 'work' : 'support',
        paymentMethodId: 'bank',
        currency: 'USD',
      ),
  ];
}

class _Expenses extends ExpensesProvider {
  _Expenses(this.arabic);
  final bool arabic;

  @override
  late final categories = [
    ExpenseCategory(
      id: 'tools',
      name: arabic ? 'أدوات وبرامج' : 'Tools',
      color: 0xFFF59E0B,
      icon: CupertinoIcons.tag.codePoint,
      isDefault: true,
    ),
    ExpenseCategory(
      id: 'hosting',
      name: arabic ? 'استضافة' : 'Hosting',
      color: 0xFFEF4444,
      icon: CupertinoIcons.tag.codePoint,
    ),
  ];

  @override
  late final expenses = [
    for (var i = 0; i < 4; i++)
      Expense(
        id: 'e$i',
        title: arabic ? 'اشتراك أدوات ${i + 1}' : 'Tools subscription ${i + 1}',
        amount: 60.0 + i * 45,
        date: _day(-i * 28),
        categoryId: i.isEven ? 'tools' : 'hosting',
        currency: 'USD',
      ),
  ];
}

class _Wallet extends WalletProvider {
  _Wallet(this.arabic);
  final bool arabic;

  @override
  late final paymentMethods = [
    PaymentMethod(
      id: 'bank',
      name: arabic ? 'البنك' : 'Bank',
      color: 0xFF14B8A6,
      icon: 0xeacc,
      type: PaymentMethodType.bank,
    ),
    PaymentMethod(
      id: 'cash',
      name: arabic ? 'نقدي' : 'Cash',
      color: 0xFFF59E0B,
      icon: 0xe8cc,
    ),
  ];

  @override
  double balanceFor(
    PaymentMethod method, {
    required SettingsProvider settings,
  }) => method.id == 'bank' ? 2640 : 415.5;
}

class _Notes extends StickyNotesProvider {
  _Notes(this.arabic);
  final bool arabic;

  @override
  late final notes = [
    for (final (i, (ar, en)) in [
      (
        'تجديد الاستضافة قبل نهاية الشهر',
        'Renew the hosting before the month ends',
      ),
      ('أفكار للواجهة: ألوان أهدأ', 'Interface ideas: calmer colours'),
    ].indexed)
      StickyNote(
        id: '$i',
        content: arabic ? ar : en,
        colorIndex: i,
        isImportant: i == 0,
        createdAt: _day(-1),
        updatedAt: _day(-1),
      ),
  ];
}
