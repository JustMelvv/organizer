import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/event_log_reader.dart';
import 'package:personal_os/data/sync/event_log_writer.dart';
import 'package:personal_os/data/sync/field_lww_merge_engine.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_event.dart';
import 'package:personal_os/data/sync/sync_status.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('personal_os_sync_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('2-device concurrent merge keeps different fields and resolves same field deterministically', () async {
    final dbWin = AppDatabase(NativeDatabase.memory());
    final dbAnd = AppDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await dbWin.close();
      await dbAnd.close();
    });

    final syncWin = SyncCoordinator(db: dbWin);
    final syncAnd = SyncCoordinator(db: dbAnd);
    addTearDown(() async {
      await syncWin.dispose();
      await syncAnd.dispose();
    });

    await dbWin.into(dbWin.appSettings).insert(
          AppSettingsCompanion.insert(
            deviceId: 'win-1',
            updatedAt: 1000,
          ),
        );
    await dbAnd.into(dbAnd.appSettings).insert(
          AppSettingsCompanion.insert(
            deviceId: 'and-2',
            updatedAt: 1000,
          ),
        );

    final sharedSyncDir = Directory(p.join(tempDir.path, 'syncthing'));
    await syncWin.setSyncFolder(sharedSyncDir.path);
    await syncAnd.setSyncFolder(sharedSyncDir.path);

    // 1. Windows creates a task and syncs to Android
    final created = await syncWin.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 'task-1',
      op: SyncOp.upsert,
      fields: const <String, Object?>{
        'title': 'Исходная задача',
        'status': 'todo',
        'isImportant': false,
        'isUrgent': false,
        'suppressAutoUrgent': false,
        'sortOrder': 'V',
        'createdAt': 1000,
        'updatedAt': 1000,
        'deletedAt': null,
      },
    );
    expect(created.deviceId, 'win-1');

    await syncAnd.syncNow();
    final initialAnd = await (dbAnd.select(dbAnd.tasks)
          ..where((t) => t.id.equals('task-1')))
        .getSingle();
    expect(initialAnd.title, 'Исходная задача');

    // 2. Offline concurrent edits on different fields + same field (updatedAt/status)
    // Windows renames title
    await syncWin.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 'task-1',
      op: SyncOp.patch,
      fields: const <String, Object?>{
        'title': 'Новое название с ПК',
        'isImportant': true,
      },
    );

    // Small delay so Android's HLC is strictly newer for status/scheduledDate
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await syncAnd.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 'task-1',
      op: SyncOp.patch,
      fields: const <String, Object?>{
        'status': 'in_progress',
        'scheduledDate': '2026-11-27',
      },
    );

    // Both sync
    await syncWin.syncNow();
    await syncAnd.syncNow();

    final finalWin = await (dbWin.select(dbWin.tasks)
          ..where((t) => t.id.equals('task-1')))
        .getSingle();
    final finalAnd = await (dbAnd.select(dbAnd.tasks)
          ..where((t) => t.id.equals('task-1')))
        .getSingle();

    // Different fields from both devices preserved identically!
    expect(finalWin.title, 'Новое название с ПК');
    expect(finalAnd.title, 'Новое название с ПК');
    expect(finalWin.isImportant, isTrue);
    expect(finalAnd.isImportant, isTrue);
    expect(finalWin.status, 'in_progress');
    expect(finalAnd.status, 'in_progress');
    expect(finalWin.scheduledDate, '2026-11-27');
    expect(finalAnd.scheduledDate, '2026-11-27');
  });

  test('FieldLwwMergeEngine resolves same-field conflict by higher HLC, handles delete and out-of-order events', () async {
    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await dbA.close();
      await dbB.close();
    });

    final older = SyncEvent(
      id: 'evt-1',
      hlc: '1764142891000-0001-win-1',
      deviceId: 'win-1',
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 't-100',
      op: SyncOp.upsert,
      fields: const <String, Object?>{
        'title': 'Старое имя',
        'status': 'todo',
        'sortOrder': 'V',
        'createdAt': 1764142891000,
        'updatedAt': 1764142891000,
      },
    );
    final newer = SyncEvent(
      id: 'evt-2',
      hlc: '1764142895000-0000-and-2',
      deviceId: 'and-2',
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 't-100',
      op: SyncOp.patch,
      fields: const <String, Object?>{
        'title': 'Победило новое имя',
      },
    );
    final unknownFuture = SyncEvent(
      id: 'evt-future',
      hlc: '1764142896000-0000-and-2',
      deviceId: 'and-2',
      module: 'finance',
      entityType: 'transaction',
      entityId: 'tx-1',
      op: SyncOp.upsert,
      fields: const <String, Object?>{'amount': 500},
    );
    final deleteEvt = SyncEvent(
      id: 'evt-3',
      hlc: '1764142899000-0000-win-1',
      deviceId: 'win-1',
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 't-101',
      op: SyncOp.delete,
      fields: const <String, Object?>{},
    );

    // Apply in forward order on dbA, reverse/out-of-order on dbB
    final resA = await FieldLwwMergeEngine(dbA)
        .applyEvents(<SyncEvent>[older, newer, unknownFuture, deleteEvt]);
    final resB = await FieldLwwMergeEngine(dbB)
        .applyEvents(<SyncEvent>[newer, older, unknownFuture, deleteEvt]);

    expect(resA.ignoredUnknownModules, 1);
    expect(resB.ignoredUnknownModules, 1);

    final taskA = await (dbA.select(dbA.tasks)
          ..where((t) => t.id.equals('t-100')))
        .getSingle();
    final taskB = await (dbB.select(dbB.tasks)
          ..where((t) => t.id.equals('t-100')))
        .getSingle();

    expect(taskA.title, 'Победило новое имя');
    expect(taskB.title, 'Победило новое имя');
    expect(taskA.status, 'todo');
    expect(taskB.status, 'todo');

    final deletedA = await (dbA.select(dbA.tasks)
          ..where((t) => t.id.equals('t-101')))
        .getSingle();
    expect(deletedA.deletedAt, 1764142899000);

    // Idempotent re-application
    final dupRes = await FieldLwwMergeEngine(dbA)
        .applyEvents(<SyncEvent>[older, newer, unknownFuture, deleteEvt]);
    expect(dupRes.appliedCount, 0);
    expect(dupRes.skippedDuplicates, 4);
  });

  test('EventLogReader safely skips incomplete JSONL tail until newline arrives and reads .sync-conflict files', () async {
    final syncDir = Directory(p.join(tempDir.path, 'sync_tail'));
    const writer = EventLogWriter();
    const reader = EventLogReader();

    const event1 = SyncEvent(
      id: 'e-1',
      hlc: '1764142891000-0000-win-1',
      deviceId: 'win-1',
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 'task-a',
      op: SyncOp.upsert,
      fields: <String, Object?>{'title': 'Готовая строка'},
    );
    await writer.appendEvent(syncDir, event1);

    // Append an incomplete trailing line without '\n'
    final logFile = File(p.join(syncDir.path, 'events', 'win-1', '2025-11.jsonl'));
    const partialLine =
        '{"id":"e-2","hlc":"1764142892000-0000-win-1","deviceId":"win-1","module":"tasks","entityType":"task","entityId":"task-b","op":"upsert","fields":{"title":"Хвост"}}';
    await logFile.writeAsString(
      partialLine.substring(0, 40),
      mode: FileMode.append,
      flush: true,
    );

    final firstChunks = await reader.readIncremental(syncDir, <String, int>{});
    expect(firstChunks.length, 1);
    expect(firstChunks.single.events.length, 1);
    expect(firstChunks.single.events.single.id, 'e-1');

    final offsets = <String, int>{
      firstChunks.single.relativePath: firstChunks.single.newByteOffset,
    };

    // Finish writing the incomplete line with terminating '\n'
    await logFile.writeAsString(
      '${partialLine.substring(40)}\n',
      mode: FileMode.append,
      flush: true,
    );

    // Also drop a .sync-conflict file containing a duplicate + new event
    final conflictFile = File(
      p.join(
        syncDir.path,
        'events',
        'win-1',
        '2025-11.sync-conflict-20261126-win.jsonl',
      ),
    );
    await conflictFile.writeAsString(event1.toJsonLine(), flush: true);

    final secondChunks = await reader.readIncremental(syncDir, offsets);
    final allReadIds = <String>[
      for (final c in secondChunks)
        for (final e in c.events) e.id,
    ];
    expect(allReadIds, containsAll(<String>['e-2', 'e-1']));

    // Merge engine deduplicates e-1 cleanly
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final mergeRes = await FieldLwwMergeEngine(db).applyEvents(
      <SyncEvent>[
        ...firstChunks.single.events,
        for (final c in secondChunks) ...c.events,
      ],
    );
    expect(mergeRes.appliedCount, 2);
    expect(mergeRes.skippedDuplicates, 1);
  });

  test('SyncCoordinator exports existing local entities on first folder attach and generates JSON/Markdown backups', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final sync = SyncCoordinator(db: db);
    addTearDown(sync.dispose);

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: 'local-1',
      op: SyncOp.upsert,
      fields: const <String, Object?>{
        'title': 'Локальная задача до синхронизации',
        'status': 'todo',
        'sortOrder': 'V',
        'createdAt': 1000,
        'updatedAt': 1000,
      },
    );

    final syncDir = Directory(p.join(tempDir.path, 'attached_sync'));
    await sync.setSyncFolder(syncDir.path);

    // Verify initial export wrote JSONL under events/<ownDeviceId>/
    final eventsDir = Directory(p.join(syncDir.path, 'events', sync.deviceId!));
    expect(await eventsDir.exists(), isTrue);
    final jsonlFiles = await eventsDir
        .list()
        .where((e) => e is File && e.path.endsWith('.jsonl'))
        .toList();
    expect(jsonlFiles.length, 1);

    // Verify JSON & Markdown backups
    final jsonBackup = await sync.exportJson();
    final mdBackup = await sync.exportMarkdown();
    expect(await jsonBackup.exists(), isTrue);
    expect(await mdBackup.exists(), isTrue);
    expect(await jsonBackup.readAsString(), contains('Локальная задача до синхронизации'));
    expect(await mdBackup.readAsString(), contains('Локальная задача до синхронизации'));
  });

  test('SyncCoordinator reports error status cleanly when sync folder is inaccessible', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // Create a regular file so trying to treat it as a Syncthing directory fails
    final blockerFile = File(p.join(tempDir.path, 'not_a_directory'));
    await blockerFile.writeAsString('blocker');

    SyncStatusSnapshot? lastStatus;
    final sync = SyncCoordinator(
      db: db,
      onStatusChanged: (s) => lastStatus = s,
    );
    addTearDown(sync.dispose);

    await sync.setSyncFolder(blockerFile.path);
    expect(lastStatus, isNotNull);
    expect(lastStatus!.state, SyncConnectionState.error);
  });
}
