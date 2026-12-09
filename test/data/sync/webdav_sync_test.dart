import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_exporter.dart';
import 'package:personal_os/data/sync/sync_status.dart';
import 'package:personal_os/data/sync/webdav_client.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

/// Minimal in-memory WebDAV HTTP server supporting MKCOL, PROPFIND, PUT, GET & Basic Auth.
class _MockWebDavServer {
  final HttpServer server;
  final String expectedUser;
  final String expectedPass;
  final Duration artificialDelay;
  final Set<String> dirs = <String>{'/'};
  final Map<String, List<int>> files = <String, List<int>>{};

  _MockWebDavServer._(
    this.server,
    this.expectedUser,
    this.expectedPass,
    this.artificialDelay,
  ) {
    server.listen(_handle);
  }

  static Future<_MockWebDavServer> start({
    String user = 'testuser',
    String pass = 'testpass',
    Duration artificialDelay = Duration.zero,
  }) async {
    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return _MockWebDavServer._(srv, user, pass, artificialDelay);
  }

  String get baseUrl => 'http://127.0.0.1:${server.port}/dav/Koofr';

  Future<void> close() => server.close(force: true);

  String _normPath(String rawPath) {
    const prefix = '/dav/Koofr';
    var rel = rawPath.startsWith(prefix) ? rawPath.substring(prefix.length) : rawPath;
    rel = Uri.decodeFull(rel);
    if (!rel.startsWith('/')) rel = '/$rel';
    while (rel.length > 1 && rel.endsWith('/')) {
      rel = rel.substring(0, rel.length - 1);
    }
    return rel;
  }

  Future<void> _handle(HttpRequest req) async {
    if (artificialDelay > Duration.zero) {
      await Future<void>.delayed(artificialDelay);
    }
    final expectedAuth =
        'Basic ${base64Encode(utf8.encode('$expectedUser:$expectedPass'))}';
    final auth = req.headers.value(HttpHeaders.authorizationHeader);
    if (auth != expectedAuth) {
      req.response.statusCode = HttpStatus.unauthorized;
      await req.response.close();
      return;
    }

    final rel = _normPath(req.uri.path);
    switch (req.method) {
      case 'MKCOL':
        dirs.add(rel);
        req.response.statusCode = HttpStatus.created;
        await req.response.close();
      case 'PUT':
        final builder = BytesBuilder(copy: false);
        await for (final chunk in req) {
          builder.add(chunk);
        }
        files[rel] = builder.takeBytes();
        req.response.statusCode = HttpStatus.created;
        await req.response.close();
      case 'GET':
        final data = files[rel];
        if (data == null) {
          req.response.statusCode = HttpStatus.notFound;
        } else {
          req.response.statusCode = HttpStatus.ok;
          req.response.add(data);
        }
        await req.response.close();
      case 'PROPFIND':
        final depth = req.headers.value('Depth') ?? '1';
        if (depth == '0') {
          req.response.statusCode = 207;
          req.response.write(
            '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:">'
            '<d:response><d:href>/dav/Koofr$rel</d:href>'
            '<d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>'
            '<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response></d:multistatus>',
          );
          await req.response.close();
          return;
        }
        if (!dirs.contains(rel) && !files.containsKey(rel)) {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
          return;
        }
        final prefix = rel == '/' ? '/' : '$rel/';
        final buf = StringBuffer(
          '<?xml version="1.0" encoding="utf-8"?><d:multistatus xmlns:d="DAV:">',
        );
        // Self
        buf.write(
          '<d:response><d:href>/dav/Koofr${rel == '/' ? '' : rel}/</d:href>'
          '<d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>'
          '<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>',
        );
        for (final d in dirs) {
          if (d == rel || !d.startsWith(prefix)) continue;
          final rest = d.substring(prefix.length);
          if (rest.contains('/')) continue;
          buf.write(
            '<d:response><d:href>/dav/Koofr$d/</d:href>'
            '<d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>'
            '<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>',
          );
        }
        for (final entry in files.entries) {
          if (!entry.key.startsWith(prefix)) continue;
          final rest = entry.key.substring(prefix.length);
          if (rest.contains('/')) continue;
          buf.write(
            '<d:response><d:href>/dav/Koofr${entry.key}</d:href>'
            '<d:propstat><d:prop><d:resourcetype/>'
            '<d:getcontentlength>${entry.value.length}</d:getcontentlength></d:prop>'
            '<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>',
          );
        }
        buf.write('</d:multistatus>');
        req.response.statusCode = 207;
        req.response.headers.contentType =
            ContentType('application', 'xml', charset: 'utf-8');
        req.response.write(buf.toString());
        await req.response.close();
      default:
        req.response.statusCode = HttpStatus.methodNotAllowed;
        await req.response.close();
    }
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('WebDAV is disabled by default without PIN and accepts custom config', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = container.read(uiPrefsProvider);
    expect(initial.webDavEnabled, isFalse);
    expect(initial.webDavUrl, isEmpty);
    expect(initial.webDavUsername, isEmpty);
    expect(initial.webDavPassword, isEmpty);

    container.read(uiPrefsProvider.notifier).setWebDavConfig(
          enabled: true,
          url: 'https://app.koofr.net/dav/Koofr/OrganizerSync',
          username: 'user@example.com',
          password: 'app-password',
        );

    final updated = container.read(uiPrefsProvider);
    expect(updated.webDavEnabled, isTrue);
    expect(updated.webDavUrl, 'https://app.koofr.net/dav/Koofr/OrganizerSync');
    expect(updated.webDavUsername, 'user@example.com');
    expect(updated.webDavPassword, 'app-password');
  });

