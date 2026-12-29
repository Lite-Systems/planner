import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/core/utils/currency_helper.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where to keep the documents, to look at them.
const _directory = String.fromEnvironment('PDF_DIR');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('planner_pdf_'));
  tearDown(() => root.deleteSync(recursive: true));

  for (final language in ['en', 'ar']) {
    testWidgets('invoice and weekly report in $language', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await EasyLocalization.ensureInitialized();
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => root.path,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        (_) async => '',
      );
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en'), Locale('ar')],
          startLocale: Locale(language),
          path: 'assets/translations',
          assetLoader: _Translations(),
          child: Builder(
            builder: (context) => CupertinoApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final arabic = language == 'ar';
      final project = Project(
        id: 'p',
        name: arabic ? 'تطبيق حجز عيادة' : 'Clinic booking app',
        description: arabic
            ? 'يحجز المرضى مواعيدهم ويؤكدونها من الهاتف.'
            : 'Patients book, move and confirm appointments from their phone.',
        customer: arabic ? 'عيادة نور للأسنان' : 'Nour Dental',
      );
      final tasks = _tasks(arabic);

      await tester.runAsync(() async {
        final invoice = await PdfService().getProjectInvoiceBytes(
          project,
          tasks,
          Locale(language),
          currency: 'USD',
          convert: (amount, from, [to]) => CurrencyHelper.convert(
            amount,
            from,
            to ?? 'USD',
            usdToEgp: 50,
            usdToSar: 3.75,
          ),
        );
        _check(invoice, 'invoice-$language');
        final words = _words(invoice);
        for (final date in ['2026-12-20', '2026-12-21', '09:05', '10:35']) {
          expect(words, contains(date), reason: 'in reading order');
        }
        expect(words, isNot(contains('20-12-2026')));

        await PdfService().shareWeeklyTasksReport(
          entries: [
            for (final task in tasks)
              WeeklyTaskEntry(task: task, projectName: project.name),
          ],
          weekStart: DateTime(2026, 12, 21),
          locale: Locale(language),
        );
        final weekly = root.listSync(recursive: true).whereType<File>().single;
        _check(weekly.readAsBytesSync(), 'weekly-$language');
      });
      expect(tester.takeException(), isNull);
    });
  }
}

void _check(List<int> bytes, String name) {
  if (_directory.isNotEmpty) {
    File('$_directory/$name.pdf').writeAsBytesSync(bytes);
  }
  final text = latin1.decode(bytes);
  expect(text, startsWith('%PDF'), reason: name);
  expect(text, contains('IBMPlexSansArabic'), reason: name);
  expect(text, contains(RegExp(r'/Subtype\s*/Image')), reason: '$name logo');
}

/// The words of a document as they are printed. The fonts share no numbering,
/// so each word is read with the letters of the font it was set in.
Set<String> _words(List<int> bytes) {
  final file = latin1.decode(bytes);
  final objects = {
    for (final match in RegExp(
      r'(\d+) 0 obj(.*?)endobj',
      dotAll: true,
    ).allMatches(file))
      match[1]!: match[2]!,
  };
  String stream(String object) {
    final start = object.indexOf('stream') + 6;
    final data = object.substring(
      object.indexOf('\n', start) + 1,
      object.lastIndexOf('endstream'),
    );
    return latin1.decode(
      ZLibDecoder().convert(latin1.encode(data.trimRight())),
    );
  }

  final fonts = <String, Map<String, String>>{};
  for (final object in objects.values) {
    final map = RegExp(r'/ToUnicode (\d+) 0 R').firstMatch(object);
    final name = RegExp(r'/Name\s*/(F\d+)').firstMatch(object);
    if (map == null || name == null) continue;
    fonts[name[1]!] = {
      for (final match in RegExp(
        r'<(\w{4})> <(\w{4})>\n',
      ).allMatches(stream(objects[map[1]]!)))
        match[1]!: String.fromCharCode(int.parse(match[2]!, radix: 16)),
    };
  }
  return {
    for (final object in objects.values)
      if (object.contains('/FlateDecode') && !object.contains('/Subtype'))
        for (final match in RegExp(
          r'/(F\d+) [\d.]+ Tf[^\[]*\[<(\w+)>\]TJ',
        ).allMatches(stream(object)))
          [
            for (var i = 0; i < match[2]!.length; i += 4)
              fonts[match[1]]?[match[2]!.substring(i, i + 4).toUpperCase()] ??
                  '?',
          ].join(),
  };
}

List<ProjectTask> _tasks(bool arabic) => [
  for (final (i, (en, ar, type, paid, currency)) in const [
    (
      'Booking confirmation screen',
      'شاشة تأكيد الموعد',
      'newFeature',
      true,
      'USD',
    ),
    ('Fix double booking', 'إصلاح الحجز المكرر', 'bug', false, 'USD'),
    ('Faster search', 'تسريع البحث', 'enhancement', true, 'USD'),
    ('Handover meeting', 'اجتماع التسليم', 'meeting', false, 'USD'),
  ].indexed)
    ProjectTask(
      id: '$i',
      projectId: 'p',
      name: arabic ? ar : en,
      details: arabic
          ? 'حسب الاتفاق مع العميل في الاجتماع الأخير.'
          : 'As agreed with the client in the last meeting.',
      attachments: const [],
      startDate: DateTime(2026, 12, 20 + i, 9),
      endDate: DateTime(2026, 12, 21 + i),
      timerStartAt: i == 0 ? DateTime(2026, 12, 20, 9, 5) : null,
      timerEndAt: i == 0 ? DateTime(2026, 12, 21, 10, 35) : null,
      type: type,
      status: 'done',
      isCompleted: i < 3,
      isPaid: paid,
      cost: 120.0 + 80 * i,
      currency: currency,
      timeSpentInSeconds: 5400 + 900 * i,
      subTasks: i > 0
          ? const []
          : [
              {'title': arabic ? 'رسالة التأكيد' : 'Message', 'isDone': true},
              {'title': arabic ? 'إلغاء الموعد' : 'Cancel', 'isDone': false},
            ],
    ),
];

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}
