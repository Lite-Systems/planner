import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/morning_brief_service.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/settings/settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Projects extends ProjectProvider {
  @override
  List<Project> get projects => [
    Project(id: 'p', name: 'Work', description: ''),
  ];
  @override
  List<ProjectTask> getTasks(String projectId) => [
    ProjectTask(
      id: 'late',
      projectId: 'p',
      name: 'Late',
      details: '',
      attachments: [],
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime.now().subtract(const Duration(days: 2)),
      cost: 0,
    ),
  ];
}

class _Translations extends AssetLoader {
  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

// Alone in its file: NotificationService initializes once per isolate, so
// sharing one would skip the setup under test here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'allowing exact alarms in system settings reschedules on time',
    (tester) async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final messenger = tester.binding.defaultBinaryMessenger;
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      var allowed = false;
      var requests = 0;
      final modes = <String>[];
      messenger.setMockMethodCallHandler(notifications, (call) async {
        switch (call.method) {
          case 'initialize':
            return true;
          case 'canScheduleExactNotifications':
            return allowed;
          case 'requestExactAlarmsPermission':
            requests++;
            return false;
          case 'zonedSchedule':
            final specifics = (call.arguments as Map)['platformSpecifics'];
            modes.add((specifics as Map)['scheduleMode'] as String);
        }
        return null;
      });
      const timezone = MethodChannel('flutter_timezone');
      messenger.setMockMethodCallHandler(
        timezone,
        (_) async => {'identifier': 'Africa/Cairo'},
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(notifications, null);
        messenger.setMockMethodCallHandler(timezone, null);
      });
      final settings = SettingsProvider();
      final projects = _Projects();
      final service = MorningBriefService(
        settings: settings,
        projects: projects,
        locale: LocaleProvider(),
      );
      await EasyLocalization.ensureInitialized();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider<ProjectProvider>.value(value: projects),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
            ChangeNotifierProvider(create: (_) => WalletProvider()),
            Provider<MorningBriefService?>.value(value: service),
          ],
          child: EasyLocalization(
            supportedLocales: const [Locale('en'), Locale('ar')],
            startLocale: const Locale('en'),
            saveLocale: false,
            path: 'assets/translations',
            assetLoader: _Translations(),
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
      await tester.pumpAndSettle();
      await service.refresh();
      expect(modes, hasLength(5));
      expect(modes.toSet(), {'inexactAllowWhileIdle'});

      final tile = find.text('On-time reminders');
      await tester.scrollUntilVisible(
        tile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(requests, 1);

      modes.clear();
      allowed = true;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('Reminders and briefs arrive on time'), findsOneWidget);
      expect(modes, hasLength(5));
      expect(modes.toSet(), {'exactAllowWhileIdle'});
      expect(tester.takeException(), isNull);
      service.dispose();
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
