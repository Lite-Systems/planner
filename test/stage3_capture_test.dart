import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/expenses/expense_categories_screen.dart';
import 'package:planner/screens/income/income_categories_screen.dart';
import 'package:planner/screens/settings/payment_methods_screen.dart';
import 'package:planner/screens/settings/settings_screen.dart';
import 'package:planner/screens/settings/wallet_editor_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('stage3-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _Wallet extends WalletProvider {
  @override
  List<PaymentMethod> get paymentMethods => [
    PaymentMethod(
      id: 'bank',
      name: 'Bank',
      color: 0xFF2196F3,
      icon: 0xe84f,
      type: PaymentMethodType.bank,
      startingBalance: 500,
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (width, language, dark) in [
    (390.0, 'en', false),
    (390.0, 'ar', true),
    (1280.0, 'en', false),
    (1280.0, 'ar', true),
  ]) {
    for (final page in <Widget>[
      const SettingsScreen(),
      const PaymentMethodsScreen(),
      const IncomeCategoriesScreen(),
      const ExpenseCategoriesScreen(),
    ]) {
      testWidgets(
        'stage3 screen ${page.runtimeType} $width/$language dark=$dark',
        (tester) async {
          await _pump(
            tester,
            page: page,
            width: width,
            language: language,
            dark: dark,
          );
          expect(tester.takeException(), isNull);
          await _capture(
            tester,
            '${page.runtimeType}-${width.toInt()}-$language-${dark ? 'dark' : 'light'}',
          );
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }

    testWidgets('stage3 WalletEditorScreen $width/$language', (tester) async {
      await _pump(
        tester,
        page: const WalletEditorScreen(),
        width: width,
        language: language,
        dark: dark,
      );
      await _capture(
        tester,
        'WalletEditorScreen-${width.toInt()}-$language-${dark ? 'dark' : 'light'}',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  if (_captureDirectory.isNotEmpty) {
    testWidgets('stage3 wallet editor validation error', (tester) async {
      await _pump(
        tester,
        page: const WalletEditorScreen(),
        width: 390,
        language: 'en',
        dark: false,
      );
      await tester.tap(find.byKey(const ValueKey('form-save')));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a name'), findsOneWidget);
      await _capture(tester, 'WalletEditorScreen-error-390');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget page,
  required double width,
  required String language,
  required bool dark,
}) async {
  SharedPreferences.setMockInitialValues({
    'currency': 'USD',
    'expensesCurrency': 'USD',
    'usdToEgp': 50.0,
    'usdToSar': 3.75,
    'lastRatesUpdate': DateTime.now().toString(),
    'isDarkMode': dark,
    'isExpensesEnabled': true,
    'isTodosEnabled': true,
  });
  await EasyLocalization.ensureInitialized();
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final settings = SettingsProvider();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<IncomeProvider>(create: (_) => IncomeProvider()),
        ChangeNotifierProvider<ExpensesProvider>(
          create: (_) => ExpensesProvider(),
        ),
        ChangeNotifierProvider<ProjectProvider>(create: (_) => ProjectProvider()),
        ChangeNotifierProvider<WalletProvider>(create: (_) => _Wallet()),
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
            home: RepaintBoundary(
              key: _captureKey,
              child: AppLayoutHost(child: page),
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