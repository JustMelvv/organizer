import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/webdav_client.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';
import 'package:personal_os/features/multiwork/multiwork_repository.dart';
import 'package:personal_os/features/multiwork/project_sync_service.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

class _InMemoryWebDavStore {
  final Set<String> dirs = <String>{};
  final Map<String, List<int>> files = <String, List<int>>{};
  int _etagCounter = 0;
  final Map<String, String> etags = <String, String>{};

  String _norm(String path) =>
      path.split('/').where((s) => s.isNotEmpty).join('/');

  void put(String path, List<int> bytes) {
    final key = _norm(path);
    files[key] = List<int>.from(bytes);
    etags[key] = 'etag-${++_etagCounter}';
  }

  List<int>? get(String path) => files[_norm(path)];

  List<WebDavEntry> list(String relPath) {
    final prefix = _norm(relPath);
    final childDirs = <String>{};
    final result = <WebDavEntry>[];

    final allKeys = <String>{...dirs, ...files.keys};
    for (final key in allKeys) {
      if (prefix.isNotEmpty) {
        if (!key.startsWith('$prefix/')) continue;
      }
      final remainder = prefix.isEmpty ? key : key.substring(prefix.length + 1);
      if (remainder.isEmpty) continue;
      final slashIdx = remainder.indexOf('/');
      if (slashIdx >= 0) {
        final dirName = remainder.substring(0, slashIdx);
        if (childDirs.add(dirName)) {
          final full = prefix.isEmpty ? dirName : '$prefix/$dirName';
          result.add(
            WebDavEntry(
              name: dirName,
              relativePath: full,
              isCollection: true,
            ),
          );
        }
      } else if (dirs.contains(key)) {
        if (childDirs.add(remainder)) {
          result.add(
            WebDavEntry(
              name: remainder,
              relativePath: key,
              isCollection: true,
            ),
          );
        }
      } else {
        final bytes = files[key]!;
        result.add(
          WebDavEntry(
            name: remainder,
            relativePath: key,
            isCollection: false,
            contentLength: bytes.length,
            etag: etags[key],
          ),
        );
      }
    }
    return result;
  }
}

class _FakeWebDavClient extends WebDavClient {
  final _InMemoryWebDavStore store;

  _FakeWebDavClient(super.config, this.store);

  @override
  void openSession() {}

  @override
  void closeSession({bool force = false}) {}

  @override
  Future<void> ensureDirectory(String relPath) async {
    final parts = relPath.split('/').where((s) => s.isNotEmpty).toList();
    var current = '';
    for (final part in parts) {
      current = current.isEmpty ? part : '$current/$part';
      store.dirs.add(current);
    }
  }

  @override
  Future<List<WebDavEntry>> listDirectory(String relPath) async {
    return store.list(relPath);
  }

  @override
  Future<List<int>?> downloadFile(String relPath) async {
    return store.get(relPath);
  }

  @override
  Future<void> uploadBytes(
    String relPath,
    List<int> bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    store.put(relPath, bytes);
  }
}

