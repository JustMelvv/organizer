import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/hlc/hlc_clock.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_event.dart';
import 'package:personal_os/data/sync/webdav_client.dart';
import 'package:personal_os/features/multiwork/multiwork_providers.dart';
import 'package:personal_os/features/multiwork/project_notification_settings_dialog.dart';

class _FakeWebDavClient extends WebDavClient {
  final Map<String, List<int>> files = <String, List<int>>{};
  final Set<String> dirs = <String>{};

  _FakeWebDavClient()
      : super(
          const WebDavConfig(
            baseUrl: 'https://fake.example.com/dav',
            username: 'u',
            password: 'p',
            remoteRoot: 'OrganizerProjects/proj-1',
          ),
        );

  @override
  void openSession() {}

  @override
  void closeSession({bool force = false}) {}

  @override
  Future<void> ensureDirectory(String relativePath) async {
    dirs.add(relativePath);
  }

  @override
  Future<List<WebDavEntry>> listDirectory(String relativePath) async {
    final normalized =
        relativePath.replaceAll(RegExp(r'^/+|/+$'), '');
    final prefix = normalized.isEmpty ? '' : '$normalized/';
    final seenDirs = <String>{};
    final result = <WebDavEntry>[];

    for (final path in files.keys) {
      if (!path.startsWith(prefix)) continue;
      final rest = path.substring(prefix.length);
      final slashIdx = rest.indexOf('/');
      if (slashIdx >= 0) {
        final dirName = rest.substring(0, slashIdx);
        if (seenDirs.add(dirName)) {
          result.add(
            WebDavEntry(
              name: dirName,
              relativePath: '$prefix$dirName',
              isCollection: true,
            ),
          );
        }
      } else if (rest.isNotEmpty) {
        result.add(
          WebDavEntry(
            name: rest,
            relativePath: path,
            isCollection: false,
            contentLength: files[path]!.length,
            etag: 'len-${files[path]!.length}',
          ),
        );
      }
    }
    return result;
  }

  @override
  Future<Uint8List?> downloadFile(String relativePath) async {
    final bytes = files[relativePath];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<void> uploadBytes(
    String relativePath,
    List<int> bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    files[relativePath] = List<int>.from(bytes);
  }

  void putJsonlEvents(String relativePath, List<SyncEvent> events) {
    final buffer = StringBuffer();
    for (final ev in events) {
      buffer.write(ev.toJsonLine());
    }
    files[relativePath] = utf8.encode(buffer.toString());
  }
}

String _hlc(int epochMs, {int counter = 0, String device = 'peer-dev'}) =>
    HlcTimestamp(epochMs: epochMs, counter: counter, deviceId: device)
        .toString();

Task _makeTask({
  required String id,
  String projectId = 'proj-1',
  String title = 'Подготовить отчёт',
  String status = 'todo',
  String? descriptionMd,
  String? scheduledDate,
  String? deadline,
  String? sectionId,
  bool isImportant = false,
  bool isUrgent = false,
  String? creatorMemberId = 'me',
  String? assigneeMemberId,
  String? completedByMemberId,
  int? completedAt,
  int? deletedAt,
}) {
  return Task(
    id: id,
    title: title,
    descriptionMd: descriptionMd ?? '',
    areaId: null,
    projectId: projectId,
    sectionId: sectionId,
    status: status,
    isImportant: isImportant,
    isUrgent: isUrgent,
    suppressAutoUrgent: false,
    isEvent: false,
    scheduledDate: scheduledDate,
    scheduledTime: null,
    deadline: deadline,
    recurrenceJson: null,
    reminderOffsetsJson: null,
    linkedHabitId: null,
    assigneeMemberId: assigneeMemberId,
    creatorMemberId: creatorMemberId,
    completedByMemberId: completedByMemberId,
    sortOrder: 'a0',
    completedAt: completedAt,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: deletedAt,
  );
}

ProjectMember _makeMember({
  required String id,
  String projectId = 'proj-1',
  String nickname = 'Никси',
  bool isOwner = false,
  bool isRemoved = false,
  bool canCreate = true,
  bool canEdit = true,
}) {
  return ProjectMember(
    id: id,
    projectId: projectId,
    nickname: nickname,
    isOwner: isOwner,
    canViewOthers: true,
    canCreate: canCreate,
    canEdit: canEdit,
    canDelete: false,
    canAssign: false,
    canManageSections: false,
    inviteVersion: 1,
    isRemoved: isRemoved,
    createdAt: 1000,
    updatedAt: 1000,
  );
}

void main() {
  final baseNow = DateTime.utc(2027, 1, 2, 12, 0, 0);
  final nowMs = baseNow.millisecondsSinceEpoch;

  group('ProjectNotificationSettings', () {
    test('defaults and JSON round-trip', () {
      const defaults = ProjectNotificationSettings.defaults;
      expect(defaults.enabled, isTrue);
      expect(defaults.onTaskCreated, isTrue);
      expect(defaults.onTaskAssignedToMe, isTrue);
      expect(defaults.onMyTaskCompleted, isTrue);
      expect(defaults.onAnyTaskCompleted, isFalse);
      expect(defaults.onTaskUpdated, isFalse);
      expect(defaults.onTaskDeleted, isTrue);
      expect(defaults.onMemberChanged, isTrue);
      expect(defaults.onlyFromOthers, isTrue);

      final custom = defaults.copyWith(
        enabled: false,
        onTaskCreated: false,
        onAnyTaskCompleted: true,
        onTaskUpdated: true,
        onlyFromOthers: false,
      );
      final encoded = custom.toJsonString();
      final decoded = ProjectNotificationSettings.tryParseJson(encoded);
      expect(decoded, equals(custom));
      expect(decoded.summaryRu(), 'Отключены');

      expect(
        ProjectNotificationSettings.tryParseJson('not valid json'),
        equals(defaults),
      );
      expect(
        ProjectNotificationSettings.tryParseJson(null),
        equals(defaults),
      );
    });

    test('persists independently per project in local_prefs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final store = ProjectNotificationSettingsStore(db);

      const s1 = ProjectNotificationSettings(
        enabled: false,
        onTaskUpdated: true,
      );
      const s2 = ProjectNotificationSettings(
        enabled: true,
        onAnyTaskCompleted: true,
        onTaskDeleted: false,
      );

      await store.save('proj-1', s1);
      await store.save('proj-2', s2);

      expect(await store.load('proj-1'), equals(s1));
      expect(await store.load('proj-2'), equals(s2));
      expect(
        await store.load('proj-missing'),
        equals(ProjectNotificationSettings.defaults),
      );
    });
  });

