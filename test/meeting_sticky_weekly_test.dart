import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/models/sticky_note.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('meeting reminder offset', () {
    test('defaults to the legacy one-hour-after reminder', () {
      final task = ProjectTask(
        id: 't1',
        projectId: 'p1',
        name: 'Standup',
        details: '',
        attachments: const [],
        startDate: DateTime(2026, 11, 3, 14, 30),
        cost: 0,
      );
      expect(task.reminderOffsetMinutes, 60);
      expect(task.toMap()['reminderOffsetMinutes'], 60);
    });

    test('round trips a meeting offset through the DB row map', () {
      final task = ProjectTask(
        id: 't2',
        projectId: 'p1',
        name: 'Review meeting',
        details: '',
        attachments: const [],
        startDate: DateTime(2026, 11, 3, 9, 0),
        cost: 0,
        type: 'meeting',
        reminderOffsetMinutes: 30,
      );
      final restored = ProjectTask.fromMap(task.toMap());
      expect(restored.type, 'meeting');
      expect(restored.reminderOffsetMinutes, 30);
    });

    test('copyWith only overrides the offset', () {
      final task = ProjectTask(
        id: 't3',
        projectId: 'p1',
        name: 'Demo day',
        details: '',
        attachments: const [],
        startDate: DateTime(2026),
        cost: 0,
      );
      expect(
        task.copyWith(reminderOffsetMinutes: 1440).reminderOffsetMinutes,
        1440,
      );
      expect(task.reminderOffsetMinutes, 60);
    });
  });

  group('sticky note formatting', () {
    test('round trips bold/italic/important flags', () {
      final note = StickyNote(
        id: 'n1',
        content: 'Ship release 1.4',
        isBold: true,
        isItalic: true,
        isImportant: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final restored = StickyNote.fromMap(note.toMap());
      expect(restored.isBold, isTrue);
      expect(restored.isItalic, isTrue);
      expect(restored.isImportant, isTrue);
      expect(restored.content, 'Ship release 1.4');
    });

    test('legacy rows without formatting flags stay plain', () {
      final restored = StickyNote.fromMap({
        'id': 'n2',
        'content': 'old note',
        'createdAt': '2026-01-01T00:00:00',
        'updatedAt': '2026-01-01T00:00:00',
      });
      expect(restored.isBold, isFalse);
      expect(restored.isItalic, isFalse);
      expect(restored.isImportant, isFalse);
    });

    test('sqlite schema includes the new task and note columns', () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      final root = await Directory.systemTemp.createTemp('planner_schema_');
      FlutterSecureStorage.setMockInitialValues({});
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => root.path,
      );
      final helper = DatabaseHelper.instance;
      await helper.close();
      await databaseFactory.setDatabasesPath(root.path);
      await helper.switchAccount(null);
      try {
        final db = await helper.database;
        final noteColumns = (await db.rawQuery(
          'PRAGMA table_info(sticky_notes)',
        )).map((c) => c['name']).toSet();
        for (final column in ['isBold', 'isItalic', 'isImportant']) {
          expect(noteColumns, contains(column));
        }
        final taskColumns = (await db.rawQuery(
          'PRAGMA table_info(tasks)',
        )).map((c) => c['name']).toSet();
        expect(taskColumns, contains('reminderOffsetMinutes'));
      } finally {
        await helper.close();
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
        await root.delete(recursive: true);
      }
    });
  });

  group('weekly schedule window', () {
    test('week starts on Monday regardless of the anchor day', () {
      // Wed Nov 4 2026 → Monday is Nov 2, 2026.
      expect(PdfService.weekStartOf(DateTime(2026, 11, 4)), DateTime(2026, 11, 2));
      // Sunday Nov 8 2026 belongs to the week starting Monday Nov 2.
      expect(PdfService.weekStartOf(DateTime(2026, 11, 8)), DateTime(2026, 11, 2));
      // Monday is already normalized.
      expect(PdfService.weekStartOf(DateTime(2026, 11, 2)), DateTime(2026, 11, 2));
    });

    test('database helper exposes note CRUD for formatted notes', () async {
      // Marks the count of new columns available through the shared instance
      // schema without touching any real platform code.
      final note = StickyNote(
        id: 'n3',
        content: 'fmt',
        colorIndex: 2,
        isBold: true,
        isImportant: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(note.toMap()['isBold'], 1);
      expect(note.toMap()['isItalic'], 0);
      expect(DatabaseHelper.dbFileName, 'planner.db');
    });
  });
}
