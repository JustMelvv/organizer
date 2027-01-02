import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/hlc/hlc_clock.dart';
import '../../core/utils/uuid_v7.dart';
import '../../data/db/app_database.dart';
import '../../data/sync/event_log_writer.dart';
import '../../data/sync/field_lww_merge_engine.dart';
import '../../data/sync/sync_coordinator.dart';
import '../../data/sync/sync_event.dart';
import '../../data/sync/sync_status.dart';
import '../../data/sync/webdav_client.dart';
import 'multiwork_models.dart';
import 'project_notification_service.dart';
import 'project_notification_settings.dart';
import 'project_webdav_service.dart';

/// Combined Multiwork sync status exposed to sidebar/drawer indicators.
@immutable
class ProjectSyncStatusSnapshot {
  final bool hasConfiguredProjects;
  final SyncStatusSnapshot status;

  const ProjectSyncStatusSnapshot({
    this.hasConfiguredProjects = false,
    this.status = const SyncStatusSnapshot(),
  });
}

/// Isolated per-project WebDAV CRDT sync coordinator.
///
/// Mirrors [SyncCoordinator]'s WebDAV event-log push/pull/LWW merge cycle,
/// strictly scoped to `OrganizerProjects/<projectId>/` for each Multiwork
/// project. Personal tasks/habits/goals/credentials never enter a project
/// store, and local `currentMemberId` / `currentMemberNickname` are never
/// overwritten by remote peers.
class ProjectSyncCoordinator {
  final AppDatabase db;
  final SyncCoordinator sync;
  final ProjectWebDavService webDavService;
  final EventLogWriter writer;
  final void Function(ProjectSyncStatusSnapshot snapshot)? onStatusChanged;
  final Future<Directory> Function()? spoolDirProvider;
  final WebDavClient Function(ProjectWebDavConfigModel config)? clientFactory;
  final ProjectNotificationSettingsStore notificationSettingsStore;
  final ProjectNotificationSink notificationSink;
  final DateTime Function() nowProvider;

  static const Duration _debounceDelay = Duration(seconds: 2);
  static const Duration _pollInterval = Duration(seconds: 25);
  static const Set<String> _allowedEntityTypes = <String>{
    SyncEntityType.project,
    SyncEntityType.section,
    SyncEntityType.task,
    SyncEntityType.subtask,
    SyncEntityType.tag,
    SyncEntityType.taskTag,
    SyncEntityType.projectMember,
    SyncEntityType.activityLog,
  };

  late final FieldLwwMergeEngine _mergeEngine;
  StreamSubscription<void>? _dataChangedSub;
  StreamSubscription<List<ProjectWebDavConfig>>? _configsSub;
  Timer? _debounceTimer;
  Timer? _pollTimer;

  Future<void>? _activeSync;
  bool _resyncRequested = false;
  bool _started = false;
  bool _disposed = false;
  bool _hasConfiguredProjects = false;

  final Map<String, String> _etagCache = <String, String>{};
  final Map<String, String> _lastExportedDigest = <String, String>{};
  final Map<String, int> _uploadedFileLengths = <String, int>{};
  final Set<String> _verifiedRemoteDirs = <String>{};
  final Map<String, String> _lastConfigSignatureByProject = <String, String>{};
  final Map<String, int> _lastPulledCursorOffset = <String, int>{};

  DateTime? _lastSuccessAt;
  bool _hasPendingChanges = false;

  bool get _canRunNetwork =>
      !Platform.environment.containsKey('FLUTTER_TEST') ||
      clientFactory != null;

  bool get _canUseSpool =>
      spoolDirProvider != null ||
      !Platform.environment.containsKey('FLUTTER_TEST');

  ProjectSyncCoordinator({
    required this.db,
    required this.sync,
    this.webDavService = const ProjectWebDavService(),
    this.writer = const EventLogWriter(),
    this.onStatusChanged,
    this.spoolDirProvider,
    this.clientFactory,
    ProjectNotificationSettingsStore? notificationSettingsStore,
    ProjectNotificationSink? notificationSink,
    DateTime Function()? nowProvider,
  })  : notificationSettingsStore =
            notificationSettingsStore ?? ProjectNotificationSettingsStore(db),
        notificationSink = notificationSink ?? defaultProjectNotificationSink,
        nowProvider = nowProvider ?? DateTime.now {
    _mergeEngine = FieldLwwMergeEngine(
      db,
      fallbackDeviceId: () => sync.deviceId ?? UuidV7.generate(),
    );
  }