  group('ProjectNotificationEvaluator', () {
    final nixi = _makeMember(id: 'nixi', nickname: 'Никси');
    final me = _makeMember(id: 'me', nickname: 'Макс', isOwner: true);
    final members = <String, ProjectMember>{'nixi': nixi, 'me': me};

    test('master switch off suppresses every event type', () {
      final notifications = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Сайт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          enabled: false,
          onTaskCreated: true,
          onTaskAssignedToMe: true,
          onMyTaskCompleted: true,
          onAnyTaskCompleted: true,
          onTaskUpdated: true,
          onTaskDeleted: true,
          onMemberChanged: true,
          onlyFromOthers: false,
        ),
        newEvents: <SyncEvent>[
          SyncEvent(
            id: 'e1',
            hlc: _hlc(nowMs - 1000),
            deviceId: 'peer-dev',
            module: SyncModule.tasks,
            entityType: SyncEntityType.task,
            entityId: 't-1',
            op: SyncOp.upsert,
            fields: const <String, Object?>{
              'projectId': 'proj-1',
              'title': 'Новая',
              'creatorMemberId': 'nixi',
            },
          ),
          SyncEvent(
            id: 'e2',
            hlc: _hlc(nowMs - 500),
            deviceId: 'peer-dev',
            module: SyncModule.tasks,
            entityType: SyncEntityType.projectMember,
            entityId: 'bob',
            op: SyncOp.upsert,
            fields: const <String, Object?>{
              'projectId': 'proj-1',
              'nickname': 'Боб',
            },
          ),
        ],
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(notifications, isEmpty);
    });

    test('onlyFromOthers suppresses self-authored actions', () {
      final createByMe = SyncEvent(
        id: 'e-self',
        hlc: _hlc(nowMs - 1000, device: 'other-my-dev'),
        deviceId: 'other-my-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: 't-self',
        op: SyncOp.upsert,
        fields: const <String, Object?>{
          'projectId': 'proj-1',
          'title': 'Моя задача',
          'creatorMemberId': 'me',
        },
      );

      final suppressed = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Сайт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onlyFromOthers: true),
        newEvents: <SyncEvent>[createByMe],
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(suppressed, isEmpty);

      final allowed = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Сайт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onlyFromOthers: false),
        newEvents: <SyncEvent>[createByMe],
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(allowed, hasLength(1));
      expect(allowed.single.kind, ProjectNotificationEventKind.taskCreated);
    });

    test('onTaskCreated emits exact Russian text and respects toggle', () {
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-create',
          hlc: _hlc(nowMs - 2000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-new',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'title': 'Сделать макет',
            'creatorMemberId': 'nixi',
          },
        ),
        SyncEvent(
          id: 'ev-log',
          hlc: _hlc(nowMs - 1900),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.activityLog,
          entityId: 'log-1',
          op: SyncOp.upsert,
          fields: <String, Object?>{
            'scopeProjectId': 'proj-1',
            'taskId': 't-new',
            'actorMemberId': 'nixi',
            'actorNickname': 'Никси',
            'actionType': 'created',
            'occurredAt': nowMs - 1900,
          },
        ),
      ];

      final on = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Редизайн',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskCreated: true),
        newEvents: events,
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(on, hasLength(1));
      expect(on.single.title, 'Проект «Редизайн»');
      expect(
        on.single.body,
        'Пользователь Никси добавил(а) задачу «Сделать макет» в проект «Редизайн»',
      );

      final off = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Редизайн',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskCreated: false),
        newEvents: events,
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(off, isEmpty);
    });

    test('onTaskAssignedToMe emits exact Russian text and respects toggle', () {
      final existing = _makeTask(
        id: 't-assign',
        title: 'Проверить API',
        creatorMemberId: 'nixi',
        assigneeMemberId: null,
      );
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-assign',
          hlc: _hlc(nowMs - 1000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-assign',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'assigneeMemberId': 'me',
          },
        ),
        SyncEvent(
          id: 'ev-assign-log',
          hlc: _hlc(nowMs - 900),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.activityLog,
          entityId: 'log-assign',
          op: SyncOp.upsert,
          fields: <String, Object?>{
            'scopeProjectId': 'proj-1',
            'taskId': 't-assign',
            'actorMemberId': 'nixi',
            'actorNickname': 'Никси',
            'actionType': 'updated',
            'occurredAt': nowMs - 900,
          },
        ),
      ];

      final on = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Бэкенд',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          onTaskAssignedToMe: true,
          onTaskUpdated: false,
        ),
        newEvents: events,
        existingTasksById: <String, Task>{'t-assign': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(on, hasLength(1));
      expect(
        on.single.body,
        'Никси назначил(а) вас исполнителем задачи «Проверить API»',
      );

      final off = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Бэкенд',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          onTaskAssignedToMe: false,
          onTaskUpdated: false,
        ),
        newEvents: events,
        existingTasksById: <String, Task>{'t-assign': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(off, isEmpty);
    });

    test('onMyTaskCompleted and onAnyTaskCompleted emit exact Russian text', () {
      final myTask = _makeTask(
        id: 't-my',
        title: 'Настроить CI',
        creatorMemberId: 'me',
        status: 'todo',
      );
      final otherTask = _makeTask(
        id: 't-other',
        title: 'Покрасить кнопки',
        creatorMemberId: 'nixi',
        assigneeMemberId: 'bob',
        status: 'todo',
      );
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-my-done',
          hlc: _hlc(nowMs - 1000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-my',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'status': 'done',
            'completedByMemberId': 'nixi',
          },
        ),
        SyncEvent(
          id: 'ev-other-done',
          hlc: _hlc(nowMs - 800),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-other',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'status': 'done',
            'completedByMemberId': 'nixi',
          },
        ),
      ];

      final onlyMine = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Релиз',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          onMyTaskCompleted: true,
          onAnyTaskCompleted: false,
        ),
        newEvents: events,
        existingTasksById: <String, Task>{
          't-my': myTask,
          't-other': otherTask,
        },
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(onlyMine, hasLength(1));
      expect(onlyMine.single.kind, ProjectNotificationEventKind.myTaskCompleted);
      expect(
        onlyMine.single.body,
        'Никси выполнил(а) вашу задачу «Настроить CI»',
      );

      final onlyAny = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Релиз',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          onMyTaskCompleted: false,
          onAnyTaskCompleted: true,
        ),
        newEvents: events,
        existingTasksById: <String, Task>{
          't-my': myTask,
          't-other': otherTask,
        },
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(onlyAny, hasLength(2));
      expect(onlyAny.map((n) => n.body), containsAll(<String>[
        'Никси выполнил(а) задачу «Настроить CI»',
        'Никси выполнил(а) задачу «Покрасить кнопки»',
      ]));

      final bothOff = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Релиз',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(
          onMyTaskCompleted: false,
          onAnyTaskCompleted: false,
        ),
        newEvents: events,
        existingTasksById: <String, Task>{
          't-my': myTask,
          't-other': otherTask,
        },
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(bothOff, isEmpty);
    });

    test('onTaskUpdated emits Russian detail when enabled and nothing when off', () {
      final existing = _makeTask(
        id: 't-upd',
        title: 'Спецификация',
        descriptionMd: 'Черновик',
        deadline: '2027-01-10',
      );
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-upd',
          hlc: _hlc(nowMs - 1000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-upd',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'descriptionMd': 'Финальный текст',
            'deadline': '2027-01-15',
          },
        ),
        SyncEvent(
          id: 'ev-upd-log',
          hlc: _hlc(nowMs - 900),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.activityLog,
          entityId: 'log-upd',
          op: SyncOp.upsert,
          fields: <String, Object?>{
            'scopeProjectId': 'proj-1',
            'taskId': 't-upd',
            'actorMemberId': 'nixi',
            'actorNickname': 'Никси',
            'actionType': 'updated',
            'summaryRu': 'обновил описание и срок',
            'occurredAt': nowMs - 900,
          },
        ),
      ];

      final on = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Продукт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskUpdated: true),
        newEvents: events,
        existingTasksById: <String, Task>{'t-upd': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(on, hasLength(1));
      expect(
        on.single.body,
        'Никси обновил(а) задачу «Спецификация» (обновил описание и срок)',
      );

      final off = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Продукт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskUpdated: false),
        newEvents: events,
        existingTasksById: <String, Task>{'t-upd': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(off, isEmpty);
    });

    test('onTaskDeleted emits exact Russian text and respects toggle', () {
      final existing = _makeTask(id: 't-del', title: 'Устаревшая задача');
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-del',
          hlc: _hlc(nowMs - 1000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: 't-del',
          op: SyncOp.delete,
          fields: <String, Object?>{
            'projectId': 'proj-1',
            'deletedAt': nowMs - 1000,
          },
        ),
        SyncEvent(
          id: 'ev-del-log',
          hlc: _hlc(nowMs - 950),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.activityLog,
          entityId: 'log-del',
          op: SyncOp.upsert,
          fields: <String, Object?>{
            'scopeProjectId': 'proj-1',
            'taskId': 't-del',
            'actorMemberId': 'nixi',
            'actorNickname': 'Никси',
            'actionType': 'deleted',
            'occurredAt': nowMs - 950,
          },
        ),
      ];

      final on = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Архив',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskDeleted: true),
        newEvents: events,
        existingTasksById: <String, Task>{'t-del': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(on, hasLength(1));
      expect(
        on.single.body,
        'Никси удалил(а) задачу «Устаревшая задача»',
      );

      final off = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Архив',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onTaskDeleted: false),
        newEvents: events,
        existingTasksById: <String, Task>{'t-del': existing},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(off, isEmpty);
    });

    test('onMemberChanged emits joined/removed/updated and respects toggle', () {
      final events = <SyncEvent>[
        SyncEvent(
          id: 'ev-join',
          hlc: _hlc(nowMs - 1000),
          deviceId: 'peer-dev',
          module: SyncModule.tasks,
          entityType: SyncEntityType.projectMember,
          entityId: 'kate',
          op: SyncOp.upsert,
          fields: const <String, Object?>{
            'projectId': 'proj-1',
            'nickname': 'Катя',
            'isRemoved': false,
          },
        ),
      ];

      final on = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Команда',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onMemberChanged: true),
        newEvents: events,
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(on, hasLength(1));
      expect(
        on.single.body,
        'В проект «Команда» присоединился(ась) участник Катя',
      );

      final off = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Команда',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: const ProjectNotificationSettings(onMemberChanged: false),
        newEvents: events,
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(off, isEmpty);
    });

    test('initial sync and stale historical events do not spam notifications', () {
      final freshEvent = SyncEvent(
        id: 'ev-fresh',
        hlc: _hlc(nowMs - 1000),
        deviceId: 'peer-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: 't-fresh',
        op: SyncOp.upsert,
        fields: const <String, Object?>{
          'projectId': 'proj-1',
          'title': 'Свежая',
          'creatorMemberId': 'nixi',
        },
      );
      final staleEvent = SyncEvent(
        id: 'ev-stale',
        hlc: _hlc(nowMs - const Duration(days: 3).inMilliseconds),
        deviceId: 'peer-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: 't-stale',
        op: SyncOp.upsert,
        fields: const <String, Object?>{
          'projectId': 'proj-1',
          'title': 'Старая',
          'creatorMemberId': 'nixi',
        },
      );

      final duringInitial = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Сайт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: ProjectNotificationSettings.defaults,
        newEvents: <SyncEvent>[freshEvent, staleEvent],
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: true,
        now: baseNow,
      );
      expect(duringInitial, isEmpty);

      final afterInitial = ProjectNotificationEvaluator.evaluate(
        projectId: 'proj-1',
        projectName: 'Сайт',
        ownDeviceId: 'my-dev',
        currentMemberId: 'me',
        settings: ProjectNotificationSettings.defaults,
        newEvents: <SyncEvent>[freshEvent, staleEvent],
        existingTasksById: const <String, Task>{},
        existingMembersById: members,
        isInitialSync: false,
        now: baseNow,
      );
      expect(afterInitial, hasLength(1));
      expect(afterInitial.single.body, contains('Свежая'));
    });
  });

  group('ProjectSyncCoordinator integration', () {
    test('suppresses initial backfill and notifies on subsequent remote event', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);

      var currentTime = baseNow;
      final fakeClient = _FakeWebDavClient();
      final emitted = <ProjectEventNotification>[];

      await db.into(db.projects).insert(
            ProjectsCompanion.insert(
              id: 'proj-1',
              name: 'Маркетинг',
              isMultiwork: const Value(true),
              ownerMemberId: const Value('me'),
              currentMemberId: const Value('me'),
              currentMemberNickname: const Value('Макс'),
              createdAt: nowMs - 100000,
              updatedAt: nowMs - 100000,
              sortOrder: 'a0',
            ),
          );
      await db.into(db.projectMembers).insert(
            ProjectMembersCompanion.insert(
              id: 'nixi',
              projectId: 'proj-1',
              nickname: 'Никси',
              createdAt: nowMs - 100000,
              updatedAt: nowMs - 100000,
            ),
          );
      await db.into(db.projectWebDavConfigs).insert(
            ProjectWebDavConfigsCompanion.insert(
              projectId: 'proj-1',
              url: const Value('https://fake.example.com/dav'),
              username: const Value('u'),
              password: const Value('p'),
              remoteFolder: 'OrganizerProjects/proj-1',
              updatedAt: nowMs - 100000,
            ),
          );

      // Historical event present BEFORE first sync.
      final backfillEvent = SyncEvent(
        id: 'ev-backfill',
        hlc: _hlc(nowMs - 5000),
        deviceId: 'peer-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: 't-old',
        op: SyncOp.upsert,
        fields: const <String, Object?>{
          'projectId': 'proj-1',
          'title': 'Старая задача из бэкапа',
          'creatorMemberId': 'nixi',
          'createdAt': 1000,
          'updatedAt': 1000,
          'sortOrder': 'a0',
        },
      );
      fakeClient.putJsonlEvents(
        'events/peer-dev/2027-01.jsonl',
        <SyncEvent>[backfillEvent],
      );

      final coordinator = ProjectSyncCoordinator(
        db: db,
        sync: sync,
        clientFactory: (_) => fakeClient,
        notificationSink: (n) async => emitted.add(n),
        nowProvider: () => currentTime,
      );
      addTearDown(coordinator.dispose);

      // Pull 1: initial backfill -> applies data, emits 0 notifications.
      await coordinator.syncProject('proj-1');
      expect(emitted, isEmpty);
      expect(
        await (db.select(db.tasks)..where((t) => t.id.equals('t-old')))
            .getSingleOrNull(),
        isNotNull,
      );

      // Pull 2: remote peer creates a new task after baseline.
      currentTime = baseNow.add(const Duration(seconds: 10));
      final newTs = currentTime.millisecondsSinceEpoch - 1000;
      final liveCreateEvent = SyncEvent(
        id: 'ev-live',
        hlc: _hlc(newTs),
        deviceId: 'peer-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: 't-live',
        op: SyncOp.upsert,
        fields: <String, Object?>{
          'projectId': 'proj-1',
          'title': 'Запустить рекламу',
          'creatorMemberId': 'nixi',
          'createdAt': newTs,
          'updatedAt': newTs,
          'sortOrder': 'a1',
        },
      );
      final liveLogEvent = SyncEvent(
        id: 'ev-live-log',
        hlc: _hlc(newTs + 10),
        deviceId: 'peer-dev',
        module: SyncModule.tasks,
        entityType: SyncEntityType.activityLog,
        entityId: 'log-live',
        op: SyncOp.upsert,
        fields: <String, Object?>{
          'scopeProjectId': 'proj-1',
          'taskId': 't-live',
          'taskTitle': 'Запустить рекламу',
          'actorMemberId': 'nixi',
          'actorNickname': 'Никси',
          'actionType': 'created',
          'summaryRu': 'создал задачу',
          'occurredAt': newTs + 10,
          'logicalChangeId': 'lc-1',
        },
      );
      fakeClient.putJsonlEvents(
        'events/peer-dev/2027-01.jsonl',
        <SyncEvent>[backfillEvent, liveCreateEvent, liveLogEvent],
      );

      await coordinator.syncProject('proj-1');
      expect(emitted, hasLength(1));
      expect(emitted.single.title, 'Проект «Маркетинг»');
      expect(
        emitted.single.body,
        'Пользователь Никси добавил(а) задачу «Запустить рекламу» в проект «Маркетинг»',
      );

      // Pull 3: re-syncing same events emits nothing new.
      await coordinator.syncProject('proj-1');
      expect(emitted, hasLength(1));
    });
  });

  group('ProjectNotificationSettingsDialog widget', () {
    testWidgets('toggles master switch and granular options', (tester) async {
      final project = Project(
        id: 'proj-ui',
        areaId: null,
        name: 'Дизайн-система',
        descriptionMd: '',
        icon: null,
        colorToken: 'indigo',
        status: 'active',
        useStatusSections: false,
        visibleStatusesJson: null,
        filterJson: null,
        isMultiwork: true,
        ownerMemberId: 'me',
        currentMemberId: 'me',
        currentMemberNickname: 'Макс',
        sortOrder: 'a0',
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );

      final savedHistory = <ProjectNotificationSettings>[];
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildAppTheme(brightness: Brightness.dark),
            home: Scaffold(
              body: ProjectNotificationSettingsDialog(
                project: project,
                initialSettings: ProjectNotificationSettings.defaults,
                onChanged: (s) async => savedHistory.add(s),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Уведомления проекта'), findsOneWidget);
      expect(find.text('«Дизайн-система»'), findsOneWidget);
      expect(find.text('Включены · 5 из 7'), findsOneWidget);

      // Toggle granular option: enable onTaskUpdated.
      await tester.tap(find.byKey(const ValueKey('project_notif_task_updated')));
      await tester.pumpAndSettle();
      expect(savedHistory.last.onTaskUpdated, isTrue);
      expect(find.text('Включены · 6 из 7'), findsOneWidget);

      // Toggle master switch OFF -> disables granular switches.
      await tester.tap(find.byKey(const ValueKey('project_notif_master_switch')));
      await tester.pumpAndSettle();
      expect(savedHistory.last.enabled, isFalse);
      expect(find.text('Отключены'), findsOneWidget);

      final createdSwitch = tester.widget<Switch>(
        find.byKey(const ValueKey('project_notif_task_created')),
      );
      expect(createdSwitch.onChanged, isNull);

      // Re-enable master switch -> granular switch enabled again.
      await tester.tap(find.byKey(const ValueKey('project_notif_master_switch')));
      await tester.pumpAndSettle();
      expect(savedHistory.last.enabled, isTrue);
      final createdSwitchAfter = tester.widget<Switch>(
        find.byKey(const ValueKey('project_notif_task_created')),
      );
      expect(createdSwitchAfter.onChanged, isNotNull);
    });
  });
}