Future<({
  AppDatabase db,
  SyncCoordinator sync,
  TaskRepository taskRepo,
  MultiworkRepository mwRepo,
})> _createEnv({String? deviceId}) async {
  final db = AppDatabase(NativeDatabase.memory());
  if (deviceId != null) {
    await db.into(db.appSettings).insert(
          AppSettingsCompanion.insert(
            id: const Value('singleton'),
            deviceId: deviceId,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }
  final sync = SyncCoordinator(db: db);
  await sync.initialize();
  final taskRepo = TaskRepository(db: db, sync: sync);
  final mwRepo = MultiworkRepository(db: db, sync: sync);
  return (db: db, sync: sync, taskRepo: taskRepo, mwRepo: mwRepo);
}

void main() {
  group('Multiwork description edit commit logs', () {
    test('logs add, edit, clear transitions and ignores whitespace no-ops', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      final owner = await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Спецификация',
        projectId: projectId,
      );

      // No-op whitespace description on empty task -> no extra log.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': '   ',
      });
      var logs = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId))
            ..orderBy([(l) => OrderingTerm.asc(l.occurredAt)]))
          .get();
      expect(logs.map((l) => l.summaryRu).toList(), <String>['создал задачу']);

      // Add description.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': 'Первая версия описания',
      });
      // Edit description.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': 'Обновлённое описание',
      });
      // Rapid second edit by same actor coalesces cleanly.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': 'Обновлённое описание 2',
      });
      // Edit with identical text is ignored.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': '  Обновлённое описание 2  ',
      });
      // Clear description.
      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': '',
      });

      logs = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId))
            ..orderBy([
              (l) => OrderingTerm.asc(l.occurredAt),
              (l) => OrderingTerm.asc(l.id),
            ]))
          .get();

      expect(
        logs.map((l) => l.summaryRu).toList(),
        <String>[
          'создал задачу',
          'добавил описание',
          'изменил описание',
          'удалил описание',
        ],
      );
      for (final log in logs) {
        expect(log.actorMemberId, owner.id);
        expect(log.actorNickname, 'Алиса');
      }
    });

    test('different member editing description immediately is logged separately', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      final alice = await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final bob = await env.mwRepo.addMember(
        projectId: projectId,
        nickname: 'Боб',
        permissions: const MultiworkPermissions.owner(),
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Дизайн',
        projectId: projectId,
        descriptionMd: 'Начальный текст',
      );

      await env.taskRepo.patchTask(
        taskId,
        <String, Object?>{'descriptionMd': 'Правка Алисы'},
        actorMemberId: alice.id,
      );
      await env.taskRepo.patchTask(
        taskId,
        <String, Object?>{'descriptionMd': 'Правка Боба'},
        actorMemberId: bob.id,
      );

      final logs = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.summaryRu.equals('изменил описание'))
            ..orderBy([(l) => OrderingTerm.asc(l.occurredAt)]))
          .get();

      expect(logs.length, 2);
      expect(logs[0].actorMemberId, alice.id);
      expect(logs[0].actorNickname, 'Алиса');
      expect(logs[1].actorMemberId, bob.id);
      expect(logs[1].actorNickname, 'Боб');
    });

    test('combined deadline and description edit records both in summary', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Релиз',
        projectId: projectId,
      );

      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'deadline': '2026-06-15',
        'descriptionMd': 'Чеклист релиза',
      });

      final log = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('updated')))
          .getSingle();

      expect(log.summaryRu, contains('изменил дедлайн'));
      expect(log.summaryRu, contains('добавил описание'));
    });
  });

  group('Multiwork completedBy and actor attribution in logs', () {
    test('toggleTaskCompletion resolves current member and fresh nickname when actor omitted', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      final owner = await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Починить баг',
        projectId: projectId,
      );
      final task = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();

      // Complete without passing actorMemberId / actorNickname.
      await env.taskRepo.toggleTaskCompletion(task);

      final doneTask = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(doneTask.status, TaskStatus.done.value);
      expect(doneTask.completedByMemberId, owner.id);

      final completedLog = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('completed')))
          .getSingle();
      expect(completedLog.actorMemberId, owner.id);
      expect(completedLog.actorNickname, 'Алиса');
      expect(completedLog.summaryRu, 'выполнил задачу');

      // Reopen without passing actor args.
      await env.taskRepo.toggleTaskCompletion(doneTask);
      final reopened = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(reopened.status, TaskStatus.todo.value);
      expect(reopened.completedByMemberId, isNull);

      final reopenLog = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.summaryRu.equals('вернул в работу')))
          .getSingle();
      expect(reopenLog.actorMemberId, owner.id);
      expect(reopenLog.actorNickname, 'Алиса');
    });

    test('patchTask status=done auto-fills completedByMemberId and logs actor', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      final owner = await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Через таблицу',
        projectId: projectId,
      );

      await env.taskRepo.patchTask(taskId, <String, Object?>{
        'status': TaskStatus.done.value,
      });

      final doneTask = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(doneTask.completedByMemberId, owner.id);
      expect(doneTask.completedAt, isNotNull);

      final completedLog = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('completed')))
          .getSingle();
      expect(completedLog.actorMemberId, owner.id);
      expect(completedLog.actorNickname, 'Алиса');
    });

    test('recurring task completion sets completedByMemberId on history snapshot and log', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      final owner = await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Стендап',
        projectId: projectId,
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          interval: 1,
        ),
      );
      final task = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();

      await env.taskRepo.toggleTaskCompletion(task);

      final historyRows = await (env.db.select(env.db.tasks)
            ..where((t) => t.status.equals(TaskStatus.done.value)))
          .get();
      expect(historyRows.length, 1);
      expect(historyRows.first.completedByMemberId, owner.id);

      final completedLog = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('completed')))
          .getSingle();
      expect(completedLog.actorMemberId, owner.id);
      expect(completedLog.actorNickname, 'Алиса');
    });

    test('removed member resolves to Бывший участник', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Team');
      await env.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      final bob = await env.mwRepo.addMember(
        projectId: projectId,
        nickname: 'Боб',
      );
      await env.mwRepo.removeMember(
        projectId: projectId,
        memberId: bob.id,
      );
      final taskId = await env.taskRepo.createTask(
        title: 'Архивная задача',
        projectId: projectId,
      );
      final task = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();

      await env.taskRepo.toggleTaskCompletion(
        task,
        actorMemberId: bob.id,
      );

      final log = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('completed')))
          .getSingle();
      expect(log.actorMemberId, bob.id);
      expect(log.actorNickname, 'Бывший участник');
    });

    test('solo project keeps actor fields null when omitted', () async {
      final env = await _createEnv();
      addTearDown(() async {
        await env.sync.dispose();
        await env.db.close();
      });

      final projectId = await env.taskRepo.createProject(name: 'Personal');
      final taskId = await env.taskRepo.createTask(
        title: 'Личная задача',
        projectId: projectId,
      );
      final task = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();

      await env.taskRepo.toggleTaskCompletion(task);

      final done = await (env.db.select(env.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(done.completedByMemberId, isNull);

      final log = await (env.db.select(env.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId) & l.actionType.equals('completed')))
          .getSingle();
      expect(log.actorMemberId, isNull);
      expect(log.actorNickname, isNull);
    });

    test('two-device sync preserves completedBy, description log, and fills missing nickname on export', () async {
      final store = _InMemoryWebDavStore();
      final ownerEnv = await _createEnv(deviceId: 'owner-dev-1');
      final memberEnv = await _createEnv(deviceId: 'member-dev-2');
      final ownerSync = ProjectSyncCoordinator(
        db: ownerEnv.db,
        sync: ownerEnv.sync,
        clientFactory: (cfg) => _FakeWebDavClient(cfg.toScopedWebDavConfig(), store),
      );
      final memberSync = ProjectSyncCoordinator(
        db: memberEnv.db,
        sync: memberEnv.sync,
        clientFactory: (cfg) => _FakeWebDavClient(cfg.toScopedWebDavConfig(), store),
      );
      addTearDown(() async {
        await ownerSync.dispose();
        await memberSync.dispose();
        await ownerEnv.sync.dispose();
        await memberEnv.sync.dispose();
        await ownerEnv.db.close();
        await memberEnv.db.close();
      });

      final projectId = await ownerEnv.taskRepo.createProject(name: 'Shared');
      await ownerEnv.mwRepo.enableMultiwork(
        projectId: projectId,
        ownerNickname: 'Алиса',
      );
      await ownerEnv.mwRepo.saveWebDavConfig(
        projectId: projectId,
        preset: WebDavProviderPreset.custom,
        url: 'https://dav.example.test',
        username: 'u',
        password: 'p',
      );
      final bob = await ownerEnv.mwRepo.addMember(
        projectId: projectId,
        nickname: 'Боб',
        permissions: const MultiworkPermissions.owner(),
      );
      final inviteCode = await ownerEnv.mwRepo.generateInviteCode(
        projectId: projectId,
        memberId: bob.id,
      );
      final decoded = memberEnv.mwRepo.decodeInviteCode(inviteCode);
      expect(decoded.isSuccess, isTrue);
      await memberEnv.mwRepo.joinProjectByInvite(
        decoded.payload!,
        verifyRemoteAccess: false,
      );

      final taskId = await ownerEnv.taskRepo.createTask(
        title: 'Общая задача',
        projectId: projectId,
      );

      // Owner pushes project, member roster, and task.
      final ownerPush = await ownerSync.syncProject(projectId);
      expect(ownerPush.state.name, 'synced');

      // Member pulls.
      final memberPull = await memberSync.syncProject(projectId);
      expect(memberPull.state.name, 'synced');

      // Member edits description and completes task WITHOUT explicit actor args.
      await memberEnv.taskRepo.patchTask(taskId, <String, Object?>{
        'descriptionMd': 'Готово со стороны Боба',
      });
      final taskOnMember = await (memberEnv.db.select(memberEnv.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      await memberEnv.taskRepo.toggleTaskCompletion(taskOnMember);

      // Also insert a legacy log row with actorMemberId set but null nickname.
      await memberEnv.db.into(memberEnv.db.activityLogs).insert(
            ActivityLogsCompanion.insert(
              id: 'legacy-log-1',
              scopeProjectId: Value(projectId),
              taskId: taskId,
              taskTitle: 'Общая задача',
              actorMemberId: Value(bob.id),
              actorNickname: const Value(null),
              actionType: 'updated',
              summaryRu: 'обновил задачу',
              occurredAt: DateTime.now().millisecondsSinceEpoch,
              logicalChangeId: 'legacy-change-1',
            ),
          );

      // Member pushes updates; owner pulls them.
      await memberSync.syncProject(projectId);
      await ownerSync.syncProject(projectId);

      final taskOnOwner = await (ownerEnv.db.select(ownerEnv.db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(taskOnOwner.status, TaskStatus.done.value);
      expect(taskOnOwner.completedByMemberId, bob.id);
      expect(taskOnOwner.descriptionMd, 'Готово со стороны Боба');

      final ownerLogs = await (ownerEnv.db.select(ownerEnv.db.activityLogs)
            ..where((l) => l.taskId.equals(taskId)))
          .get();

      final completedLog =
          ownerLogs.singleWhere((l) => l.actionType == 'completed');
      expect(completedLog.actorMemberId, bob.id);
      expect(completedLog.actorNickname, 'Боб');

      final descLog =
          ownerLogs.singleWhere((l) => l.summaryRu == 'добавил описание');
      expect(descLog.actorMemberId, bob.id);
      expect(descLog.actorNickname, 'Боб');

      final legacyLog =
          ownerLogs.singleWhere((l) => l.id == 'legacy-log-1');
      expect(legacyLog.actorMemberId, bob.id);
      expect(legacyLog.actorNickname, 'Боб');
    });
  });
}