  test('Two devices converge cleanly over WebDAV JSONL logs and detect 401', () async {
    final mockDav = await _MockWebDavServer.start();
    addTearDown(mockDav.close);

    final spoolA = await Directory.systemTemp.createTemp('org_dav_a_');
    final spoolB = await Directory.systemTemp.createTemp('org_dav_b_');
    addTearDown(() async {
      if (await spoolA.exists()) await spoolA.delete(recursive: true);
      if (await spoolB.exists()) await spoolB.delete(recursive: true);
    });

    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    await dbA.into(dbA.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'pc-win', updatedAt: 1000),
        );
    await dbB.into(dbB.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'phone-and', updatedAt: 1000),
        );

    SyncStatusSnapshot? lastStatusA;
    final syncA = SyncCoordinator(
      db: dbA,
      onStatusChanged: (s) => lastStatusA = s,
      spoolDirProvider: () async => spoolA,
    );
    final syncB = SyncCoordinator(
      db: dbB,
      spoolDirProvider: () async => spoolB,
    );
    addTearDown(syncA.dispose);
    addTearDown(syncB.dispose);

    const badCfg = WebDavConfig(
      baseUrl: '',
      username: 'testuser',
      password: 'wrong',
    );
    final badDavCfg = WebDavConfig(
      baseUrl: mockDav.baseUrl,
      username: 'testuser',
      password: badCfg.password,
    );
    await syncA.configureWebDav(badDavCfg);
    expect(lastStatusA?.state, SyncConnectionState.error);
    expect(lastStatusA?.errorMessage, contains('401'));

    final goodCfg = WebDavConfig(
      baseUrl: mockDav.baseUrl,
      username: 'testuser',
      password: 'testpass',
    );
    await syncA.configureWebDav(goodCfg);
    await syncB.configureWebDav(goodCfg);

    final repoA = TaskRepository(db: dbA, sync: syncA);
    await repoA.createTask(title: 'Синхронизация через Koofr WebDAV');
    await syncA.syncNow();
    await syncB.syncNow();

