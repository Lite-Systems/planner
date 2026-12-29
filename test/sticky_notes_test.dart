import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/screens/home/widgets/sticky_notes_section.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (width, language, scale) in [
    (320.0, 'ar', 2.0),
    (390.0, 'en', 1.0),
    (1280.0, 'ar', 1.3),
  ]) {
    testWidgets('notes are flat 14px paper at $width/$language/$scale', (
      tester,
    ) async {
      await _pump(tester, width: width, language: language, scale: scale);
      final section = find.byType(StickyNotesSection);
      expect(tester.takeException(), isNull);
      expect(tester.widget<Text>(find.text(_long)).style!.fontSize, 14);
      for (final box in tester.widgetList<Container>(
        find.descendant(of: section, matching: find.byType(Container)),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow ?? const [], isEmpty);
          expect(decoration.gradient, isNull);
        }
      }
      expect(
        find.descendant(
          of: section,
          matching: find.byIcon(CupertinoIcons.delete),
        ),
        findsNothing,
      );
    });
  }

  testWidgets('a tap edits the note and keeps its other values', (
    tester,
  ) async {
    final notes = await _pump(tester);
    await tester.tap(_key('note-n1'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('note-text'), 'Changed');
    await tester.pumpAndSettle();
    await tester.tap(_key('note-save'));
    await tester.pumpAndSettle();
    final saved = notes.saved.single;
    expect(
      (saved.id, saved.content, saved.colorIndex, saved.isImportant),
      ('n1', 'Changed', 2, true),
    );
    expect(_key('note-text'), findsNothing);
  });

  testWidgets('delete is in the editor and asks first', (tester) async {
    final notes = await _pump(tester);
    await tester.tap(_key('note-n1'));
    await tester.pumpAndSettle();
    await tester.tap(_key('note-delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(notes.deleted, isEmpty);
    await tester.tap(_key('note-delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(notes.deleted, ['n1']);
    expect(_key('note-text'), findsNothing);
  });

  testWidgets('closing asks only when the note changed', (tester) async {
    final notes = await _pump(tester);
    await tester.tap(_key('note-n1'));
    await tester.pumpAndSettle();
    await tester.tap(_key('note-close'));
    await tester.pumpAndSettle();
    expect(_key('note-text'), findsNothing);

    await tester.tap(_key('note-add'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('note-text'), 'Draft');
    await tester.pumpAndSettle();
    // Outside the sheet, which stands for back and Esc too.
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    await tester.tap(_key('note-close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(_key('note-text'), findsNothing);
    expect(notes.saved, isEmpty);
  });

  for (final reduced in [true, false]) {
    testWidgets('progress jumps only with reduced motion: $reduced', (
      tester,
    ) async {
      Widget bar(double value) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: CupertinoApp(
          home: Center(child: AppProgressBar(value: value)),
        ),
      );
      double shown() => tester
          .widget<FractionallySizedBox>(
            find.descendant(
              of: find.byType(AppProgressBar),
              matching: find.byType(FractionallySizedBox),
            ),
          )
          .widthFactor!;
      await tester.pumpWidget(bar(0.2));
      await tester.pumpWidget(bar(0.9));
      await tester.pump();
      expect(shown(), reduced ? 0.9 : lessThan(0.9));
      await tester.pumpAndSettle();
      expect(shown(), 0.9);
    });
  }
}

const _long =
    'Call the client about the revised contract, then send the invoice, '
    'update the plan and book the review for next week with everyone.';

Finder _key(String value) => find.byKey(ValueKey(value));

Future<_Notes> _pump(
  WidgetTester tester, {
  double width = 390,
  String language = 'en',
  double scale = 1,
}) async {
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final notes = _Notes();
  addTearDown(notes.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<StickyNotesProvider>.value(
      value: notes,
      child: EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        startLocale: Locale(language),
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
              child: AppLayoutHost(child: child!),
            ),
            home: const CupertinoPageScaffold(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: StickyNotesSection(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return notes;
}

class _Notes extends StickyNotesProvider {
  final saved = <StickyNote>[];
  final deleted = <String>[];

  @override
  final notes = [
    StickyNote(
      id: 'n1',
      content: _long,
      colorIndex: 2,
      isImportant: true,
      createdAt: DateTime(2026, 10, 20),
      updatedAt: DateTime(2026, 10, 20),
    ),
  ];

  @override
  Future<void> save(StickyNote note) async => saved.add(note);

  @override
  Future<void> delete(String id) async => deleted.add(id);
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}
