// Checks the assistant pages, and writes their review screenshots with:
//
//   flutter test test/assistant_screens_test.dart \
//     --dart-define=DASHBOARD_CAPTURE_DIR=docs/assistant-screenshots
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/agent_service.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_palette.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/agent_run.dart';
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
import 'package:planner/screens/assistant/assistant_run_screen.dart';
import 'package:planner/screens/assistant/assistant_schedules_screen.dart';
import 'package:planner/screens/assistant/assistant_screen.dart';
import 'package:planner/screens/assistant/assistant_settings_screen.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/more/more_screen.dart';
import 'package:planner/screens/projects/widgets/project_dialog.dart';
import 'package:planner/screens/settings/widgets/settings_general_section.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_agent_service.dart';

const _captureKey = ValueKey('assistant-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

late FakeAgentService _service;
late AgentProvider _agent;
late _Projects _projects;
late SettingsProvider _settings;

void main() {
  late Directory root;

  setUpAll(() async {
    if (_captureDirectory.isEmpty) return;
    Future<ByteData> file(String path) async =>
        ByteData.sublistView(await File(path).readAsBytes());
    await (FontLoader('IBM Plex Sans Arabic')
          ..addFont(file('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
          ..addFont(file('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
          ..addFont(file('assets/fonts/IBMPlexSansArabic-SemiBold.ttf')))
        .load();
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    root = await Directory.systemTemp.createTemp('planner_assistant_ui_');
    FlutterSecureStorage.setMockInitialValues({});
    await DatabaseHelper.instance.close();
    await databaseFactory.setDatabasesPath(root.path);
    await DatabaseHelper.instance.switchAccount(null);
    _service = FakeAgentService();
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    await root.delete(recursive: true);
  });

  testWidgets('turn on, connect, ask and stop', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester, const AssistantScreen(), 390, 'en', false);
    expect(find.text('Turn on'), findsOneWidget);
    expect(_service.calls, isEmpty);
    await _tap(tester, 'assistant-turn-on');
    expect(find.text('Connect to the helper'), findsOneWidget);
    await tester.enterText(_key('assistant-code'), '111111');
    await _tap(tester, 'assistant-connect');
    expect(find.textContaining('That code is not right'), findsOneWidget);
    await tester.enterText(_key('assistant-code'), '123456');
    await _tap(tester, 'assistant-connect');
    expect(_key('assistant-question'), findsOneWidget);

    await _tap(tester, 'assistant-ask');
    expect(_service.calls, isNot(contains('start')));
    await tester.enterText(_key('assistant-question'), 'What is late?');
    await _tap(tester, 'assistant-ask', settle: false);
    expect(find.text('Claude Code is working'), findsOneWidget);
    await _tap(tester, 'run-cancel', settle: false);
    expect(_service.finished, isEmpty);
    expect(_key('assistant-question'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('installs the helper in Terminal and goes on by itself', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    _service.offline = true;
    await _pump(tester, const AssistantScreen(), 390, 'en', false, ready: true);
    _service
      ..paired = false
      ..token = null
      ..terminalError = TerminalError.denied;
    await _tap(tester, 'assistant-run-terminal');
    expect(find.textContaining('macOS did not allow it'), findsOneWidget);
    _service.terminalError = TerminalError.failed;
    await _tap(tester, 'assistant-run-terminal');
    expect(
      find.textContaining('folder: ./tool/install_agent_helper.sh'),
      findsOneWidget,
    );
    _service.terminalError = null;
    await _tap(tester, 'assistant-run-terminal');
    expect(find.textContaining('installer is running'), findsOneWidget);
    expect(find.textContaining('macOS did not allow it'), findsNothing);
    expect(_service.calls.where((c) => c == 'terminal-install'), hasLength(3));

    // The helper answers; nobody presses Check again.
    _service.offline = false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Connect to the helper'), findsOneWidget);
    await _tap(tester, 'assistant-new-code');
    expect(_service.calls, contains('terminal-pair'));
    expect(find.text('The new code is in Terminal.'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('add, undo and dismiss suggestions', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(
      tester,
      const AssistantRunScreen(id: 'project'),
      390,
      'en',
      false,
      ready: true,
    );
    await tester.ensureVisible(_key('suggestion-add-s1'));
    await tester.pumpAndSettle();
    await _tap(tester, 'suggestion-add-s1');
    expect(_projects.added.single.id, 's1');
    expect(find.text('Added'), findsOneWidget);
    await _tap(tester, 'suggestion-undo-s1');
    expect(_projects.added, isEmpty);
    await _tap(tester, 'suggestion-add-s1');
    await tester.pump(const Duration(seconds: 7));
    expect(_key('suggestion-undo-s1'), findsNothing);

    await tester.ensureVisible(_key('suggestion-dismiss-s2'));
    await tester.pumpAndSettle();
    await _tap(tester, 'suggestion-dismiss-s2');
    expect(find.text('Dismissed'), findsOneWidget);
    expect(_projects.added, hasLength(1));
    await tester.pump(const Duration(seconds: 7));
    await _close(tester);
  });

  testWidgets('edit opens the task form filled in', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(
      tester,
      const AssistantRunScreen(id: 'project'),
      390,
      'en',
      false,
      ready: true,
    );
    await tester.ensureVisible(_key('suggestion-edit-s1'));
    await tester.pumpAndSettle();
    await _tap(tester, 'suggestion-edit-s1');
    await tester.enterText(
      find.widgetWithText(CupertinoTextField, 'Fix the failing Android build'),
      'Fix Android first',
    );
    await _tap(tester, 'form-save');
    expect(_projects.added.single.id, 's1');
    expect(_projects.added.single.name, 'Fix Android first');
    expect(find.text('Added'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('hidden amounts cover a result until it is shown', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(
      tester,
      const AssistantRunScreen(id: 'brief'),
      390,
      'en',
      false,
      ready: true,
      hideAmounts: true,
    );
    expect(find.textContaining('1,200'), findsNothing);
    await _tap(tester, 'run-show');
    expect(find.textContaining('1,200', findRichText: true), findsOneWidget);
    await _close(tester);
  });

  testWidgets('results stay readable on a phone', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester, const AssistantScreen(), 390, 'en', false, ready: true);
    expect(find.text('The assistant runs on your Mac'), findsOneWidget);
    expect(find.text('Release is close, Android is stuck'), findsOneWidget);
    expect(_service.calls, isEmpty);
    await _close(tester);
  });

  testWidgets('More shows the assistant beside its menu', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester, const MoreScreen(), 1280, 'en', false, ready: true);
    await _tap(tester, 'more-assistant');
    expect(_key('assistant-question'), findsOneWidget);
    expect(_key('more-wallets'), findsOneWidget);
    expect(_key('app-privacy'), findsOneWidget);
    await _capture(tester, 'more-1280-en-light');
    await _tap(tester, 'assistant-settings');
    expect(_key('more-wallets'), findsNothing);
    await _tap(tester, 'nav-back');
    expect(_key('assistant-question'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('Today shows the latest results', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester, const HomeScreen(), 1280, 'en', false, ready: true);
    expect(_key('assistant-home'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('assistant-brief-card'),
        matching: find.text('Start with the Android build'),
      ),
      findsOneWidget,
    );
    expect(_key('home-run-project'), findsOneWidget);
    expect(_key('home-run-failed'), findsOneWidget);
    expect(_key('assistant-home-brief'), findsOneWidget);

    await _tap(tester, 'home-run-project');
    expect(find.byType(AssistantRunScreen), findsOneWidget);
    await _tap(tester, 'nav-back');
    await _tap(tester, 'assistant-home-all');
    expect(_key('assistant-question'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('the Today results fit 320 with large text', (tester) async {
    for (final language in ['en', 'ar']) {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await _pump(
        tester,
        const HomeScreen(),
        320,
        language,
        false,
        ready: true,
        scale: 1.6,
      );
      await tester.scrollUntilVisible(
        _key('assistant-home-brief'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull, reason: language);
      await _capture(tester, 'large-today-results-$language');
      await _close(tester);
    }
  });

  testWidgets('Today features the newest result without a brief', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester, const HomeScreen(), 1280, 'en', false, ready: true);
    await tester.runAsync(() => _agent.deleteRun('brief'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: _key('assistant-brief-card'),
        matching: find.text('Release is close, Android is stuck'),
      ),
      findsOneWidget,
    );
    expect(_key('assistant-home-ask'), findsNothing);
    await _close(tester);
  });

  testWidgets('hidden amounts cover results on Today', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(
      tester,
      const HomeScreen(),
      1280,
      'en',
      false,
      ready: true,
      hideAmounts: true,
    );
    expect(_key('assistant-home'), findsOneWidget);
    for (final text in [
      'Start with the Android build',
      '1,200',
      'Release is close',
      'Which client',
    ]) {
      expect(find.textContaining(text), findsNothing, reason: text);
    }
    await _tap(tester, 'home-run-failed');
    expect(find.byType(AssistantRunScreen), findsOneWidget);
    expect(find.textContaining('Which client'), findsNothing);
    await _close(tester);
  });

  testWidgets('a Mac offers to set up the assistant until dismissed', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester, const HomeScreen(), 1280, 'en', false);
    expect(_key('assistant-home-setup'), findsOneWidget);
    await _capture(tester, 'today-setup-1280-en-light');
    await _tap(tester, 'assistant-home-dismiss');
    expect(_key('assistant-home-setup'), findsNothing);
    expect(_settings.assistantPromptHidden, isTrue);
    await _close(tester);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester, const HomeScreen(), 390, 'en', false);
    expect(_key('assistant-home-setup'), findsNothing);
    expect(_key('assistant-home'), findsNothing);
    await _close(tester);
  });

  for (final (width, language, dark) in [
    (390.0, 'en', false),
    (320.0, 'ar', true),
    (1280.0, 'en', false),
  ]) {
    testWidgets('the primary color is picked and saved at $width', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await _pump(
        tester,
        const CupertinoPageScaffold(
          child: SingleChildScrollView(child: SettingsGeneralSection()),
        ),
        width,
        language,
        dark,
      );
      await _tap(tester, 'primary-color');
      expect(tester.takeException(), isNull);
      await _tap(tester, 'primary-color-#E11D48');
      expect(_settings.primaryColor.toARGB32(), 0xFFE11D48);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('primaryColor'), 0xFFE11D48);
      final reopened = SettingsProvider();
      await tester.pump();
      expect(reopened.primaryColor.toARGB32(), 0xFFE11D48);
      reopened.dispose();
      await _capture(tester, 'primary-color-${width.toInt()}-$language');

      await tester.ensureVisible(_key('primary-color-hex'));
      await tester.enterText(_key('primary-color-hex'), '#0EA5E9');
      await tester.pumpAndSettle();
      expect(_settings.primaryColor.toARGB32(), 0xFF0EA5E9);
      expect(
        AppColors.primary(tester.element(find.byType(SettingsGeneralSection))),
        AppPalette(
          const Color(0xFF0EA5E9),
        ).of(dark ? Brightness.dark : Brightness.light).primary,
      );

      await tester.ensureVisible(_key('primary-color-reset'));
      await _tap(tester, 'primary-color-reset');
      expect(_settings.primaryColor.toARGB32(), 0xFF4F46E5);
      await _tap(tester, 'primary-color-done');
      expect(_key('primary-color-preview'), findsNothing);
      await _close(tester);
    });
  }

  testWidgets('notifications are switched in the assistant settings', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(
      tester,
      const AssistantSettingsScreen(),
      390,
      'en',
      false,
      ready: true,
    );
    await tester.ensureVisible(_key('assistant-notify-project'));
    await tester.pumpAndSettle();
    await _tap(tester, 'assistant-notify-project');
    expect(_agent.notifiesAbout(AgentNotice.project), isFalse);
    await tester.ensureVisible(_key('assistant-notify'));
    await tester.pumpAndSettle();
    await _tap(tester, 'assistant-notify');
    expect(_agent.notifies, isFalse);
    expect(_key('assistant-notify-project'), findsNothing);
    await _close(tester);
  });

  testWidgets('pages fit 320 with large text', (tester) async {
    for (final (name, page) in [
      ('intro', const AssistantScreen()),
      ('assistant', const AssistantScreen()),
      ('result', const AssistantRunScreen(id: 'project')),
      ('failed', const AssistantRunScreen(id: 'failed')),
      ('schedules', const AssistantSchedulesScreen()),
      ('settings', const AssistantSettingsScreen()),
      ('install', const AssistantScreen()),
      ('today', const HomeScreen()),
    ]) {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      _service.offline = name == 'install';
      await _pump(
        tester,
        page,
        320,
        'en',
        false,
        ready: name != 'intro',
        scale: 1.6,
      );
      expect(tester.takeException(), isNull, reason: name);
      await _capture(tester, 'large-$name');
      await _close(tester);
    }
  });

  for (final width in [390.0, 768.0, 1280.0]) {
    for (final (language, dark) in [('en', false), ('ar', true)]) {
      final name = '${width.toInt()}-$language-${dark ? 'dark' : 'light'}';
      testWidgets('pages fit $name', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        Future<void> page(
          String title,
          Widget page, {
          bool ready = true,
        }) async {
          await _pump(tester, page, width, language, dark, ready: ready);
          expect(tester.takeException(), isNull, reason: title);
          await _capture(tester, '$title-$name');
          await _close(tester);
          debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        }

        await page('intro', const AssistantScreen(), ready: false);
        await page('assistant', const AssistantScreen());
        await page('result', const AssistantRunScreen(id: 'project'));
        await page('schedules', const AssistantSchedulesScreen());
        await page('settings', const AssistantSettingsScreen());
        await page('today', const HomeScreen());
        _service.offline = true;
        await page('install', const AssistantScreen());
        _service.offline = false;
        await _pump(
          tester,
          const AssistantSchedulesScreen(),
          width,
          language,
          dark,
          ready: true,
        );
        await _tap(tester, 'schedule-add');
        expect(tester.takeException(), isNull);
        await _capture(tester, 'schedule-form-$name');
        await _close(tester);
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        await _pump(
          tester,
          Builder(
            builder: (context) => CupertinoButton(
              key: const ValueKey('open'),
              onPressed: () => ProjectDialog.show(
                context,
                project: _projects.projects.first,
              ),
              child: const Text('open'),
            ),
          ),
          width,
          language,
          dark,
          ready: true,
        );
        await _tap(tester, 'open');
        await tester.enterText(_key('project-repositories'), 'owner/site');
        await _tap(tester, 'project-repositories-check');
        expect(tester.takeException(), isNull);
        await _capture(tester, 'project-form-$name');
        await _close(tester);
      });
    }
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key, {bool settle = true}) async {
  await tester.tap(_key(key));
  // Database calls finish outside the test's own clock.
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (settle) await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  debugDefaultTargetPlatformOverride = null;
}

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  double width,
  String language,
  bool dark, {
  bool ready = false,
  bool hideAmounts = false,
  double scale = 1,
}) async {
  final arabic = language == 'ar';
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'isDarkMode': dark,
    'hideAmounts': hideAmounts,
    if (ready) 'assistantOn:guest': true,
  });
  FlutterSecureStorage.setMockInitialValues({
    if (ready) 'planner.assistant.token': 'token',
  });
  _service
    ..paired = ready
    ..token = ready ? 'token' : null;
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    for (final run in ready ? _runs(arabic) : const <AgentRun>[]) {
      await DatabaseHelper.instance.setAccountPreference(
        'agentRun:${run.id}',
        run.toMap(),
      );
    }
    if (ready) {
      await DatabaseHelper.instance.setAccountPreference('agentSchedule:s', {
        'id': 's',
        'kind': 'project',
        'days': [1, 4],
        'minutes': 540,
        'projectIds': ['p'],
      });
    }
  });
  _projects = _Projects(arabic);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => _settings = SettingsProvider()),
        ChangeNotifierProvider<ProjectProvider>(create: (_) => _projects),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => IncomeProvider()),
        ChangeNotifierProvider(create: (_) => ExpensesProvider()),
        ChangeNotifierProvider<StickyNotesProvider>(create: (_) => _Notes()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(
          lazy: false,
          create: (context) => _agent = AgentProvider(
            projects: context.read(),
            settings: context.read(),
            income: context.read(),
            expenses: context.read(),
            wallets: context.read(),
            notes: context.read(),
            locale: context.read(),
            service: _service,
          ),
        ),
      ],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        startLocale: Locale(language),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: Builder(
          builder: (context) {
            final palette = AppPalette(
              context.select<SettingsProvider, Color>((s) => s.primaryColor),
            );
            return CupertinoApp(
              debugShowCheckedModeBanner: false,
              theme: dark
                  ? AppThems.darkTheme(palette)
                  : AppThems.lightTheme(palette),
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              scrollBehavior: const AppScrollBehavior(),
              builder: (context, child) => RepaintBoundary(
                key: _captureKey,
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: scale,
                  maxScaleFactor: scale,
                  child: AppPaletteScope(
                    palette: palette,
                    child: AppLayoutHost(child: child!),
                  ),
                ),
              ),
              home: page,
            );
          },
        ),
      ),
    ),
  );
  while (!_settings.areSettingsLoaded) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  await tester.runAsync(() => _agent.loadData());
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (_captureDirectory.isEmpty) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_captureKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(_captureDirectory).create(recursive: true);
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