    final tasksB = await dbB.select(dbB.tasks).get();
    expect(tasksB.length, 1);
    expect(tasksB.first.title, 'Синхронизация через Koofr WebDAV');
  });

  test('Local mutations never block on slow in-flight WebDAV network sync', () async {
    final slowDav = await _MockWebDavServer.start(
      artificialDelay: const Duration(milliseconds: 500),
    );
    addTearDown(slowDav.close);

    final spoolDir = await Directory.systemTemp.createTemp('org_dav_slow_');
    addTearDown(() async {
      if (await spoolDir.exists()) await spoolDir.delete(recursive: true);
    });

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'pc-fast', updatedAt: 1000),
        );

    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => spoolDir,
    );
    addTearDown(sync.dispose);

    await sync.configureWebDav(
      WebDavConfig(
        baseUrl: slowDav.baseUrl,
        username: 'testuser',
        password: 'testpass',
      ),
      syncImmediately: false,
    );

    final repo = TaskRepository(db: db, sync: sync);
    final taskId = await repo.createTask(title: 'Проверка отклика UI');

    // Start slow WebDAV sync without awaiting it, give Phase 1 a moment to enter HTTP I/O.
    final syncFuture = sync.syncNow();
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final sw = Stopwatch()..start();
    await repo.patchTask(taskId, <String, Object?>{'isImportant': true});
    sw.stop();

    // Must complete almost instantly (< 250ms), well before the multi-step 500ms HTTP sync finishes.
    expect(sw.elapsedMilliseconds, lessThan(250));

    final updated = await (db.select(db.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingle();
    expect(updated.isImportant, isTrue);

    await syncFuture;
  });

  test('Reconciles unspooled local completions when WebDAV connects even if own log file already exists', () async {
    final mockDav = await _MockWebDavServer.start();
    addTearDown(mockDav.close);

    final spoolA = await Directory.systemTemp.createTemp('org_dav_rec_a_');
    final spoolB = await Directory.systemTemp.createTemp('org_dav_rec_b_');
    addTearDown(() async {
      if (await spoolA.exists()) await spoolA.delete(recursive: true);
      if (await spoolB.exists()) await spoolB.delete(recursive: true);
    });

    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    await dbA.into(dbA.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'pc-rec', updatedAt: 1000),
        );
    await dbB.into(dbB.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'and-rec', updatedAt: 1000),
        );

    final cfg = WebDavConfig(
      baseUrl: mockDav.baseUrl,
      username: 'testuser',
      password: 'testpass',
    );

    // Session 1: device A creates a task & habit with WebDAV enabled, syncs to B.
    final syncA1 = SyncCoordinator(db: dbA, spoolDirProvider: () async => spoolA);
    final syncB = SyncCoordinator(db: dbB, spoolDirProvider: () async => spoolB);
    addTearDown(syncB.dispose);

    await syncA1.configureWebDav(cfg);
    await syncB.configureWebDav(cfg);

    final tasksA1 = TaskRepository(db: dbA, sync: syncA1);
    final habitsA1 = HabitRepository(db: dbA, sync: syncA1);
    final taskId = await tasksA1.createTask(title: 'Задача из фона');
    final habitId = await habitsA1.createHabit(name: 'Зарядка');
    await syncA1.syncNow();
    await syncB.syncNow();
    await syncA1.dispose();

    // Session 2: a background isolate without WebDAV config (like old widget/notification)
    // completes the task & marks the habit in SQLite only (no spoolDirProvider!).
    final bgSync = SyncCoordinator(db: dbA);
    await bgSync.initialize();
    final task = await (dbA.select(dbA.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingle();
    final habit = await (dbA.select(dbA.habits)
          ..where((h) => h.id.equals(habitId)))
        .getSingle();
    final today = LocalDate(2026, 12, 4);
    await TaskRepository(db: dbA, sync: bgSync)
        .toggleTaskCompletion(task, today: today);
    await HabitRepository(db: dbA, sync: bgSync).toggleBinaryDay(habit, today);
    await bgSync.dispose();

    // Session 3: main app restarts on device A with existing spool log -> must reconcile & upload!
    final syncA3 = SyncCoordinator(db: dbA, spoolDirProvider: () async => spoolA);
    addTearDown(syncA3.dispose);
    await syncA3.initialize(initialWebDavConfig: cfg);
    await syncB.syncNow();

    final taskOnB = await (dbB.select(dbB.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingle();
    expect(taskOnB.status, TaskStatus.done.value);
    expect(taskOnB.completedAt, isNotNull);

    final logsOnB = await dbB.select(dbB.habitLogs).get();
    expect(logsOnB.length, 1);
    expect(logsOnB.single.habitId, habitId);
    expect(logsOnB.single.dateKey, today.toIsoString());
    expect(logsOnB.single.status, HabitLogStatus.completed.value);
    expect(logsOnB.single.deletedAt, isNull);
  });

  test('Mid-flight mutations during WebDAV sync are flushed and await syncNow waits for completion', () async {
    final slowDav = await _MockWebDavServer.start(
      artificialDelay: const Duration(milliseconds: 120),
    );
    addTearDown(slowDav.close);

    final spoolA = await Directory.systemTemp.createTemp('org_dav_flush_a_');
    final spoolB = await Directory.systemTemp.createTemp('org_dav_flush_b_');
    addTearDown(() async {
      if (await spoolA.exists()) await spoolA.delete(recursive: true);
      if (await spoolB.exists()) await spoolB.delete(recursive: true);
    });

    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    await dbA.into(dbA.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'pc-fl', updatedAt: 1000),
        );
    await dbB.into(dbB.appSettings).insert(
          AppSettingsCompanion.insert(deviceId: 'and-fl', updatedAt: 1000),
        );

    final cfg = WebDavConfig(
      baseUrl: slowDav.baseUrl,
      username: 'testuser',
      password: 'testpass',
    );
    final syncA = SyncCoordinator(db: dbA, spoolDirProvider: () async => spoolA);
    final syncB = SyncCoordinator(db: dbB, spoolDirProvider: () async => spoolB);
    addTearDown(syncA.dispose);
    addTearDown(syncB.dispose);

    await syncA.configureWebDav(cfg, syncImmediately: false);
    await syncB.configureWebDav(cfg, syncImmediately: false);

    final tasksA = TaskRepository(db: dbA, sync: syncA);
    final t1 = await tasksA.createTask(title: 'Первая задача');

    final firstSync = syncA.syncNow();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // Mutate while first sync is in Phase 2 HTTP I/O, then call flushPendingSync().
    final taskRow = await (dbA.select(dbA.tasks)
          ..where((t) => t.id.equals(t1)))
        .getSingle();
    await tasksA.toggleTaskCompletion(taskRow, today: LocalDate(2026, 12, 4));

    await Future.wait(<Future<void>>[
      firstSync,
      syncA.flushPendingSync(),
    ]);

    await syncB.syncNow();
    final taskOnB = await (dbB.select(dbB.tasks)
          ..where((t) => t.id.equals(t1)))
        .getSingle();
    expect(taskOnB.status, TaskStatus.done.value);
  });

  test('Rapid concurrent HabitRepository increments serialize without losing taps', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final sync = SyncCoordinator(db: db);
    addTearDown(sync.dispose);
    await sync.initialize();

    final habits = HabitRepository(db: db, sync: sync);
    final today = LocalDate(2026, 12, 4);
    final id = await habits.createHabit(
      name: 'Вода',
      habitType: HabitType.quantitative,
      targetValue: 2000,
      stepValue: 250,
      unit: 'мл',
      anchorDate: today,
    );
    final habit = await (db.select(db.habits)..where((h) => h.id.equals(id)))
        .getSingle();

    // Fire 4 concurrent increments at once (like fast user tapping).
    await Future.wait(<Future<void>>[
      habits.incrementQuantitativeDay(habit, today),
      habits.incrementQuantitativeDay(habit, today),
      habits.incrementQuantitativeDay(habit, today),
      habits.incrementQuantitativeDay(habit, today),
    ]);

    final log = await (db.select(db.habitLogs)
          ..where((l) => l.id.equals('$id:${today.toIsoString()}')))
        .getSingle();
    expect(log.value, 1000.0);
    expect(log.status, HabitLogStatus.partial.value);
  });

  test('Medication habit description syncs across devices and through backup export/import',
      () async {
    final remoteDir = await Directory.systemTemp.createTemp('org_med_sync_');
    addTearDown(() async {
      if (await remoteDir.exists()) {
        await remoteDir.delete(recursive: true);
      }
    });

    final dbA = AppDatabase(NativeDatabase.memory());
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbA.close);
    addTearDown(dbB.close);

    final syncA = SyncCoordinator(db: dbA);
    final syncB = SyncCoordinator(db: dbB);
    addTearDown(syncA.dispose);
    addTearDown(syncB.dispose);

    await syncA.initialize();
    await syncB.initialize();
    await syncA.setSyncFolder(remoteDir.path);
    await syncB.setSyncFolder(remoteDir.path);

    final habitsA = HabitRepository(db: dbA, sync: syncA);
    final habitId = await habitsA.createHabit(
      name: 'Магний',
      habitType: HabitType.medication,
      description: 'после ужина',
    );
    await syncB.syncNow();

    final onB1 = await (dbB.select(dbB.habits)
          ..where((h) => h.id.equals(habitId)))
        .getSingle();
    expect(onB1.description, 'после ужина');

    await habitsA.updateHabit(habitId, <String, Object?>{
      'description': 'во время еды',
    });
    await syncB.syncNow();

    final onB2 = await (dbB.select(dbB.habits)
          ..where((h) => h.id.equals(habitId)))
        .getSingle();
    expect(onB2.description, 'во время еды');

    // Backup export + import preserves medication description.
    final exporterA = SyncExporter(db: dbA);
    final backupDir = await Directory.systemTemp.createTemp('org_med_bak_');
    addTearDown(() async {
      if (await backupDir.exists()) {
        await backupDir.delete(recursive: true);
      }
    });
    final backupFile = await exporterA.exportBackupJson(backupDir);
    final payload =
        jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;

    final dbC = AppDatabase(NativeDatabase.memory());
    addTearDown(dbC.close);
    await SyncExporter(db: dbC).importBackupMap(payload);
    final onC = await (dbC.select(dbC.habits)
          ..where((h) => h.id.equals(habitId)))
        .getSingle();
    expect(onC.description, 'во время еды');
  });
}
