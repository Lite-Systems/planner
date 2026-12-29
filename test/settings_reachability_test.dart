import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/widgets/app_list_section.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/screens/settings/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('core settings toggles persist', (tester) async {
    await EasyLocalization.ensureInitialized();
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    final scrollable = find.byType(Scrollable);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        startLocale: const Locale('en'),
        path: 'assets/translations',
        assetLoader: _Translations(),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: Builder(
            builder: (context) => CupertinoApp(
              theme: AppThems.lightTheme(),
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const AppLayoutHost(child: SettingsScreen()),
            ),
          ),
        ),
      ),
    );
    while (!settings.areSettingsLoaded) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    final initialHide = settings.hideAmounts;
    await tester.pumpAndSettle();

    expect(find.text('General'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Hide Amounts'),
      200,
      scrollable: scrollable.first,
    );
    await tester.pumpAndSettle();
    final hideSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('Hide Amounts'),
        matching: find.byType(AppSwitchRow),
      ),
      matching: find.byType(CupertinoSwitch),
    );
    expect(hideSwitch, findsOneWidget);
    await tester.tap(hideSwitch);
    await tester.pumpAndSettle();
    expect(settings.hideAmounts, isNot(initialHide));

    final briefKey = find.byKey(const ValueKey('morning-brief-switch'));
    await tester.scrollUntilVisible(briefKey, 200, scrollable: scrollable.first);
    await tester.pumpAndSettle();
    final briefWasOn = settings.morningBriefEnabled;
    await tester.tap(briefKey);
    await tester.pumpAndSettle();
    expect(settings.morningBriefEnabled, isNot(briefWasOn));

    await tester.scrollUntilVisible(
      find.text('Reset All Data'),
      200,
      scrollable: scrollable.first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Reset All Data'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}