  /// Starts reactive listeners, periodic polling, and initial sync.
  void start() {
    if (_started || _disposed) return;
    _started = true;

    _dataChangedSub = sync.onDataChanged.listen((_) {
      if (_hasConfiguredProjects) {
        notifyProjectDataChanged();
      }
    });

    _configsSub = db.select(db.projectWebDavConfigs).watch().listen(
      (rows) {
        if (_disposed) return;
        var anyConfigured = false;
        var configChanged = false;
        final seenProjects = <String>{};

        for (final row in rows) {
          seenProjects.add(row.projectId);
          final model = ProjectWebDavConfigModel.fromRow(row);
          if (model.isComplete) anyConfigured = true;
          final sig = '${model.url.trim()}|${model.username.trim()}|${model.password}';
          final prevSig = _lastConfigSignatureByProject[row.projectId];
          if (prevSig != sig) {
            _lastConfigSignatureByProject[row.projectId] = sig;
            _clearProjectCaches(row.projectId);
            if (model.isComplete) configChanged = true;
          }
        }

        _lastConfigSignatureByProject.removeWhere(
          (id, _) => !seenProjects.contains(id),
        );

        final becameConfigured = !_hasConfiguredProjects && anyConfigured;
        _hasConfiguredProjects = anyConfigured;

        if (!anyConfigured) {
          _pollTimer?.cancel();
          _pollTimer = null;
          _emit(const ProjectSyncStatusSnapshot(
            hasConfiguredProjects: false,
            status: SyncStatusSnapshot(state: SyncConnectionState.localOnly),
          ));
        } else {
          _ensurePollTimer();
          if (becameConfigured || configChanged) {
            notifyProjectDataChanged();
          }
        }
      },
      onError: (_) {
        // Ignore stream errors triggered during DB teardown.
      },
    );

    // Check immediately for existing configured Multiwork projects.
    unawaited(_initialStartupCheck());
  }

  Future<void> _initialStartupCheck() async {
    try {
      final targets = await _loadConfiguredProjects();
      if (_disposed) return;
      _hasConfiguredProjects = targets.isNotEmpty;
      if (targets.isNotEmpty) {
        _ensurePollTimer();
        _emit(ProjectSyncStatusSnapshot(
          hasConfiguredProjects: true,
          status: SyncStatusSnapshot(
            state: SyncConnectionState.synced,
            lastSyncAt: _lastSuccessAt,
            hasPendingChanges: _hasPendingChanges,
          ),
        ));
        if (_canRunNetwork) {
          await syncAllProjects();
        }
      }
    } catch (_) {
      // Ignore startup lookup errors; reactive stream will recover.
    }
  }

