import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/morning_brief_service.dart';
import 'package:planner/core/services/notification_service.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/morning_brief.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/widgets/morning_brief_card.dart';
import 'package:planner/screens/settings/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A Wednesday.
final _day = DateTime(2026, 10, 21);

ProjectTask _task(
  String name, {
  DateTime? start,
  DateTime? end,
  String type = 'newFeature',
  bool done = false,
  bool paid = false,
  bool archived = false,
  bool running = false,
  double cost = 0,
}) => ProjectTask(
  id: name,
  projectId: 'p',
  name: name,
  details: '',
  attachments: [],
  startDate: start ?? DateTime(2026, 10, 1),
  endDate: end,
  type: type,
  cost: cost,
  isCompleted: done,
  isPaid: paid,
  isArchived: archived,
  isTimerRunning: running,
);

class _Projects extends ProjectProvider {
  _Projects(this.tasks);
  List<ProjectTask> tasks;
  @override
  List<Project> get projects => [
    Project(id: 'p', name: 'Work', description: ''),
  ];
  @override
  List<ProjectTask> getTasks(String projectId) => tasks;
  void replace(List<ProjectTask> value) {
    tasks = value;
    notifyListeners();
  }
}

/// Waits for the constructor's own load; a second one would race it.
Future<SettingsProvider> _loadedSettings() async {
  final settings = SettingsProvider();
  while (!settings.areSettingsLoaded) {
    await Future<void>.delayed(Duration.zero);
  }
  return settings;
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget child,
  required SettingsProvider settings,
  required ProjectProvider projects,
  String language = 'en',
  double width = 390,
  double scale = 1,
}) async {
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<ProjectProvider>.value(value: projects),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: EasyLocalization(
        key: ValueKey(language),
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
              child: child!,
            ),
            home: AppLayoutHost(child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('buildMorningBrief', () {
    test('sorts tasks into the brief and skips archived and settled ones', () {
      final brief = buildMorningBrief(
        now: _day.add(const Duration(hours: 8)),
        tasks: [
          _task('late', end: DateTime(2026, 10, 20)),
          _task('due', end: _day),
          _task('done today', end: _day, done: true),
          _task('tomorrow', end: DateTime(2026, 10, 22)),
          _task('pm', type: 'meeting', start: DateTime(2026, 10, 21, 15)),
          _task('am', type: 'meeting', start: DateTime(2026, 10, 21, 10)),
          _task('timer', running: true),
          _task('unpaid', done: true, cost: 50),
          _task('paid', done: true, cost: 50, paid: true),
          _task('free', done: true),
          _task('old', end: _day, archived: true, running: true),
        ],
      );
      List<String> names(List<ProjectTask> tasks) => [
        for (final task in tasks) task.name,
      ];
      expect(names(brief.agenda), ['late', 'am', 'pm', 'due']);
      expect(names(brief.runningTimers), ['timer']);
      expect(names(brief.awaitingPayment), ['unpaid']);
    });

    test('a day with only undated or future work is empty', () {
      final brief = buildMorningBrief(
        now: _day,
        tasks: [
          _task('someday'),
          _task('later', end: DateTime(2026, 11, 1)),
        ],
      );
      expect(brief.isEmpty, isTrue);
    });
  });

  group('nextBriefTimes', () {
    const all = {1, 2, 3, 4, 5, 6, 7};

    test('moves today to next week once its time has passed', () {
      final before = nextBriefTimes(
        now: DateTime(2026, 10, 21, 7, 59),
        days: all,
        minutes: 480,
      );
      expect(before.first, DateTime(2026, 10, 21, 8));
      expect(before, hasLength(7));
      final after = nextBriefTimes(
        now: DateTime(2026, 10, 21, 8),
        days: all,
        minutes: 480,
      );
      expect(after.first, DateTime(2026, 10, 22, 8));
      expect(after.last, DateTime(2026, 10, 28, 8));
      expect(after, hasLength(7));
    });

    test('keeps chosen days only, across a year end', () {
      expect(
        nextBriefTimes(
          now: DateTime(2026, 12, 30, 9),
          days: {DateTime.friday, DateTime.monday},
          minutes: 450,
        ),
        [DateTime(2027, 1, 1, 7, 30), DateTime(2027, 1, 4, 7, 30)],
      );
    });
  });

  test('settings keep one day selected and survive a reload', () async {
    final settings = await _loadedSettings();
    expect(settings.morningBriefDays, {1, 2, 3, 4, 5});
    expect(settings.morningBriefMinutes, 480);
    for (final day in [1, 2, 3, 4, 5]) {
      await settings.toggleMorningBriefDay(day);
    }
    expect(settings.morningBriefDays, {5});
    await settings.toggleMorningBriefDay(7);
    await settings.setMorningBriefMinutes(405);
    await settings.dismissMorningBrief(DateTime(2026, 10, 23));

    final reloaded = await _loadedSettings();
    expect(reloaded.morningBriefDays, {5, 7});
    expect(reloaded.morningBriefMinutes, 405);
    expect(reloaded.showsMorningBrief(DateTime(2026, 10, 23, 20)), isFalse);
    expect(reloaded.showsMorningBrief(DateTime(2026, 10, 25)), isTrue);
    expect(reloaded.showsMorningBrief(DateTime(2026, 10, 26)), isFalse);
  });

  testWidgets(
    'schedules chosen days, hides details behind app lock, and cancels',
    (tester) async {
      MacOSFlutterLocalNotificationsPlugin.registerWith();
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      const timezone = MethodChannel('flutter_timezone');
      messenger.setMockMethodCallHandler(notifications, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      messenger.setMockMethodCallHandler(
        timezone,
        (_) async => {'identifier': 'Africa/Cairo'},
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(notifications, null);
        messenger.setMockMethodCallHandler(timezone, null);
      });
      Map<int, String> scheduled() {
        final pending = <int, String>{};
        for (final call in calls) {
          if (call.method == 'zonedSchedule') {
            final args = call.arguments as Map;
            pending[args['id'] as int] = args['body'] as String;
          } else if (call.method == 'cancel') {
            final args = call.arguments;
            pending.remove(args is Map ? args['id'] : args);
          } else if (call.method == 'cancelAll') {
            pending.clear();
          }
        }
        return pending;
      }

      final now = DateTime.now();
      final settings = SettingsProvider();
      final projects = _Projects([
        _task('Secret', end: now.subtract(const Duration(days: 2)), cost: 987),
        _task('Bill', done: true, cost: 654),
      ]);
      await _pump(
        tester,
        settings: settings,
        projects: projects,
        child: const SizedBox(),
      );
      final service = MorningBriefService(
        settings: settings,
        projects: projects,
        locale: LocaleProvider(),
      );
      projects.replace(projects.tasks);
      await tester.pump(const Duration(milliseconds: 350));
      expect(calls, isEmpty, reason: 'Nothing runs before data is loaded.');

      await service.refresh();
      expect(scheduled().keys, unorderedEquals([-1, -2, -3, -4, -5]));
      expect(scheduled().values.toSet(), {'Overdue: 1 · Awaiting payment: 1'});

      // Unchanged data does not touch the notifications again.
      final before = calls.length;
      projects.replace(projects.tasks);
      await tester.pump(const Duration(milliseconds: 350));
      expect(calls, hasLength(before));

      // Reloading data clears everything; a refresh restores the briefs.
      await NotificationService().cancelAllTaskReminders();
      expect(scheduled(), isEmpty);
      await service.refresh();
      expect(scheduled(), hasLength(5));

      await settings.setBiometricEnabled(true);
      await tester.pump(const Duration(milliseconds: 350));
      expect(scheduled().values.toSet(), {'Your brief for today is ready'});

      projects.replace([]);
      await tester.pump(const Duration(milliseconds: 350));
      expect(scheduled(), isEmpty, reason: 'Empty days stay quiet.');

      projects.replace([_task('Timer', running: true)]);
      await tester.pump(const Duration(milliseconds: 350));
      expect(scheduled(), hasLength(5));
      await settings.setMorningBriefEnabled(false);
      await tester.pump(const Duration(milliseconds: 350));
      expect(scheduled(), isEmpty);
      service.dispose();
    },
    variant: const TargetPlatformVariant({TargetPlatform.macOS}),
  );

  for (final (language, width, scale) in [
    ('en', 320.0, 1.0),
    ('ar', 390.0, 1.6),
    ('ar', 1440.0, 1.0),
  ]) {
    testWidgets('card fits, opens and dismisses $language/$width/$scale', (
      tester,
    ) async {
      final settings = SettingsProvider();
      final opened = <String>[];
      var now = _day;
      await _pump(
        tester,
        settings: settings,
        language: language,
        width: width,
        scale: scale,
        projects: _Projects([
          _task('Late with a deliberately long name', end: DateTime(2026, 10)),
          _task('Call', type: 'meeting', start: DateTime(2026, 10, 21, 10)),
          _task('Due', end: _day),
          _task('Due too', end: _day),
          _task('Bill', done: true, cost: 654),
        ]),
        child: SingleChildScrollView(
          child: MorningBriefCard(
            clock: () => now,
            onOpenProject: (project) => opened.add(project.id),
            onSeeAll: () => opened.add('all'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Due'), findsOneWidget);
      expect(find.text('Due too'), findsNothing);
      expect(find.textContaining('10:00'), findsOneWidget);
      await tester.tap(find.text('Call'));
      await tester.tap(find.byKey(const ValueKey('morning-brief-view-all')));
      expect(opened, ['p', 'all']);

      final amount = settings.formatMoney(settings.convert(654, 'USD'));
      expect(find.text(amount), findsOneWidget);
      await settings.setHideAmounts(true);
      await tester.pumpAndSettle();
      expect(find.text(amount), findsNothing);

      await tester.tap(find.byKey(const ValueKey('morning-brief-dismiss')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('morning-brief')), findsNothing);
      now = DateTime(2026, 10, 22);
      await settings.setHideAmounts(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('morning-brief')), findsOneWidget);
      now = DateTime(2026, 10, 24); // Saturday, not chosen.
      await settings.setHideAmounts(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('morning-brief')), findsNothing);
    });
  }

  testWidgets('settings change the days and time', (tester) async {
    final settings = SettingsProvider();
    await _pump(
      tester,
      settings: settings,
      projects: _Projects([]),
      child: const SettingsScreen(),
    );
    final time = find.byKey(const ValueKey('morning-brief-time'));
    await tester.scrollUntilVisible(
      time,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('morning-brief-day-7')));
    await tester.pumpAndSettle();
    expect(settings.morningBriefDays, {1, 2, 3, 4, 5, 7});

    await tester.tap(time);
    await tester.pumpAndSettle();
    final picker = tester.widget<CupertinoDatePicker>(
      find.byType(CupertinoDatePicker),
    );
    picker.onDateTimeChanged(DateTime(2024, 1, 1, 6, 45));
    expect(settings.morningBriefMinutes, 480);
    await tester.tapAt(const Offset(195, 100));
    await tester.pumpAndSettle();
    expect(settings.morningBriefMinutes, 405);
    expect(find.text('06:45'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('morning-brief-switch')));
    await tester.pumpAndSettle();
    expect(settings.morningBriefEnabled, isFalse);
    expect(time, findsNothing);
  });
}