List<AgentRun> _runs(bool arabic) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 0, 1);
  return [
    AgentRun(
      id: 'brief',
      kind: AgentRunKind.brief,
      agent: 'claude',
      createdAt: today,
      title: arabic
          ? 'ابدأ بإصلاح نسخة أندرويد'
          : 'Start with the Android build',
      summary: arabic
          ? '## ابدأ بهذا\n- **إصلاح نسخة أندرويد** لأن الإصدار غدًا.\n'
                '## الأموال\n- ينتظر الدفع **1,200 دولار** من شركة النور.'
          : '## Start here\n- **Fix the Android build**, because the release '
                'is tomorrow.\n## Money\n- **1,200 USD** is waiting at Acme.',
    ),
    AgentRun(
      id: 'project',
      kind: AgentRunKind.project,
      agent: 'cursor',
      createdAt: today.subtract(const Duration(hours: 5)),
      projectIds: const ['p'],
      title: arabic
          ? 'الإصدار قريب وأندرويد متوقف'
          : 'Release is close, Android is stuck',
      summary: arabic
          ? 'اكتملت 8 من 12 مهمة.\n## ما تقدّم\n- دُمج '
                '[طلب الدمج 42](https://github.com/owner/site/pull/42) لصفحة '
                'الدفع.\n## ما تعطّل\n- فحوصات أندرويد تفشل منذ يومين.\n'
                '## الخطوات التالية\n1. إصلاح النسخة.\n2. إرسالها إلى العميل.'
          : '8 of 12 tasks are done.\n## What moved\n- '
                '[Pull request 42](https://github.com/owner/site/pull/42) for '
                'the checkout page was merged.\n## What is stuck\n- Android '
                'checks have failed for two days.\n## Next steps\n1. Fix the '
                'build.\n2. Send it to the client.',
      suggestions: [
        AgentSuggestion(
          id: 's1',
          isTask: true,
          projectId: 'p',
          name: arabic
              ? 'إصلاح نسخة أندرويد المتعطلة'
              : 'Fix the failing Android build',
          details: arabic
              ? 'فشلت آخر ثلاثة فحوصات، والإصدار ينتظرها.'
              : 'The last three checks failed, and the release waits for them.',
          dueDate: today.add(const Duration(days: 1)),
        ),
        AgentSuggestion(
          id: 's2',
          isTask: false,
          name: arabic
              ? 'اسأل العميل عن الشعار'
              : 'Ask the client for the logo',
        ),
      ],
    ),
    AgentRun(
      id: 'failed',
      kind: AgentRunKind.ask,
      agent: 'opencode',
      createdAt: today.subtract(const Duration(days: 1)),
      status: 'failed',
      error: 'limit',
      question: arabic
          ? 'أي عميل متأخر في الدفع؟'
          : 'Which client is late with payment?',
    ),
  ];
}

