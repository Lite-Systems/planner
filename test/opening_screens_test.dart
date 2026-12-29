import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/screens/settings/auth_screen.dart';
import 'package:planner/screens/splash/splash_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _captureKey = ValueKey('opening-capture');
const _captureDirectory = String.fromEnvironment('DASHBOARD_CAPTURE_DIR');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader(AppText.family);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      font.addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'),
      );
    }
    await font.load();
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });

  for (final (width, height, language, dark, scale) in [
    (320.0, 500.0, 'en', true, 1.6),
    (390.0, 844.0, 'ar', true, 1.0),
    (1280.0, 900.0, 'en', false, 1.0),
  ]) {
    testWidgets('the start and lock screens fit ${width.toInt()}/$language', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'isBiometricEnabled': true});
      await EasyLocalization.ensureInitialized();
      tester.view.physicalSize = Size(width, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/local_auth'),
        (call) async =>
            call.method == 'getAvailableBiometrics' ? <String>[] : false,
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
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
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: RepaintBoundary(key: _captureKey, child: child),
                ),
                home: const SplashScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(AppMark), findsOneWidget);
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
      await _capture(tester, '9-start-${width.toInt()}');
      expect(tester.takeException(), isNull);

      // This device has no lock of its own, so it stays locked and offers to try again.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      final unlock = find.byType(CupertinoButton);
      expect(unlock, findsOneWidget);
      expect(tester.getSize(unlock).height, greaterThanOrEqualTo(44));
      await _capture(tester, '9-lock-${width.toInt()}');
      await tester.tap(unlock);
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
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
