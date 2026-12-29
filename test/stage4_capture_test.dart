// Writes the stage 4 review screenshots:
//
//   flutter test test/stage4_capture_test.dart \
//     --dart-define=DASHBOARD_CAPTURE_DIR=docs/stage4-screenshots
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
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/widgets/sticky_notes_section.dart';
import 'package:planner/screens/todos/todos_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('stage4-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

void main() {
  setUpAll(() async {
    if (_captureDirectory.isEmpty) return;
    Future<ByteData> file(String path) async =>
        ByteData.sublistView(await File(path).readAsBytes());
    await (FontLoader(AppText.family)
          ..addFont(file('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
          ..addFont(file('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
          ..addFont(file('assets/fonts/IBMPlexSansArabic-SemiBold.ttf')))
        .load();
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
    for (final (family, asset) in [
      ('FontAwesomeSolid', 'Font-Awesome-7-Free-Solid-900.otf'),
      ('FontAwesomeRegular', 'Font-Awesome-7-Free-Regular-400.otf'),
    ]) {
      await (FontLoader('packages/font_awesome_flutter/$family')..addFont(
            rootBundle.load('packages/font_awesome_flutter/lib/fonts/$asset'),
          ))
          .load();
    }
  });

  for (final (width, language, dark) in [
    (390.0, 'en', false),
    (390.0, 'ar', true),
    (1280.0, 'en', false),
    (1280.0, 'ar', true),
  ]) {
    final suffix = '${width.toInt()}-$language-${dark ? 'dark' : 'light'}';

    testWidgets('stage4 tasks $suffix', (tester) async {
      await _pump(tester, const TodosScreen(), width, language, dark);
      await _capture(tester, 'Tasks-list-$suffix');
      await tester.tap(find.byKey(const ValueKey('open-0')));
      await tester.pumpAndSettle();
      await _capture(tester, 'Tasks-details-$suffix');
      if (width < AppLayout.compactMax) {
        await tester.tapAt(const Offset(200, 20));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('todo-view-board')));
      await tester.pumpAndSettle();
      await _capture(tester, 'Tasks-board-$suffix');
      await tester.tap(find.byKey(const ValueKey('board-move-0')));
      await tester.pumpAndSettle();
      await _capture(tester, 'Tasks-move-$suffix');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('todo-view-calendar')));
      await tester.pumpAndSettle();
      await _capture(tester, 'Tasks-calendar-$suffix');
      await tester.enterText(find.byKey(const ValueKey('todo-search')), 'zzz');
      await tester.pumpAndSettle();
      await _capture(tester, 'Tasks-no-results-$suffix');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('stage4 notes $suffix', (tester) async {
      await _pump(
        tester,
        const CupertinoPageScaffold(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: StickyNotesSection(),
          ),
        ),
        width,
        language,
        dark,
      );
      await _capture(tester, 'StickyNotes-$suffix');
      await tester.tap(find.byKey(const ValueKey('note-1')));
      await tester.pumpAndSettle();
      await _capture(tester, 'StickyNotes-editor-$suffix');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  double width,
  String language,
  bool dark,
) async {
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'isDarkMode': dark,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider<ProjectProvider>(
          create: (_) => _Projects(language == 'ar'),
        ),
        ChangeNotifierProvider<StickyNotesProvider>(
          create: (_) => _Notes(language == 'ar'),
        ),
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
            builder: (context, child) => RepaintBoundary(
              key: _captureKey,
              child: AppLayoutHost(child: child!),
            ),
            home: page,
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
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_captureKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$_captureDirectory/planner-$name.png',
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

  @override
  late final projects = [
    Project(
      id: 'a',
      name: arabic ? 'تطبيق حجز عيادة' : 'Clinic booking app',
      description: '',
    ),
    Project(
      id: 'b',
      name: arabic ? 'متجر العطور' : 'Perfume shop',
      description: '',
    ),
  ];

  late final _tasks = [
    for (final (i, (ar, en, type, status, due)) in [
      ('إرسال العقد المعدل', 'Send the revised contract', 'bug', 'toDo', -2),
      (
        'شاشة تأكيد الموعد',
        'Appointment screen',
        'newFeature',
        'inProgress',
        0,
      ),
      ('مكالمة مع العميل', 'Client call', 'meeting', 'toDo', 0),
      ('تحسين سرعة البحث', 'Speed up search', 'enhancement', 'toDo', 3),
      (
        'كتابة دليل الاستخدام',
        'Write the user guide',
        'newFeature',
        'toDo',
        null,
      ),
      ('تصميم الشعار', 'Design the logo', 'newFeature', 'done', -1),
    ].indexed)
      ProjectTask(
        id: '$i',
        projectId: i.isEven ? 'a' : 'b',
        name: arabic ? ar : en,
        details: arabic
            ? 'حسب الاتفاق مع العميل.'
            : 'As agreed with the client.',
        attachments: const [],
        startDate: _day(due ?? -5, 16),
        endDate: due == null || type == 'meeting' ? null : _day(due),
        type: type,
        status: status,
        isCompleted: status == 'done',
        cost: 120,
        currency: 'USD',
        timeSpentInSeconds: i == 1 ? 5400 : 0,
        subTasks: i == 1
            ? const [
                {'title': 'A', 'isDone': true},
                {'title': 'B', 'isDone': false},
              ]
            : const [],
      ),
  ];

  @override
  Future<void> loadTasks(String projectId) async {}

  @override
  List<ProjectTask> getTasks(String projectId) =>
      _tasks.where((t) => t.projectId == projectId).toList();
}

class _Notes extends StickyNotesProvider {
  _Notes(this.arabic);
  final bool arabic;

  @override
  late final notes = [
    for (final (i, (ar, en)) in [
      (
        'اتصل بالعميل غداً الساعة 10 صباحاً',
        'Call the client tomorrow at 10am',
      ),
      (
        'تجديد اشتراك الاستضافة قبل نهاية الشهر',
        'Renew the hosting before the month ends',
      ),
      (
        'أفكار للواجهة: ألوان أهدأ وخط أكبر',
        'Interface ideas: calmer colours, larger type',
      ),
    ].indexed)
      StickyNote(
        id: '$i',
        content: arabic ? ar : en,
        colorIndex: i,
        isImportant: i == 1,
        isBold: i == 2,
        createdAt: _day(-1),
        updatedAt: _day(-1),
      ),
  ];
}