class _Projects extends ProjectProvider {
  _Projects(this.arabic);

  final bool arabic;
  final added = <ProjectTask>[];

  @override
  late final List<Project> projects = [
    Project(
      id: 'p',
      name: arabic ? 'متجر النور' : 'Acme store',
      description: '',
    ),
    Project(
      id: 'q',
      name: arabic ? 'تطبيق الحجز' : 'Booking app',
      description: '',
    ),
  ];

  late final _task = ProjectTask(
    id: 't',
    projectId: 'p',
    name: arabic ? 'مراجعة صفحة الدفع' : 'Review the checkout page',
    details: '',
    attachments: const [],
    startDate: DateTime.now(),
    endDate: DateTime.now(),
    cost: 40,
  );

  @override
  List<ProjectTask> getTasks(String projectId) =>
      projectId == 'p' ? [_task, ...added] : const [];
  @override
  Future<void> loadTasks(String projectId) async {}
  @override
  Future<void> loadData() async {}
  @override
  Future<void> addTask(ProjectTask task) async {
    added.add(task);
    notifyListeners();
  }

  @override
  Future<void> deleteTask(String taskId, String projectId) async {
    added.removeWhere((task) => task.id == taskId);
    notifyListeners();
  }
}

class _Notes extends StickyNotesProvider {
  @override
  List<StickyNote> get notes => const [];
}
