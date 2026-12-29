import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/models/expense.dart';
import 'package:planner/models/income.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/home/home_screen.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/home/widgets/sticky_notes_section.dart';
import 'package:planner/screens/home/widgets/task_details.dart';
import 'package:planner/screens/home/widgets/week_strip.dart';
import 'package:planner/screens/money/widgets/cash_flow_chart.dart';
import 'package:planner/screens/money/widgets/exchange_rates.dart';
import 'package:planner/screens/money/widgets/money_summary.dart';
import 'package:planner/screens/projects/screens/projects_screen.dart';
import 'package:planner/screens/shell/app_shell.dart';
import 'package:planner/screens/income/add_income_screen.dart';
import 'package:planner/screens/expenses/add_expense_screen.dart';
import 'package:planner/screens/expenses/expense_categories_screen.dart';
import 'package:planner/screens/income/income_categories_screen.dart';
import 'package:planner/screens/income/income_records.dart';
import 'package:planner/screens/projects/widgets/voice_task_sheet.dart';
import 'package:planner/screens/todos/todos_screen.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/screens/project_detail_screen.dart';
import 'package:planner/screens/settings/archive_screen.dart';
import 'package:planner/screens/settings/payment_methods_screen.dart';
import 'package:planner/screens/settings/settings_screen.dart';
import 'package:planner/screens/settings/wallet_editor_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:planner/core/widgets/app_alert.dart';

