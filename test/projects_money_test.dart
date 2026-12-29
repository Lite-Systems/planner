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
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/money/widgets/awaiting_payment.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/widgets/project_card.dart';
import 'package:planner/screens/projects/widgets/project_groups.dart';
import 'package:planner/screens/settings/payment_methods_screen.dart';
import 'package:planner/screens/settings/wallet_editor_screen.dart';
import 'package:planner/screens/shell/app_shell.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planner/core/widgets/app_alert.dart';

const _captureKey = ValueKey('capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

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
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
    await (FontLoader(
          'packages/font_awesome_flutter/FontAwesomeSolid',
        )..addFont(
          rootBundle.load(
            'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Solid-900.otf',
          ),
        ))
        .load();
  });

  test('projects go by end date, then undated, then archived', () {
    final projects = _Projects().projects;
    List<Object?> describe(List<ProjectGroup> groups) => [
      for (final (:heading, :projects) in groups) ...[
        ?heading,
        for (final project in projects) project.id,
      ],
    ];
    expect(describe(groupProjects(projects, byDate: true)), [
      'late', 'alpha', 'beta', 'nextYear', //
      'noEndDate', 'undatedA', 'undatedB', //
      'archived', 'old',
    ]);

    final byName = groupProjects(projects, byDate: false).single;
    expect(byName.heading, isNull);
    expect(byName.projects, hasLength(projects.length));
    expect(byName.projects.first.name, 'Accounting app');
    for (final byDate in [true, false]) {
      expect(groupProjects(const [], byDate: byDate), isEmpty);
    }
  });

  test('awaiting payment is finished, priced, unpaid work, oldest first', () {
    final projects = _Projects();
    expect(
      tasksAwaitingPayment(
        projects.projects.expand((p) => projects.getTasks(p.id)),
      ).map((t) => t.id),
      ['pay3', 'pay2', 'pay1', 'pay4'],
    );
  });

  for (final (width, language, scale, dark) in [
    (320.0, 'en', 1.6, false),
    (390.0, 'ar', 1.0, false),
    (390.0, 'en', 1.0, true),
    (768.0, 'ar', 1.6, true),
    (1440.0, 'en', 1.0, false),
    (1440.0, 'ar', 1.0, true),
  ]) {
    final name = '${width.toInt()}-$language-$scale';
    testWidgets('projects, project page and Money fit $name', (tester) async {
      await _pump(
        tester,
        width: width,
        language: language,
        scale: scale,
        dark: dark,
      );
      Future<void> scrollThrough(String reason) async {
        for (var i = 0; i < 6; i++) {
          final scrolls = find.byType(Scrollable).hitTestable();
          await tester.drag(scrolls.last, const Offset(0, -600));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: reason);
        }
      }

      await _open(tester, 'nav-projects');
      expect(tester.takeException(), isNull);
      await _capture(tester, 'rich-projects-$name');
      await _open(tester, 'project-late');
      expect(tester.takeException(), isNull);
      await _capture(tester, 'rich-project-$name');
      // The whole name is on the page, once in full.
      expect(find.byKey(const ValueKey('project-title')), findsOneWidget);
      await scrollThrough('project');

      await _open(tester, 'nav-money');
      expect(tester.takeException(), isNull);
      await _capture(tester, 'rich-money-$name');
      await tester.ensureVisible(find.byKey(const ValueKey('mark-paid-pay3')));
      await tester.pumpAndSettle();
      await _open(tester, 'mark-paid-pay3');
      expect(find.byKey(const ValueKey('wallet-sheet')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'rich-wallets-$name');
      await _open(tester, 'pay-into-cash');
      await scrollThrough('money');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('sorting and searching keep the right projects', (tester) async {
    await _pump(tester, width: 390);
    await _open(tester, 'nav-projects');
    double top(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('project-$id'))).dy;
    expect(top('late'), lessThan(top('alpha')));
    await _open(tester, 'project-sort');
    // By name, "Accounting app" comes before the overdue project.
    expect(top('alpha'), lessThan(top('beta')));
    expect(find.text('No end date'), findsNothing);
    await tester.enterText(find.byType(CupertinoSearchTextField), 'beta');
    await tester.pumpAndSettle();
    expect(find.byType(ProjectCard), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a change in one project leaves the other cards alone', (
    tester,
  ) async {
    final projects = await _pump(tester, width: 1440);
    await _open(tester, 'nav-projects');
    Finder part(String id, Type type) => find.descendant(
      of: find.byKey(ValueKey('project-$id')),
      matching: find.byType(type),
    );
    final alpha = tester.widget(part('alpha', AppProgressBar));
    final beta = tester.widget(part('beta', AppProgressBar));

    // Nothing the cards show has changed.
    projects.touch();
    await tester.pump();
    expect(tester.widget(part('alpha', AppProgressBar)), same(alpha));

    await projects.updateTask(
      projects.getTasks('alpha').first.copyWith(status: 'done'),
    );
    await tester.pump();
    expect(tester.widget(part('alpha', AppProgressBar)), isNot(same(alpha)));
    expect(tester.widget(part('beta', AppProgressBar)), same(beta));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Mark paid asks for the wallet and pays once', (tester) async {
    final projects = await _pump(tester, width: 390);
    await _open(tester, 'nav-money');
    final total = find.byKey(const ValueKey('awaiting-total'));
    expect(tester.widget<Text>(total).data, 'USD 1700.00');

    // Closing the sheet changes nothing.
    await _open(tester, 'mark-paid-pay3');
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wallet-sheet')), findsNothing);
    expect(projects.saved, isEmpty);

    await _open(tester, 'mark-paid-pay3');
    await _open(tester, 'pay-into-cash');
    expect(projects.saved, hasLength(1));
    expect(projects.saved.single.id, 'pay3');
    expect(projects.saved.single.isPaid, isTrue);
    expect(projects.saved.single.paymentMethodId, 'cash');
    expect(find.byKey(const ValueKey('awaiting-pay3')), findsNothing);
    expect(tester.widget<Text>(total).data, 'USD 1400.00');

    await projects.markTaskPaid('pay3', 'late', 'bank');
    expect(projects.saved, hasLength(1), reason: 'Already paid.');

    // The row itself opens the task.
    await tester.tap(find.text('Task pay2'));
    await tester.pumpAndSettle();
    expect(find.byType(AddTaskScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('without wallets Mark paid leads to adding one', (tester) async {
    final projects = await _pump(tester, width: 390, wallets: false);
    await _open(tester, 'nav-money');
    await _open(tester, 'mark-paid-pay3');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('wallet-sheet')),
        matching: find.byType(CupertinoButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PaymentMethodsScreen), findsOneWidget);
    expect(projects.saved, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an invoice uses the project as last edited', (tester) async {
    const printing = MethodChannel('net.nfet.printing');
    final names = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(printing, (
      call,
    ) async {
      if (call.method == 'printPdf') {
        names.add((call.arguments as Map)['name']);
      }
      return 1;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        printing,
        null,
      ),
    );
    final projects = await _pump(tester, width: 390);
    await _open(tester, 'nav-projects');
    await _open(tester, 'project-late');
    projects.rename('late', 'Renamed store');
    await tester.pumpAndSettle();
    expect(find.text('Renamed store'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('print-invoice')));
    // The PDF is rendered on a real isolate.
    for (var i = 0; i < 100 && names.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(names, ['Invoice_Renamed store']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('hidden amounts stay hidden in Awaiting payment', (tester) async {
    await _pump(tester, width: 390, hide: true);
    await _open(tester, 'nav-money');
    expect(find.byType(AwaitingPayment), findsOneWidget);
    await _open(tester, 'mark-paid-pay3');
    final amounts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? '')
        .where((text) => RegExp(r'(USD|EGP|SAR)\s*[0-9]').hasMatch(text));
    expect(amounts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [390.0, 768.0, 1280.0]) {
    testWidgets('More shows its pages beside the menu at ${width.toInt()}', (
      tester,
    ) async {
      await _pump(tester, width: width);
      await _open(tester, 'nav-more');
      final wallet = find.byKey(const ValueKey('wallet-row-bank'));
      final back = find.byKey(const ValueKey('nav-back'));
      final beside = width == 1280;
      expect(wallet, beside ? findsOneWidget : findsNothing);
      for (final (name, title) in [
        ('categories', 'Categories'),
        ('archive', 'Task Archive'),
        ('settings', 'Settings'),
        ('wallets', 'Wallets'),
      ]) {
        await _open(tester, 'more-$name');
        final menu = find.byKey(const ValueKey('more-archive'));
        expect(menu, beside ? findsOneWidget : findsNothing, reason: name);
        expect(back, beside ? findsNothing : findsOneWidget, reason: name);
        expect(find.text(title), findsWidgets);
        // The menu and its page never both show it.
        expect(
          find.byKey(const ValueKey('app-privacy')).evaluate().length,
          lessThanOrEqualTo(1),
        );
        expect(tester.takeException(), isNull, reason: name);
        if (!beside) await _open(tester, 'nav-back');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('a wallet in use shows a notice that closes', (tester) async {
    await _pump(tester, width: 390);
    await _open(tester, 'nav-more');
    await _open(tester, 'more-wallets');
    await _open(tester, 'wallet-row-bank');
    await _open(tester, 'delete-wallet-bank');
    await tester.tap(find.widgetWithText(AppAlertAction, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsOneWidget);
    await tester.tap(find.byType(AppAlertAction));
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsNothing);
    expect(find.byType(WalletEditorScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _open(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

Future<_Projects> _pump(
  WidgetTester tester, {
  required double width,
  String language = 'en',
  double scale = 1,
  bool dark = false,
  bool wallets = true,
  bool hide = false,
}) async {
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'usdToEgp': 50.0,
    'usdToSar': 3.75,
    'lastRatesUpdate': DateTime.now().toString(),
    'isDarkMode': dark,
    'isExpensesEnabled': true,
    'hideAmounts': hide,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = SettingsProvider();
  final projects = _Projects();
  addTearDown(settings.dispose);
  addTearDown(projects.dispose);
  if (hide) await settings.setHideAmounts(true);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider(create: (_) => IncomeProvider()),
        ChangeNotifierProvider(create: (_) => ExpensesProvider()),
        ChangeNotifierProvider<WalletProvider>(create: (_) => _Wallet(wallets)),
        ChangeNotifierProvider(create: (_) => StickyNotesProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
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
  return projects;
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

class _Wallet extends WalletProvider {
  _Wallet(this.filled);
  final bool filled;
  @override
  Future<bool> deletePaymentMethod(String id) async => false;
  @override
  List<PaymentMethod> get paymentMethods => [
    if (filled) ...[
      PaymentMethod(id: 'bank', name: 'Bank', color: 0xFF2E7D32, icon: 0xe8cc),
      PaymentMethod(id: 'cash', name: 'Cash', color: 0xFFF97316, icon: 0xe8cc),
    ],
  ];
  @override
  double balanceFor(
    PaymentMethod method, {
    required SettingsProvider settings,
  }) => 640;
}

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

class _Projects extends ProjectProvider {
  final saved = <ProjectTask>[];

  void rename(String id, String name) {
    final index = projects.indexWhere((p) => p.id == id);
    projects[index] = Project.fromMap({
      ...projects[index].toMap(),
      'name': name,
    });
    notifyListeners();
  }

  @override
  final List<Project> projects = [
    Project(
      id: 'undatedB',
      name: 'Zen garden shop',
      description: 'Waiting for the content',
    ),
    Project(id: 'old', name: 'Old site', description: '', status: 'archived'),
    Project(
      id: 'beta',
      name: 'Beta clinic booking',
      description: '',
      customer: 'Nour Clinic',
      endDate: _day(9),
    ),
    Project(
      id: 'nextYear',
      name: 'Yearly support',
      description: '',
      endDate: _day(400),
    ),
    Project(
      id: 'late',
      name:
          'Online store redesign with a long name that has to stay readable '
          'in full',
      description: 'New catalogue, checkout and delivery tracking.',
      customer: 'Delta Trading',
      endDate: _day(-3),
    ),
    Project(
      id: 'alpha',
      name: 'Accounting app',
      description: '',
      customer: 'Lite Systems',
      endDate: _day(4),
    ),
    Project(id: 'undatedA', name: 'Brand guide', description: ''),
  ];

  late final Map<String, List<ProjectTask>> _tasks = {
    'late': [
      _task('pay1', 'late', cost: 900, done: true, end: -1),
      _task('pay2', 'late', cost: 300, done: true, end: -5),
      _task('pay3', 'late', cost: 300, done: true, end: -9),
      _task('free', 'late', done: true),
      _task('settled', 'late', cost: 12500, done: true, paid: true),
      _task('hidden', 'late', cost: 70, done: true, archived: true),
      for (var i = 0; i < 6; i++) _task('open$i', 'late', cost: 120),
    ],
    'alpha': [_task('a1', 'alpha'), _task('a2', 'alpha', done: true)],
    'beta': [
      _task('b1', 'beta'),
      _task('pay4', 'beta', cost: 200, done: true, end: 0),
    ],
    'undatedA': [_task('u1', 'undatedA', done: true)],
  };

  static ProjectTask _task(
    String id,
    String project, {
    double cost = 0,
    bool done = false,
    bool paid = false,
    bool archived = false,
    int? end,
  }) => ProjectTask(
    id: id,
    projectId: project,
    name: 'Task $id',
    details: '',
    attachments: const [],
    startDate: _day(-20),
    endDate: end == null ? null : _day(end),
    cost: cost,
    currency: 'USD',
    status: done ? 'done' : 'toDo',
    isPaid: paid,
    isArchived: archived,
  );

  void touch() => notifyListeners();
  @override
  Future<void> loadData() async {}
  @override
  Future<void> loadTasks(String projectId) async {}
  @override
  List<ProjectTask> getTasks(String projectId) => _tasks[projectId] ?? const [];
  @override
  Future<void> updateTask(ProjectTask task) async {
    saved.add(task);
    final tasks = _tasks[task.projectId]!;
    tasks[tasks.indexWhere((t) => t.id == task.id)] = task;
    notifyListeners();
  }
}
