import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/core/sync/sync_store.dart';
import 'package:planner/core/utils/project_colors.dart';
import 'package:planner/models/project.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final helper = DatabaseHelper.instance;
  late Directory directory;

  Project project(String id) => Project(id: id, name: id, description: '');

  Future<ProjectProvider> restarted() async {
    await helper.close();
    final provider = ProjectProvider();
    await provider.loadData();
    return provider;
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('planner_project_color_');
    await databaseFactory.setDatabasesPath(directory.path);
    await helper.close();
  });

  tearDown(() async {
    await helper.close();
    await directory.delete(recursive: true);
  });

  test('a chosen colour survives a restart and leaves the row alone', () async {
    var provider = await restarted();
    await provider.addProject(project('a'));
    await provider.addProject(project('b'));
    final automatic = ProjectColors.automatic('a');
    expect(provider.projectColor('a'), automatic);
    final db = await helper.database;
    final row = (await db.query('projects', where: "id='a'")).single;

    final chosen = (automatic + 1) % ProjectColors.hues.length;
    var notified = 0;
    provider.addListener(() => notified++);
    await provider.setProjectColor('a', chosen);
    await provider.setProjectColor('a', chosen);
    expect(notified, 1);
    expect((await db.query('projects', where: "id='a'")).single, row);

    provider = await restarted();
    expect(provider.projectColor('a'), chosen);
    expect(provider.projectColor('b'), ProjectColors.automatic('b'));
  });

  test('deleting a project removes its colour only', () async {
    final provider = await restarted();
    await provider.addProject(project('a'));
    await provider.addProject(project('b'));
    await provider.setProjectColor('a', 3);
    await provider.setProjectColor('b', 3);
    await helper.setAccountPreference('currency', 'USD');
    await provider.deleteProject('a');
    expect(await helper.getProjectColors(), {'b': 3});
    expect(await helper.accountPreferences(), containsPair('currency', 'USD'));
    expect(provider.projectColor('a'), ProjectColors.automatic('a'));
  });

  test('a colour this version does not know falls back', () async {
    await helper.setAccountPreference('projectColor:a', 9);
    await helper.setAccountPreference('projectColor:b', 'blue');
    final provider = await restarted();
    expect(provider.projectColor('a'), ProjectColors.automatic('a'));
    expect(provider.projectColor('b'), ProjectColors.automatic('b'));
  });

  test('a colour waits for upload as its own setting', () async {
    await helper.switchAccount('color-test');
    try {
      final provider = ProjectProvider();
      await provider.loadData();
      await provider.addProject(project('a'));
      final store = SyncStore(await helper.database);
      final before = await store.pending();
      await provider.setProjectColor('a', 2);
      final added = [
        for (final row in await store.pending())
          if (!before.any((old) => old['record_id'] == row['record_id'])) row,
      ];
      expect(added.single['entity'], 'account_settings');
      expect(added.single['record_id'], 'projectColor:a');

      // The other way: a colour chosen on another device.
      await store.applyPull(
        [
          {
            'entity': 'account_settings',
            'record_id': 'projectColor:remote',
            'group_key': 'account_settings:projectColor:remote',
            'version': 1,
            'deleted': false,
            'payload': {'id': 'projectColor:remote', 'value': '1'},
          },
        ],
        1,
        (_, payload) async => payload,
      );
      await provider.loadData();
      expect(provider.projectColor('remote'), 1);
    } finally {
      await helper.switchAccount(null);
    }
  });
}