const _captureKey = ValueKey('dashboard-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader(AppText.family)
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'));
    await font.load();
    final icons = FontLoader('packages/cupertino_icons/CupertinoIcons')
      ..addFont(
        rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
      );
    await icons.load();
    for (final (family, asset) in [
      (
        'packages/font_awesome_flutter/FontAwesomeSolid',
        'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Solid-900.otf',
      ),
      (
        'packages/font_awesome_flutter/FontAwesomeRegular',
        'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Regular-400.otf',
      ),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  for (final (width, dark, language, scale, platform) in [
    (320.0, false, 'en', 1.0, TargetPlatform.android),
    (390.0, true, 'ar', 1.0, TargetPlatform.iOS),
    (768.0, false, 'ar', 1.0, TargetPlatform.macOS),
    (1440.0, true, 'ar', 1.0, TargetPlatform.windows),
    (375.0, true, 'ar', 1.6, TargetPlatform.android),
  ]) {
    testWidgets(
      'dashboard fits $width/$language/${dark ? 'dark' : 'light'}/text $scale',
      (tester) async {
        await _pumpDashboard(
          tester,
          width: width,
          dark: dark,
          language: language,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        _expectNavigation(width);
        expect(find.byType(DayMeetings), findsOneWidget);
        expect(find.text('Working on dashboard'), findsWidgets);
        expect(find.byKey(const ValueKey('now-timer')), findsOneWidget);
        // The side column starts with the week, not with a task's details.
        expect(find.byKey(const ValueKey('task-details')), findsNothing);
        expect(find.byType(WeekStrip).hitTestable(), findsOneWidget);

        // Capture the first screen for visual inspection with the real bundled font.
        if (_captureDirectory.isNotEmpty &&
            scale == 1 &&
            (width == 390 || width == 1440)) {
          await tester.runAsync(() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(_captureKey),
            );
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              '$_captureDirectory/planner-dashboard-${width.toInt()}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -1600),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('all-tasks')), findsOneWidget);
        expect(find.byType(StickyNotesSection), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      variant: TargetPlatformVariant({platform}),
    );
  }

  for (final (width, language, scale) in [
    (320.0, 'en', 1.6),
    (390.0, 'ar', 1.0),
    (1440.0, 'en', 1.0),
  ]) {
    testWidgets('Money totals fit and hide $width/$language/$scale', (
      tester,
    ) async {
      final settings = await _pumpDashboard(
        tester,
        width: width,
        language: language,
        scale: scale,
      );
      await tester.tap(find.byKey(const ValueKey('nav-money')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Rect total(String id) =>
          tester.getRect(find.byKey(ValueKey('money-total-$id')));
      if (width >= 900) {
        expect(total('wallet').left, greaterThan(total('balance').right));
      } else {
        expect(total('wallet').top, greaterThan(total('balance').top));
      }
      expect(total('income').top, greaterThan(total('balance').top));
      Finder shown(String text) => find.descendant(
        of: find.byType(MoneySummary),
        matching: find.text(text),
      );
      expect(shown('USD 170.00'), findsOneWidget, reason: '120 + 2500 / 50');
      expect(shown('USD 150.00'), findsOneWidget, reason: 'Less 20 spent.');
      expect(find.byType(BarChart), findsOneWidget);
      final table = find.byKey(const ValueKey('cash-flow-table'));
      await tester.ensureVisible(table);
      await tester.pumpAndSettle();
      await tester.tap(table);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(Table), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(ExchangeRates),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('money-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byType(ExchangeRates), findsOneWidget);
      expect(find.textContaining('50.00 EGP'), findsOneWidget);

      for (final page in ['nav-money', 'nav-home']) {
        await settings.setHideAmounts(false);
        await tester.tap(find.byKey(ValueKey(page)));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('app-privacy')).hitTestable(),
        );
        await tester.pumpAndSettle();
        expect(settings.hideAmounts, isTrue);
        expect(find.byType(ExchangeRates), findsNothing);
        expect(find.byType(CashFlowChart), findsNothing);
        final amounts = tester
            .widgetList<Text>(find.byType(Text))
            .map((text) => text.data ?? '')
            .where((text) => RegExp(r'(USD|EGP|SAR)\s*[0-9]').hasMatch(text));
        expect(amounts, isEmpty);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final (width, dark, language, scale, platform) in [
    (320.0, true, 'en', 1.6, TargetPlatform.android),
    (390.0, false, 'ar', 1.0, TargetPlatform.iOS),
    (390.0, true, 'en', 1.0, TargetPlatform.iOS),
    (375.0, true, 'ar', 1.6, TargetPlatform.android),
    (600.0, false, 'en', 1.0, TargetPlatform.macOS),
    (768.0, true, 'ar', 1.6, TargetPlatform.android),
    (900.0, true, 'en', 1.0, TargetPlatform.macOS),
    (1440.0, true, 'ar', 1.0, TargetPlatform.windows),
    (1440.0, false, 'en', 1.0, TargetPlatform.macOS),
  ]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('navigation fits every page $width/$language/$mode/$scale', (
      tester,
    ) async {
      final settings = await _pumpDashboard(
        tester,
        width: width,
        language: language,
        scale: scale,
        dark: dark,
      );
      Future<void> inspect(String name) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
        _expectNavigation(width);
        if (scale == 1 && (width == 390 || width == 1440)) {
          await _capture(tester, '$name-${width.toInt()}-$language-$mode');
        }
        for (var i = 0; i < 4; i++) {
          final scrolls = find.byType(Scrollable).hitTestable();
          if (scrolls.evaluate().isEmpty) break;
          await tester.drag(scrolls.last, const Offset(0, -700));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$name scrolled');
        }
      }

      for (final section in _sections(width)) {
        await tester.tap(find.byKey(ValueKey('nav-${section.name}')));
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey(section)), findsOneWidget);
        for (final other in _sections(width)) {
          expect(
            tester
                .getSemantics(find.byKey(ValueKey('nav-${other.name}')))
                .flagsCollection
                .isSelected,
            other == section ? ui.Tristate.isTrue : ui.Tristate.isFalse,
          );
        }
        await inspect(section.name);
      }
      await tester.tap(find.byKey(const ValueKey('nav-money')));
      await tester.pumpAndSettle();
      await _scrollMoneyTo(tester, 'money-tab-expenses');
      await tester.tap(find.byKey(const ValueKey('money-tab-expenses')));
      await inspect('expenses');
      for (final entry in ['wallets', 'archive', 'settings']) {
        await tester.tap(find.byKey(const ValueKey('nav-more')));
        await tester.pumpAndSettle();
        final row = find.byKey(ValueKey('more-$entry'));
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await inspect(entry);
      }
      await tester.tap(find.byKey(const ValueKey('nav-home')));
      await tester.pumpAndSettle();
      final allTasks = find.byKey(const ValueKey('all-tasks'));
      await tester.ensureVisible(allTasks);
      await tester.pumpAndSettle();
      await tester.tap(allTasks);
      await tester.pumpAndSettle();
      expect(find.byType(TodosScreen), findsOneWidget);
      await inspect('todos');
      await tester.tap(find.byKey(const ValueKey('nav-add')));
      await inspect('add');
      await tester.tap(find.byKey(const ValueKey('nav-home')));
      await tester.pumpAndSettle();
      expect(find.byType(TodosScreen), findsNothing);
      await tester.tap(find.byKey(const ValueKey('app-privacy')));
      await tester.pumpAndSettle();
      expect(settings.hideAmounts, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: TargetPlatformVariant({platform}));
  }

  testWidgets('navigation stays in an editor and shortcuts change pages', (
    tester,
  ) async {
    final settings = await _pumpDashboard(tester, width: 1280);
    await settings.setRememberLastSection(true);
    Future<void> shortcut(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await shortcut(LogicalKeyboardKey.keyN);
    await tester.tap(find.byKey(const ValueKey('add-income')));
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsOneWidget);
    _expectNavigation(1280);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('USD'));
    await tester.pumpAndSettle();
    expect(find.text('Select Currency'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Select Currency'), findsNothing);
    expect(find.byType(AddIncomeScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-projects')));
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsNothing);
    expect(find.byType(ProjectsScreen), findsOneWidget);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getString('lastSection'), 'projects');
    for (final (key, section) in [
      (LogicalKeyboardKey.digit5, AppSection.more),
      (LogicalKeyboardKey.digit1, AppSection.home),
      (LogicalKeyboardKey.digit2, AppSection.tasks),
      (LogicalKeyboardKey.digit3, AppSection.projects),
      (LogicalKeyboardKey.digit4, AppSection.money),
    ]) {
      await shortcut(key);
      expect(find.byKey(ValueKey(section)), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('money-tab-expenses')));
    await tester.pumpAndSettle();
    expect(saved.getString('lastSection'), 'expenses');

    // Escape closes the sheet, and a second Ctrl+N never stacks another.
    await shortcut(LogicalKeyboardKey.keyN);
    await shortcut(LogicalKeyboardKey.keyN);
    expect(find.byKey(const ValueKey('add-task')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-task')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

  for (final (width, language, scale) in [
    (320.0, 'en', 1.6),
    (320.0, 'ar', 1.6),
    (780.0, 'ar', 1.6),
    (1280.0, 'ar', 1.6),
  ]) {
    testWidgets('search fits $width/$language/$scale', (tester) async {
      await _pumpDashboard(
        tester,
        width: width,
        language: language,
        scale: scale,
      );
      await tester.tap(find.byKey(const ValueKey('app-search')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The keyboard leaves room for results.
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.resetViewInsets);
      tester.view.viewPadding = const FakeViewPadding(top: 62);
      addTearDown(tester.view.resetViewPadding);
      await tester.enterText(find.byKey(const ValueKey('search-field')), 'a');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('search-close'))).dy,
        greaterThan(62),
      );
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        find
            .byWidgetPredicate((w) => '${w.key}'.contains("'search-"))
            .hitTestable(),
        findsWidgets,
      );
      await tester.tap(find.byKey(const ValueKey('search-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search-field')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final (platform, width) in [
    (TargetPlatform.windows, 1280.0),
    (TargetPlatform.macOS, 1280.0),
    (TargetPlatform.iOS, 390.0),
  ]) {
    testWidgets('search finds projects and tasks by keyboard on $platform', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await _pumpDashboard(tester, width: width);
        final field = find.byKey(const ValueKey('search-field'));
        final button = find.byKey(const ValueKey('app-search'));
        Future<void> press(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
        }

        Future<void> shortcut(LogicalKeyboardKey key) async {
          final modifier = platform == TargetPlatform.windows
              ? LogicalKeyboardKey.controlLeft
              : LogicalKeyboardKey.metaLeft;
          await tester.sendKeyDownEvent(modifier);
          await tester.sendKeyEvent(key);
          await tester.sendKeyUpEvent(modifier);
          await tester.pumpAndSettle();
        }

        // Esc closes it and gives the focus back.
        final header = Focus.of(
          tester.element(
            find.descendant(of: button, matching: find.byType(Icon)).first,
          ),
        )..requestFocus();
        await tester.pumpAndSettle();
        expect(header.hasPrimaryFocus, isTrue);
        await shortcut(LogicalKeyboardKey.keyK);
        await shortcut(LogicalKeyboardKey.keyK);
        await shortcut(LogicalKeyboardKey.keyN);
        expect(field, findsOneWidget);
        expect(find.byKey(const ValueKey('add-task')), findsNothing);
        expect(header.hasPrimaryFocus, isFalse);
        await press(LogicalKeyboardKey.escape);
        expect(field, findsNothing);
        expect(header.hasPrimaryFocus, isTrue);

        // Return opens the marked result; the arrow keys move the mark.
        await tester.tap(button);
        await tester.pumpAndSettle();
        final project = _Projects(false).projects.first;
        await tester.enterText(field, project.name.toUpperCase());
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('search-project-${project.id}')),
          findsOneWidget,
        );
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(field, findsNothing);
        expect(find.byType(ProjectDetailScreen), findsOneWidget);

        await shortcut(LogicalKeyboardKey.keyK);
        await tester.enterText(field, 'no such thing');
        await tester.pumpAndSettle();
        expect(find.text('searchNoResults'.tr()), findsOneWidget);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(field, findsOneWidget);
        await tester.enterText(field, '');
        await tester.pumpAndSettle();
        final rows = find.byWidgetPredicate(
          (w) => '${w.key}'.contains("'search-task-"),
        );
        final projects = find.byWidgetPredicate(
          (w) => '${w.key}'.contains("'search-project-"),
        );
        expect(rows, findsWidgets);
        for (var i = projects.evaluate().length; i > 0; i--) {
          await press(LogicalKeyboardKey.arrowDown);
        }
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.byType(TaskDetails), findsOneWidget);
        // Not over another sheet.
        await shortcut(LogicalKeyboardKey.keyK);
        expect(field, findsNothing);
        await press(LogicalKeyboardKey.escape);
        expect(find.byType(TaskDetails), findsNothing);

        // Not over an open form, saved or not.
        await shortcut(LogicalKeyboardKey.keyN);
        await tester.tap(find.byKey(const ValueKey('add-income')));
        await tester.pumpAndSettle();
        expect(find.byType(AddIncomeScreen), findsOneWidget);
        await shortcut(LogicalKeyboardKey.keyK);
        expect(field, findsNothing);
        expect(find.byType(AddIncomeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  for (final width in [390.0, 1280.0]) {
    testWidgets('Add opens every editor from every page at $width', (
      tester,
    ) async {
      await _pumpDashboard(tester, width: width);
      for (final section in _sections(width)) {
        for (final (kind, editor) in <(String, Finder)>[
          ('task', find.byType(AddTaskScreen)),
          ('meeting', find.byType(AddTaskScreen)),
          ('voiceTask', find.byType(VoiceTaskSheet)),
          ('project', find.widgetWithText(AppNavigationBar, 'Add Project')),
          ('income', find.byType(AddIncomeScreen)),
          ('expense', find.byType(AddExpenseScreen)),
        ]) {
          await tester.tap(find.byKey(ValueKey('nav-${section.name}')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('nav-add')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey('add-$kind')));
          await tester.pumpAndSettle();
          expect(editor, findsOneWidget, reason: '$kind from ${section.name}');
          if (editor.evaluate().single.widget case final AddTaskScreen task) {
            expect(task.initialType, kind == 'meeting' ? 'meeting' : isNull);
          }
          expect(tester.takeException(), isNull, reason: kind);
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Add without a project offers to create one', (tester) async {
    await _pumpDashboard(tester, width: 390, empty: true);
    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-task')));
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AppAlert),
        matching: find.text('Add Project'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsNothing);
    expect(
      find.widgetWithText(AppNavigationBar, 'Add Project'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('search and filters survive switching pages', (tester) async {
    await _pumpDashboard(tester, width: 390, lastSection: 'income');
    await tester.tap(find.byKey(const ValueKey('nav-money')));
    await tester.pumpAndSettle();
    await _scrollMoneyTo(tester, 'income-search');
    await tester.enterText(find.byKey(const ValueKey('income-search')), 'API');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('API integration'),
      200,
      scrollable: _moneyScroll,
    );
    expect(find.text('API integration'), findsOneWidget);
    expect(find.textContaining('deliberately long title'), findsNothing);
    await _scrollMoneyTo(tester, 'money-tab-expenses');
    await tester.tap(find.byKey(const ValueKey('money-tab-expenses')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('income-search')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-projects')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('project-status-archived')));
    await tester.pumpAndSettle();
    expect(find.text('Smart Planner'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-money')));
    await tester.pumpAndSettle();
    await _scrollMoneyTo(tester, 'money-tab-income');
    await tester.tap(find.byKey(const ValueKey('money-tab-income')));
    await tester.pumpAndSettle();
    expect(find.text('API'), findsOneWidget);
    expect(find.textContaining('deliberately long title'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-projects')));
    await tester.pumpAndSettle();
    expect(find.text('Smart Planner'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the bottom bar steps aside for the keyboard', (tester) async {
    await _pumpDashboard(tester, width: 390);
    _expectNavigation(390);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-bottom-bar')), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    _expectNavigation(390);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('saved sections from earlier versions open the matching page', () {
    AppLocation read(
      String saved, {
      bool expenses = true,
      bool showsTasks = true,
    }) => locationFromSaved(
      saved,
      expensesEnabled: expenses,
      showsTasks: showsTasks,
    );
    expect(read('home').section, AppSection.home);
    expect(read('todos').section, AppSection.tasks);
    expect(read('todos', showsTasks: false).section, AppSection.home);
    expect(read('unknown').section, AppSection.home);
    expect(read('projects').section, AppSection.projects);
    expect(read('settings').section, AppSection.more);
    expect(read('income'), (
      section: AppSection.money,
      moneyTab: MoneyTab.income,
    ));
    expect(read('expenses'), (
      section: AppSection.money,
      moneyTab: MoneyTab.expenses,
    ));
    expect(read('expenses', expenses: false), read('income'));
    for (final name in [
      'home',
      'todos',
      'projects',
      'income',
      'expenses',
      'settings',
    ]) {
      expect(savedNameOf(read(name)), name);
    }
  });

  testWidgets('restores the last page, resizes an editor and handles back', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      width: 1280,
      remember: true,
      lastSection: 'income',
    );
    expect(find.byKey(const ValueKey(AppSection.money)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-income')));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(AddIncomeScreen));
    tester.view.physicalSize = const Size(320, 950);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(AddIncomeScreen)), same(state));
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsNothing);
    expect(find.byKey(const ValueKey(AppSection.money)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the sidebar opens a project and asks before leaving a form', (
    tester,
  ) async {
    await _pumpDashboard(tester, width: 1280);
    final project = find.byKey(const ValueKey('side-project-p1'));
    await tester.tap(project);
    await tester.pumpAndSettle();
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-back')));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectDetailScreen), findsNothing);
    expect(find.byKey(const ValueKey(AppSection.projects)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-income')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AddIncomeScreen),
            matching: find.byType(CupertinoTextField),
          )
          .first,
      'Draft',
    );
    await tester.pump();
    await tester.tap(project);
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(AddIncomeScreen), findsOneWidget);
    await tester.tap(project);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(AppAlert), findsNothing, reason: 'Once.');
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Tasks leaves the navigation with its module', (tester) async {
    await _pumpDashboard(
      tester,
      width: 1280,
      remember: true,
      lastSection: 'todos',
      todosEnabled: false,
    );
    expect(find.byKey(const ValueKey(AppSection.home)), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-tasks')), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(AppSection.projects)), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disabled modules are removed and saved expenses opens income', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      width: 390,
      remember: true,
      lastSection: 'expenses',
      expensesEnabled: false,
      todosEnabled: false,
    );
    expect(find.byKey(const ValueKey(AppSection.money)), findsOneWidget);
    expect(find.byType(IncomeRecords), findsOneWidget);
    expect(find.byKey(const ValueKey('money-tab-expenses')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-income')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-expense')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-home')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('all-tasks')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (width, language, scale, dark) in [
    (375.0, 'ar', 1.3, true),
    (1280.0, 'en', 1.0, true),
    (390.0, 'en', 1.0, false),
  ]) {
    testWidgets('secondary screens and editors fit $width/$language', (
      tester,
    ) async {
      await _pumpDashboard(
        tester,
        width: width,
        language: language,
        dark: dark,
        scale: scale,
      );
      final navigator = tester.state<NavigatorState>(
        find
            .descendant(
              of: find.byType(AppShell),
              matching: find.byType(Navigator),
            )
            .first,
      );
      final project = _Projects(false).projects.first;
      for (final page in <Widget>[
        const AddIncomeScreen(),
        const AddExpenseScreen(),
        const IncomeCategoriesScreen(),
        const ExpenseCategoriesScreen(),
        const PaymentMethodsScreen(),
        const TaskArchiveScreen(),
        ProjectDetailScreen(project: project),
        const AddTaskScreen(projectId: 'p1'),
        const SettingsScreen(),
        const WalletEditorScreen(),
        const TodosScreen(),
      ]) {
        navigator.push(CupertinoPageRoute<void>(builder: (_) => page));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: page.runtimeType.toString(),
        );
        _expectNavigation(width);
        await _capture(tester, '${page.runtimeType}-${width.toInt()}');
        for (var i = 0; i < 5; i++) {
          final scrolls = find.byType(Scrollable);
          if (scrolls.evaluate().isEmpty) break;
          await tester.drag(scrolls.first, const Offset(0, -650));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${page.runtimeType} scrolled',
          );
        }
        navigator.pop();
        await tester.pumpAndSettle();
      }
      navigator.push(
        CupertinoPageRoute<void>(builder: (_) => const PaymentMethodsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('USD 10480.04'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('app-privacy')));
      await tester.pumpAndSettle();
      expect(find.text('USD 10480.04'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'mobile navigation opens Projects and empty dashboard stays usable',
    (tester) async {
      await _pumpDashboard(tester, width: 390, empty: true);
      expect(tester.takeException(), isNull);
      expect(find.text('Nothing planned today'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nav-projects')));
      await tester.pumpAndSettle();
      expect(find.byType(ProjectsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

final _moneyScroll = find
    .descendant(
      of: find.byKey(const PageStorageKey('money-scroll')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Brings a part of the Money page into view, which builds only what shows.
Future<void> _scrollMoneyTo(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  tester.state<ScrollableState>(_moneyScroll).position.jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(target, 200, scrollable: _moneyScroll);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

/// Phones have no room for Tasks in their bar and open it from Today.
List<AppSection> _sections(double width) => [
  for (final section in AppSection.values)
    if (section != AppSection.tasks || width >= AppLayout.compactMax) section,
];

void _expectNavigation(double width) {
  final phone = width < AppLayout.compactMax;
  final sidebar = width >= AppLayout.mediumMax;
  expect(
    find.byKey(const ValueKey('app-sidebar')),
    sidebar ? findsOneWidget : findsNothing,
  );
  expect(
    find.byKey(const ValueKey('app-bottom-bar')),
    phone ? findsOneWidget : findsNothing,
  );
  expect(
    find.byKey(const ValueKey('app-navigation-rail')),
    phone || sidebar ? findsNothing : findsOneWidget,
  );
}

Future<SettingsProvider> _pumpDashboard(
  WidgetTester tester, {
  required double width,
  bool dark = false,
  String language = 'en',
  double scale = 1,
  bool empty = false,
  bool shell = true,
  bool remember = false,
  String lastSection = 'home',
  bool expensesEnabled = true,
  bool todosEnabled = true,
}) async {
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'usdToEgp': 50.0,
    'usdToSar': 3.75,
    'lastRatesUpdate': DateTime.now().toString(),
    'isDarkMode': dark,
    'rememberLastSection': remember,
    'lastSection': lastSection,
    'isExpensesEnabled': expensesEnabled,
    'isTodosEnabled': todosEnabled,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 950);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final settings = SettingsProvider();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<IncomeProvider>(create: (_) => _Income(empty)),
        ChangeNotifierProvider<ExpensesProvider>(
          create: (_) => _Expenses(empty),
        ),
        ChangeNotifierProvider<ProjectProvider>(
          create: (_) => _Projects(empty),
        ),
        ChangeNotifierProvider<WalletProvider>(create: (_) => _Wallet(empty)),
        ChangeNotifierProvider<StickyNotesProvider>(
          create: (_) => _StickyNotes(empty),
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
            home: RepaintBoundary(
              key: _captureKey,
              child: AppLayoutHost(
                child: shell ? const AppShell() : const HomeScreen(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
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

class _Income extends IncomeProvider {
  _Income(this.empty);
  final bool empty;
  @override
  List<Income> get incomes => empty
      ? []
      : [
          Income(
            id: 'i1',
            title:
                'Design system implementation with a deliberately long title',
            amount: 120,
            date: _today(9),
            categoryId: 'work',
            currency: 'USD',
          ),
          Income(
            id: 'i2',
            title: 'API integration',
            amount: 2500,
            date: _today(8),
            categoryId: 'work',
            currency: 'EGP',
          ),
        ];
  @override
  List<Income> recentIncomes([int count = 5]) => incomes.take(count).toList();
}

class _Expenses extends ExpensesProvider {
  _Expenses(this.empty);
  final bool empty;
  @override
  List<Expense> get expenses => empty
      ? []
      : [
          Expense(
            id: 'e1',
            title: 'Design tools subscription',
            amount: 20,
            date: _today(9),
            categoryId: 'tools',
            currency: 'USD',
          ),
        ];
  @override
  List<Expense> recentExpenses([int count = 5]) =>
      expenses.take(count).toList();
}

class _Wallet extends WalletProvider {
  _Wallet(this.empty);
  final bool empty;
  @override
  List<PaymentMethod> get paymentMethods => empty
      ? []
      : [
          PaymentMethod(
            id: 'w1',
            name: 'Freelance wallet with a long display name',
            color: 0xFFF97316,
            icon: 0xe8cc,
          ),
        ];
  @override
  double balanceFor(
    PaymentMethod method, {
    required SettingsProvider settings,
  }) => 10480.04;
}

class _StickyNotes extends StickyNotesProvider {
  _StickyNotes(this.empty);
  final bool empty;
  @override
  List<StickyNote> get notes => empty
      ? []
      : [
          StickyNote(
            id: 'n1',
            content: 'Remember the client call tomorrow at 10am',
            colorIndex: 0,
            createdAt: DateTime(2026, 10, 20),
            updatedAt: DateTime(2026, 10, 20),
          ),
        ];
}

DateTime _today(int hour, [int days = 0]) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days, hour);
}

class _Projects extends ProjectProvider {
  _Projects(this.empty);
  final bool empty;
  @override
  Future<void> loadTasks(String projectId) async {}
  @override
  List<Project> get projects => empty
      ? []
      : [
          Project(
            id: 'p1',
            name: 'Smart Planner',
            description: '',
            customer: 'Lite Systems',
          ),
        ];
  @override
  List<ProjectTask> getTasks(String projectId) => empty
      ? []
      : [
          ProjectTask(
            id: 't1',
            projectId: 'p1',
            name: 'Working on dashboard',
            details: '',
            attachments: [],
            startDate: DateTime(2026, 10, 18),
            cost: 286,
            currency: 'USD',
            isTimerRunning: true,
            timeSpentInSeconds: 5400,
          ),
          for (final (name, type, start, end) in [
            ('Client kickoff call', 'meeting', _today(10), null),
            ('Weekly review with the design team', 'meeting', _today(16), null),
            ('Send the revised contract', 'bug', _today(9, -4), _today(0, -2)),
            ('Prepare the release notes', 'newFeature', _today(9), _today(0)),
            ('Fix the login error', 'bug', _today(9), _today(0)),
          ])
            ProjectTask(
              id: name,
              projectId: 'p1',
              name: name,
              details: 'Agreed with the client last week.',
              attachments: [],
              startDate: start,
              endDate: end,
              type: type,
              cost: 0,
              subTasks: const [
                {'title': 'First draft', 'isDone': true},
                {'title': 'Client review', 'isDone': false},
              ],
            ),
        ];
  @override
  int get totalTasksCount => empty ? 0 : 12;
  @override
  int get completedTasksCount => empty ? 0 : 9;
  @override
  int get pendingTasksCount => 0;
  @override
  int get inProgressTasksCount => empty ? 0 : 3;
}
