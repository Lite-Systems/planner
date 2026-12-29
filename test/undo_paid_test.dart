import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    root = await Directory.systemTemp.createTemp('planner_undo_paid_');
    await DatabaseHelper.instance.close();
    await databaseFactory.setDatabasesPath(root.path);
    SharedPreferences.setMockInitialValues({
      'currency': 'USD',
      'usdToEgp': 50.0,
      'usdToSar': 3.75,
      'lastRatesUpdate': DateTime.now().toString(),
    });
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    await root.delete(recursive: true);
  });

  for (final earlier in [null, 'visa']) {
    test(
      'undoing a payment removes its income, wallet before: $earlier',
      () async {
        final projects = ProjectProvider();
        final wallets = WalletProvider();
        final settings = SettingsProvider();
        addTearDown(projects.dispose);
        addTearDown(wallets.dispose);
        addTearDown(settings.dispose);
        while (!settings.areSettingsLoaded) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        await wallets.loadData();
        final cash = wallets.paymentMethods.firstWhere((m) => m.id == 'cash');
        Future<double> balance() async {
          await wallets.refreshFlowTotals();
          return wallets.balanceFor(cash, settings: settings);
        }

        await projects.loadData();
        await projects.addProject(
          Project(id: 'p1', name: 'Demo', description: ''),
        );
        await projects.addTask(
          ProjectTask(
            id: 't1',
            projectId: 'p1',
            name: 'Landing page',
            details: '',
            attachments: const [],
            startDate: DateTime(2026),
            cost: 200,
            currency: 'USD',
            paymentMethodId: earlier,
          ),
        );
        final before = projects.getTasks('p1').single;
        final start = await balance();

        await projects.markTaskPaid('t1', 'p1', 'cash');
        expect(await DatabaseHelper.instance.getIncomes(), hasLength(1));
        expect(await balance(), start + 200);

        await projects.undoPaid(before);
        expect(await DatabaseHelper.instance.getIncomes(), isEmpty);
        expect(await balance(), start);
        final after = projects.getTasks('p1').single;
        expect(after.isPaid, isFalse);
        expect(after.paymentMethodId, earlier);
        expect(after.cost, 200);

        // Taking it back twice changes nothing.
        await projects.undoPaid(before);
        expect(projects.getTasks('p1').single.isPaid, isFalse);
      },
    );
  }
}