  void _ensurePollTimer() {
    if (_pollTimer != null || _disposed || !_canRunNetwork) return;
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (!_disposed && _hasConfiguredProjects) {
        unawaited(syncAllProjects());
      }
    });
  }

  /// Schedules a debounced 2-second sync across configured Multiwork projects.
  void notifyProjectDataChanged() {
    if (_disposed) return;
    _hasPendingChanges = true;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () {
      if (!_disposed) {
        unawaited(syncAllProjects());
      }
    });
  }

  /// Synchronizes all active Multiwork projects with valid WebDAV configs.
  Future<void> syncAllProjects() async {
    if (_disposed) return;
    if (_activeSync != null) {
      _resyncRequested = true;
      await _activeSync;
      return;
    }

    final completer = Completer<void>();
    _activeSync = completer.future;
    try {
      do {
        _resyncRequested = false;
        await _runSyncAllOnce();
      } while (_resyncRequested && !_disposed);
    } finally {
      _activeSync = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  Future<void> _runSyncAllOnce() async {
    final targets = await _loadConfiguredProjects();
    _hasConfiguredProjects = targets.isNotEmpty;
    if (targets.isEmpty) {
      _hasPendingChanges = false;
      _emit(const ProjectSyncStatusSnapshot(
        hasConfiguredProjects: false,
        status: SyncStatusSnapshot(state: SyncConnectionState.localOnly),
      ));
      return;
    }

    if (!_canRunNetwork) {
      _emit(ProjectSyncStatusSnapshot(
        hasConfiguredProjects: true,
        status: SyncStatusSnapshot(
          state: SyncConnectionState.synced,
          lastSyncAt: _lastSuccessAt,
          hasPendingChanges: false,
        ),
      ));
      return;
    }

    _emit(const ProjectSyncStatusSnapshot(
      hasConfiguredProjects: true,
      status: SyncStatusSnapshot(state: SyncConnectionState.syncing),
    ));

    String? firstError;
    DateTime? latestSuccess = _lastSuccessAt;

    for (final target in targets) {
      if (_disposed) return;
      final res = await _syncSingleProjectInternal(
        target.project,
        target.config,
      );
      if (res.state == SyncConnectionState.error) {
        firstError ??= res.errorMessage ?? 'Ошибка синхронизации проекта';
      } else if (res.lastSyncAt != null) {
        latestSuccess = res.lastSyncAt;
      }
    }

    if (firstError != null) {
      _emit(ProjectSyncStatusSnapshot(
        hasConfiguredProjects: true,
        status: SyncStatusSnapshot(
          state: SyncConnectionState.error,
          lastSyncAt: latestSuccess,
          errorMessage: firstError,
          hasPendingChanges: _hasPendingChanges,
        ),
      ));
    } else {
      _lastSuccessAt = latestSuccess ?? DateTime.now();
      _hasPendingChanges = false;
      _emit(ProjectSyncStatusSnapshot(
        hasConfiguredProjects: true,
        status: SyncStatusSnapshot(
          state: SyncConnectionState.synced,
          lastSyncAt: _lastSuccessAt,
          hasPendingChanges: false,
        ),
      ));
    }
  }

  /// Synchronizes one Multiwork project immediately and returns its status.
  Future<SyncStatusSnapshot> syncProject(String projectId) async {
    if (_disposed) {
      return const SyncStatusSnapshot(state: SyncConnectionState.localOnly);
    }

    // Serialize with any in-flight global cycle.
    while (_activeSync != null) {
      await _activeSync;
    }

    final project = await (db.select(db.projects)
          ..where((p) => p.id.equals(projectId) & p.deletedAt.isNull()))
        .getSingleOrNull();
    final configRow = await (db.select(db.projectWebDavConfigs)
          ..where((c) => c.projectId.equals(projectId)))
        .getSingleOrNull();
    if (project == null || !project.isMultiwork || configRow == null) {
      return const SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: 'WebDAV проекта не настроен',
      );
    }
    final config = ProjectWebDavConfigModel.fromRow(configRow);
    if (!config.isComplete) {
      return const SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: 'Заполните URL, логин и пароль WebDAV проекта',
      );
    }
    if (!_canRunNetwork) {
      final now = DateTime.now();
      _lastSuccessAt = now;
      return SyncStatusSnapshot(
        state: SyncConnectionState.synced,
        lastSyncAt: now,
      );
    }

    final completer = Completer<void>();
    _activeSync = completer.future;
    _emit(const ProjectSyncStatusSnapshot(
      hasConfiguredProjects: true,
      status: SyncStatusSnapshot(state: SyncConnectionState.syncing),
    ));

    try {
      final res = await _syncSingleProjectInternal(project, config);
      if (res.state == SyncConnectionState.synced) {
        _lastSuccessAt = res.lastSyncAt ?? DateTime.now();
        _hasPendingChanges = false;
      }
      _emit(ProjectSyncStatusSnapshot(
        hasConfiguredProjects: true,
        status: res,
      ));
      return res;
    } finally {
      _activeSync = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  Future<SyncStatusSnapshot> _syncSingleProjectInternal(
    Project project,
    ProjectWebDavConfigModel config,
  ) async {
    final projectId = project.id;
    final devId = await _resolveDeviceId();
    final clock = await _resolveClock(devId);
    final client =
        clientFactory?.call(config) ?? webDavService.createScopedClient(config);
    client.openSession();

    try {
      // Phase 1: Pull & Merge remote events from peer devices FIRST so we never
      // re-export stale local data over newer remote changes.
      await _pullAndMergeProjectEvents(
        client: client,
        project: project,
        ownDeviceId: devId,
        clock: clock,
      );

      // Phase 2: Export local project delta & push monthly JSONL files.
      await _exportAndPushProjectEvents(
        client: client,
        projectId: projectId,
        ownDeviceId: devId,
        clock: clock,
      );

      final now = DateTime.now();
      return SyncStatusSnapshot(
        state: SyncConnectionState.synced,
        lastSyncAt: now,
      );
    } on WebDavException catch (e) {
      final msg = (e.statusCode == 401 || e.statusCode == 403)
          ? 'Ошибка авторизации WebDAV проекта'
          : (e.message.isNotEmpty
              ? e.message
              : 'Ошибка WebDAV проекта (${e.statusCode ?? "сеть"})');
      return SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: msg,
        hasPendingChanges: true,
      );
    } on SocketException {
      return const SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: 'Нет соединения с WebDAV проекта',
        hasPendingChanges: true,
      );
    } catch (e) {
      final detail = e.toString().trim();
      return SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: detail.isEmpty
            ? 'Ошибка синхронизации проекта'
            : 'Ошибка синхронизации проекта: $detail',
        hasPendingChanges: true,
      );
    } finally {
      client.closeSession();
    }
  }

  Future<void> _pullAndMergeProjectEvents({
    required WebDavClient client,
    required Project project,
    required String ownDeviceId,
    required HlcClock clock,
  }) async {
    final projectId = project.id;
    final deviceDirs = await client.listDirectory('events');
    if (deviceDirs.isEmpty) {
      await _seedNotificationWatermarkIfMissing(projectId, null);
      return;
    }

    final incomingEvents = <SyncEvent>[];
    final pendingEtags = <String, String>{};
    final pendingOffsets = <String, int>{};

    for (final dirEntry in deviceDirs) {
      if (!dirEntry.isCollection) continue;
      if (dirEntry.name == ownDeviceId) continue;

      final files = await client.listDirectory(dirEntry.relativePath);
      for (final fileEntry in files) {
        if (fileEntry.isCollection) continue;
        if (!fileEntry.name.toLowerCase().endsWith('.jsonl')) continue;

        final cacheKey = '$projectId|${fileEntry.relativePath}';
        if (fileEntry.etag != null &&
            _etagCache[cacheKey] == fileEntry.etag) {
          continue;
        }
        if (fileEntry.etag == null &&
            fileEntry.contentLength != null &&
            _lastPulledCursorOffset[cacheKey] == fileEntry.contentLength) {
          continue;
        }

        final bytes = await client.downloadFile(fileEntry.relativePath);
        if (bytes == null || bytes.isEmpty) continue;

        final text = utf8.decode(bytes, allowMalformed: true);
        for (final line in text.split('\n')) {
          final event = SyncEvent.tryFromJsonLine(line);
          if (event == null) continue;
          if (!_allowedEntityTypes.contains(event.entityType)) continue;
          if (event.entityType == SyncEntityType.project &&
              event.entityId != projectId) {
            continue;
          }
          incomingEvents.add(event);
        }

        if (fileEntry.etag != null) {
          pendingEtags[cacheKey] = fileEntry.etag!;
        }
        pendingOffsets[cacheKey] = bytes.length;
      }
    }

    if (incomingEvents.isNotEmpty) {
      incomingEvents.sort(_compareEventsByHlc);
      final notifContext = await _captureNotificationContext(
        projectId: projectId,
        incomingEvents: incomingEvents,
      );
      await _mergeEngine.applyEvents(incomingEvents, clock: clock);
      await _emitNotificationsAfterMerge(
        project: project,
        ownDeviceId: ownDeviceId,
        context: notifContext,
      );
    } else {
      await _seedNotificationWatermarkIfMissing(projectId, null);
    }

    _etagCache.addAll(pendingEtags);
    _lastPulledCursorOffset.addAll(pendingOffsets);
  }

  Future<void> _seedNotificationWatermarkIfMissing(
    String projectId,
    int? maxEventEpochMs,
  ) async {
    try {
      final existing = await notificationSettingsStore.loadWatermark(projectId);
      if (existing == null) {
        await notificationSettingsStore.saveWatermark(
          projectId,
          maxEventEpochMs ?? nowProvider().millisecondsSinceEpoch,
        );
      } else if (maxEventEpochMs != null && maxEventEpochMs > existing) {
        await notificationSettingsStore.saveWatermark(projectId, maxEventEpochMs);
      }
    } catch (_) {
      // Notification baseline failures must never interrupt sync.
    }
  }

  Future<
      ({
        List<SyncEvent> newEvents,
        Map<String, Task> existingTasksById,
        Map<String, ProjectMember> existingMembersById,
        int? watermarkEpochMs,
        int? maxEventEpochMs,
      })?> _captureNotificationContext({
    required String projectId,
    required List<SyncEvent> incomingEvents,
  }) async {
    try {
      final alreadyAppliedIds = <String>{};
      final uniqueIds = incomingEvents.map((e) => e.id).toSet().toList();
      const chunkSize = 400;
      for (var i = 0; i < uniqueIds.length; i += chunkSize) {
        final end =
            (i + chunkSize < uniqueIds.length) ? i + chunkSize : uniqueIds.length;
        final rows = await (db.select(db.appliedEvents)
              ..where((t) => t.eventId.isIn(uniqueIds.sublist(i, end))))
            .get();
        for (final row in rows) {
          alreadyAppliedIds.add(row.eventId);
        }
      }

      final newEvents = incomingEvents
          .where((e) => !alreadyAppliedIds.contains(e.id))
          .toList(growable: false);
      if (newEvents.isEmpty) return null;

      int? maxEpochMs;
      final taskIds = <String>{};
      for (final ev in newEvents) {
        final ts = HlcTimestamp.tryParse(ev.hlc);
        if (ts != null && (maxEpochMs == null || ts.epochMs > maxEpochMs)) {
          maxEpochMs = ts.epochMs;
        }
        if (ev.entityType == SyncEntityType.task) {
          taskIds.add(ev.entityId);
        }
      }

      final existingTasksById = <String, Task>{};
      if (taskIds.isNotEmpty) {
        final idList = taskIds.toList(growable: false);
        for (var i = 0; i < idList.length; i += chunkSize) {
          final end =
              (i + chunkSize < idList.length) ? i + chunkSize : idList.length;
          final rows = await (db.select(db.tasks)
                ..where((t) => t.id.isIn(idList.sublist(i, end))))
              .get();
          for (final row in rows) {
            existingTasksById[row.id] = row;
          }
        }
      }

      final memberRows = await (db.select(db.projectMembers)
            ..where((m) => m.projectId.equals(projectId)))
          .get();
      final existingMembersById = <String, ProjectMember>{
        for (final m in memberRows) m.id: m,
      };

      final watermark =
          await notificationSettingsStore.loadWatermark(projectId);

      return (
        newEvents: newEvents,
        existingTasksById: existingTasksById,
        existingMembersById: existingMembersById,
        watermarkEpochMs: watermark,
        maxEventEpochMs: maxEpochMs,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _emitNotificationsAfterMerge({
    required Project project,
    required String ownDeviceId,
    required ({
      List<SyncEvent> newEvents,
      Map<String, Task> existingTasksById,
      Map<String, ProjectMember> existingMembersById,
      int? watermarkEpochMs,
      int? maxEventEpochMs,
    })? context,
  }) async {
    if (context == null) return;
    final projectId = project.id;
    final isInitialSync = context.watermarkEpochMs == null;

    try {
      if (!isInitialSync) {
        final settings = await notificationSettingsStore.load(projectId);
        final currentMemberId =
            project.currentMemberId ?? project.ownerMemberId;
        final notifications = ProjectNotificationEvaluator.evaluate(
          projectId: projectId,
          projectName: project.name,
          ownDeviceId: ownDeviceId,
          currentMemberId: currentMemberId,
          settings: settings,
          newEvents: context.newEvents,
          existingTasksById: context.existingTasksById,
          existingMembersById: context.existingMembersById,
          isInitialSync: false,
          watermarkEpochMs: context.watermarkEpochMs,
          now: nowProvider(),
        );
        for (final notification in notifications) {
          try {
            await notificationSink(notification);
          } catch (_) {
            // Individual notification delivery errors must never abort sync.
          }
        }
      }
    } finally {
      await _seedNotificationWatermarkIfMissing(
        projectId,
        context.maxEventEpochMs,
      );
    }
  }

  Future<void> _exportAndPushProjectEvents({
    required WebDavClient client,
    required String projectId,
    required String ownDeviceId,
    required HlcClock clock,
  }) async {
    final project = await (db.select(db.projects)
          ..where((p) => p.id.equals(projectId)))
        .getSingleOrNull();
    if (project == null) return;

    final sections = await (db.select(db.sections)
          ..where((s) => s.projectId.equals(projectId)))
        .get();
    final tasks = await (db.select(db.tasks)
          ..where((t) => t.projectId.equals(projectId)))
        .get();
    final taskIds = tasks.map((t) => t.id).toList(growable: false);

    final subtasks = taskIds.isEmpty
        ? const <Subtask>[]
        : await (db.select(db.subtasks)..where((s) => s.taskId.isIn(taskIds)))
            .get();
    final taskTags = taskIds.isEmpty
        ? const <TaskTag>[]
        : await (db.select(db.taskTags)..where((tt) => tt.taskId.isIn(taskIds)))
            .get();
    final tagIds = taskTags.map((tt) => tt.tagId).toSet().toList(growable: false);
    final tags = tagIds.isEmpty
        ? const <Tag>[]
        : await (db.select(db.tags)..where((t) => t.id.isIn(tagIds))).get();
    final members = await (db.select(db.projectMembers)
          ..where((m) => m.projectId.equals(projectId)))
        .get();
    final logs = await (db.select(db.activityLogs)
          ..where((l) => l.scopeProjectId.equals(projectId))
          ..orderBy([(l) => OrderingTerm.desc(l.occurredAt)])
          ..limit(500))
        .get();

    // Load latest field clocks per entity for HLC stability.
    final allClocks = await db.select(db.fieldClocks).get();
    final maxHlcByEntity = <String, HlcTimestamp>{};
    for (final fc in allClocks) {
      final ts = HlcTimestamp.tryParse(fc.hlc);
      if (ts == null) continue;
      final key = '${fc.entityType}|${fc.entityId}';
      final prev = maxHlcByEntity[key];
      if (prev == null || ts > prev) {
        maxHlcByEntity[key] = ts;
      }
    }

    final eventsToEmit = <SyncEvent>[];
    final pendingDigests = <String, String>{};

    void maybeEmit({
      required String module,
      required String entityType,
      required String entityId,
      required String op,
      required Map<String, Object?> fields,
      bool immutable = false,
    }) {
      final canonical = jsonEncode(fields);
      final digestKey = '$projectId|$entityType|$entityId';
      if (_lastExportedDigest[digestKey] == canonical) {
        return;
      }
      final existingHlc = maxHlcByEntity['$entityType|$entityId'];
      final hlc = (!immutable && _lastExportedDigest.containsKey(digestKey))
          ? clock.now().toString()
          : (existingHlc?.toString() ?? clock.now().toString());
      eventsToEmit.add(
        SyncEvent(
          id: UuidV7.generate(),
          hlc: hlc,
          deviceId: ownDeviceId,
          module: module,
          entityType: entityType,
          entityId: entityId,
          op: op,
          fields: fields,
        ),
      );
      pendingDigests[digestKey] = canonical;
    }

    // IMPORTANT: Never export local currentMemberId / currentMemberNickname so
    // peers keep their own authenticated member identity!
    maybeEmit(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: project.id,
      op: project.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
      fields: <String, Object?>{
        'areaId': project.areaId,
        'name': project.name,
        'descriptionMd': project.descriptionMd,
        'icon': project.icon,
        'colorToken': project.colorToken,
        'status': project.status,
        'visibleStatusesJson': project.visibleStatusesJson,
        'filterJson': project.filterJson,
        'isMultiwork': project.isMultiwork,
        'ownerMemberId': project.ownerMemberId,
        'sortOrder': project.sortOrder,
        'createdAt': project.createdAt,
        'updatedAt': project.updatedAt,
        'deletedAt': project.deletedAt,
      },
    );

    for (final s in sections) {
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.section,
        entityId: s.id,
        op: s.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
        fields: <String, Object?>{
          'projectId': s.projectId,
          'name': s.name,
          'sortOrder': s.sortOrder,
          'createdAt': s.createdAt,
          'deletedAt': s.deletedAt,
        },
      );
    }

    for (final t in tasks) {
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: t.id,
        op: t.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
        fields: <String, Object?>{
          'title': t.title,
          'descriptionMd': t.descriptionMd,
          'areaId': t.areaId,
          'projectId': t.projectId,
          'sectionId': t.sectionId,
          'status': t.status,
          'isImportant': t.isImportant,
          'isUrgent': t.isUrgent,
          'suppressAutoUrgent': t.suppressAutoUrgent,
          'isEvent': t.isEvent,
          'scheduledDate': t.scheduledDate,
          'scheduledTime': t.scheduledTime,
          'deadline': t.deadline,
          'recurrenceJson': t.recurrenceJson,
          'reminderOffsetsJson': t.reminderOffsetsJson,
          'linkedHabitId': t.linkedHabitId,
          'assigneeMemberId': t.assigneeMemberId,
          'creatorMemberId': t.creatorMemberId,
          'completedByMemberId': t.completedByMemberId,
          'sortOrder': t.sortOrder,
          'completedAt': t.completedAt,
          'createdAt': t.createdAt,
          'updatedAt': t.updatedAt,
          'deletedAt': t.deletedAt,
        },
      );
    }

    for (final sub in subtasks) {
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.subtask,
        entityId: sub.id,
        op: sub.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
        fields: <String, Object?>{
          'taskId': sub.taskId,
          'title': sub.title,
          'isDone': sub.isDone,
          'sortOrder': sub.sortOrder,
          'createdAt': sub.createdAt,
          'deletedAt': sub.deletedAt,
        },
      );
    }

    for (final tag in tags) {
      maybeEmit(
        module: SyncModule.core,
        entityType: SyncEntityType.tag,
        entityId: tag.id,
        op: tag.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
        fields: <String, Object?>{
          'name': tag.name,
          'colorToken': tag.colorToken,
          'createdAt': tag.createdAt,
          'deletedAt': tag.deletedAt,
        },
      );
    }

    for (final tt in taskTags) {
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.taskTag,
        entityId: '${tt.taskId}:${tt.tagId}',
        op: tt.deletedAt != null ? SyncOp.delete : SyncOp.upsert,
        fields: <String, Object?>{
          'taskId': tt.taskId,
          'tagId': tt.tagId,
          'deletedAt': tt.deletedAt,
        },
      );
    }

    for (final m in members) {
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.projectMember,
        entityId: m.id,
        op: SyncOp.upsert,
        fields: <String, Object?>{
          'projectId': m.projectId,
          'nickname': m.nickname,
          'isOwner': m.isOwner,
          'canViewOthers': m.canViewOthers,
          'canCreate': m.canCreate,
          'canEdit': m.canEdit,
          'canDelete': m.canDelete,
          'canAssign': m.canAssign,
          'canManageSections': m.canManageSections,
          'inviteVersion': m.inviteVersion,
          'isRemoved': m.isRemoved,
          'createdAt': m.createdAt,
          'updatedAt': m.updatedAt,
        },
      );
    }

    final membersById = <String, ProjectMember>{
      for (final m in members) m.id: m,
    };

    for (final log in logs) {
      final rawNick = log.actorNickname;
      final memberRow =
          log.actorMemberId != null ? membersById[log.actorMemberId!] : null;
      final resolvedNickname =
          (rawNick != null && rawNick.trim().isNotEmpty)
              ? rawNick
              : (memberRow != null
                  ? ProjectMemberModel.fromRow(memberRow).displayName
                  : null);
      maybeEmit(
        module: SyncModule.tasks,
        entityType: SyncEntityType.activityLog,
        entityId: log.id,
        op: SyncOp.upsert,
        immutable: true,
        fields: <String, Object?>{
          'scopeProjectId': log.scopeProjectId,
          'scopeAreaId': log.scopeAreaId,
          'taskId': log.taskId,
          'taskTitle': log.taskTitle,
          'actorMemberId': log.actorMemberId,
          'actorNickname': resolvedNickname,
          'actionType': log.actionType,
          'summaryRu': log.summaryRu,
          'diffJson': log.diffJson,
          'occurredAt': log.occurredAt,
          'logicalChangeId': log.logicalChangeId,
        },
      );
    }

    if (eventsToEmit.isEmpty && !_hasPendingChanges) {
      return;
    }

    final remoteDir = 'events/$ownDeviceId';
    if (!_verifiedRemoteDirs.contains('$projectId|$remoteDir')) {
      await client.ensureDirectory('events');
      await client.ensureDirectory(remoteDir);
      _verifiedRemoteDirs.add('$projectId|$remoteDir');
    }

    if (_canUseSpool && eventsToEmit.isNotEmpty) {
      final spoolDir = await _resolveSpoolDir(projectId);
      await writer.appendEventsBatch(spoolDir, eventsToEmit);

      final ownEventsDir = Directory(p.join(spoolDir.path, 'events', ownDeviceId));
      if (await ownEventsDir.exists()) {
        await for (final entity in ownEventsDir.list(followLinks: false)) {
          if (entity is! File || !entity.path.toLowerCase().endsWith('.jsonl')) {
            continue;
          }
          final bytes = await entity.readAsBytes();
          if (bytes.isEmpty) continue;
          final relPath = 'events/$ownDeviceId/${p.basename(entity.path)}';
          final uploadKey = '$projectId|$relPath';
          if (_uploadedFileLengths[uploadKey] == bytes.length) continue;
          await client.uploadBytes(
            relPath,
            bytes,
            contentType: 'application/x-ndjson',
          );
          _uploadedFileLengths[uploadKey] = bytes.length;
        }
      }
    } else if (eventsToEmit.isNotEmpty) {
      // Fallback for in-memory environments (e.g. unit tests with fake client).
      final nowUtc = DateTime.now().toUtc();
      final ym =
          '${nowUtc.year}-${nowUtc.month.toString().padLeft(2, '0')}';
      final relPath = 'events/$ownDeviceId/$ym.jsonl';
      final existingBytes = await client.downloadFile(relPath) ?? const <int>[];
      final existingText =
          existingBytes.isEmpty ? '' : utf8.decode(existingBytes, allowMalformed: true);
      final buffer = StringBuffer(existingText);
      if (existingText.isNotEmpty && !existingText.endsWith('\n')) {
        buffer.writeln();
      }
      for (final ev in eventsToEmit) {
        buffer.write(ev.toJsonLine());
      }
      final nextBytes = utf8.encode(buffer.toString());
      await client.uploadBytes(
        relPath,
        nextBytes,
        contentType: 'application/x-ndjson',
      );
      _uploadedFileLengths['$projectId|$relPath'] = nextBytes.length;
    }

    _lastExportedDigest.addAll(pendingDigests);
  }

  Future<List<({Project project, ProjectWebDavConfigModel config})>>
      _loadConfiguredProjects() async {
    final projects = await (db.select(db.projects)
          ..where((p) => p.isMultiwork.equals(true) & p.deletedAt.isNull()))
        .get();
    if (projects.isEmpty) return const [];
    final configs = await db.select(db.projectWebDavConfigs).get();
    final configByProject = <String, ProjectWebDavConfigModel>{
      for (final c in configs) c.projectId: ProjectWebDavConfigModel.fromRow(c),
    };
    final result = <({Project project, ProjectWebDavConfigModel config})>[];
    for (final p in projects) {
      final cfg = configByProject[p.id];
      if (cfg != null && cfg.isComplete) {
        result.add((project: p, config: cfg));
      }
    }
    return result;
  }

  Future<String> _resolveDeviceId() async {
    final existing = sync.deviceId;
    if (existing != null && existing.isNotEmpty) return existing;
    final settings = await (db.select(db.appSettings)
          ..where((s) => s.id.equals('singleton')))
        .getSingleOrNull();
    if (settings != null && settings.deviceId.isNotEmpty) {
      return settings.deviceId;
    }
    return UuidV7.generate();
  }

  Future<HlcClock> _resolveClock(String deviceId) async {
    final existing = sync.clock;
    if (existing != null) return existing;
    final clocks = await db.select(db.fieldClocks).get();
    HlcTimestamp? maxTs;
    for (final fc in clocks) {
      final ts = HlcTimestamp.tryParse(fc.hlc);
      if (ts != null && (maxTs == null || ts > maxTs)) maxTs = ts;
    }
    return HlcClock(deviceId: deviceId, initial: maxTs);
  }

  Future<Directory> _resolveSpoolDir(String projectId) async {
    final base = spoolDirProvider != null
        ? await spoolDirProvider!()
        : await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'multiwork_spool', projectId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  void _clearProjectCaches(String projectId) {
    final prefix = '$projectId|';
    _etagCache.removeWhere((k, _) => k.startsWith(prefix));
    _lastExportedDigest.removeWhere((k, _) => k.startsWith(prefix));
    _uploadedFileLengths.removeWhere((k, _) => k.startsWith(prefix));
    _verifiedRemoteDirs.removeWhere((k) => k.startsWith(prefix));
    _lastPulledCursorOffset.removeWhere((k, _) => k.startsWith(prefix));
  }

  void _emit(ProjectSyncStatusSnapshot snapshot) {
    if (_disposed) return;
    onStatusChanged?.call(snapshot);
  }

  static int _compareEventsByHlc(SyncEvent a, SyncEvent b) {
    final ta = HlcTimestamp.tryParse(a.hlc);
    final tb = HlcTimestamp.tryParse(b.hlc);
    if (ta != null && tb != null) {
      final cmp = ta.compareTo(tb);
      if (cmp != 0) return cmp;
    }
    return a.id.compareTo(b.id);
  }

  Future<void> dispose() async {
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;

    final dSub = _dataChangedSub;
    _dataChangedSub = null;
    final cSub = _configsSub;
    _configsSub = null;

    final cancellations = <Future<void>>[
      if (dSub != null) dSub.cancel(),
      if (cSub != null) cSub.cancel(),
    ];
    if (cancellations.isNotEmpty) {
      await Future.wait(cancellations);
    }
  }
}
