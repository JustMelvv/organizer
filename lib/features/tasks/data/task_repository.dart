import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../core/date/local_date.dart';
import '../../../core/ordering/fractional_index.dart';
import '../../../core/parser/quick_capture_batch.dart';
import '../../../core/utils/uuid_v7.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_coordinator.dart';
import '../../../data/sync/sync_event.dart';
import '../../habits/domain/habit_models.dart';
import '../../multiwork/multiwork_models.dart';
import '../domain/mixed_value_model.dart';
import '../domain/project_filter_config.dart';
import '../domain/task_filter_config.dart';
import '../domain/task_models.dart';

/// Result of committing a batch of Quick Capture lines (§1).
class BatchCaptureCommitResult {
  final List<String> createdTaskIds;
  final List<int> failedLineNumbers;
  final Map<int, String> errorsByLine;
  final bool deferredSync;
  final int totalAttempted;

  const BatchCaptureCommitResult({
    required this.createdTaskIds,
    this.failedLineNumbers = const <int>[],
    this.errorsByLine = const <int, String>{},
    this.deferredSync = false,
    required this.totalAttempted,
  });

  bool get hasPartialFailure =>
      createdTaskIds.isNotEmpty && failedLineNumbers.isNotEmpty;

  String get summaryRu {
    if (failedLineNumbers.isEmpty) {
      return createdTaskIds.length == 1
          ? 'Создана задача'
          : 'Создано задач: ${createdTaskIds.length}';
    }
    return 'Создано ${createdTaskIds.length} из $totalAttempted';
  }
}

/// Describes a concurrent modification conflict detected during bulk apply (§2).
class BulkUpdateConflict {
  final String taskId;
  final String taskTitle;
  final int expectedUpdatedAt;
  final int actualUpdatedAt;

  const BulkUpdateConflict({
    required this.taskId,
    required this.taskTitle,
    required this.expectedUpdatedAt,
    required this.actualUpdatedAt,
  });
}

/// Result of executing [TaskRepository.applyBulkUpdate].
class BulkUpdateResult {
  final List<String> updatedTaskIds;
  final List<String> skippedTaskIds;
  final List<BulkUpdateConflict> conflicts;
  final Map<String, String> errorsByTaskId;

  const BulkUpdateResult({
    required this.updatedTaskIds,
    this.skippedTaskIds = const <String>[],
    this.conflicts = const <BulkUpdateConflict>[],
    this.errorsByTaskId = const <String, String>{},
  });

  bool get hasConflicts => conflicts.isNotEmpty;
  bool get hasErrors => errorsByTaskId.isNotEmpty;
  bool get isSuccess => conflicts.isEmpty && errorsByTaskId.isEmpty;
}

/// Outcome of moving a task between Eisenhower Matrix quadrants.
class MatrixMoveResult {
  final bool suppressedAutoUrgent;
  final bool prevImportant;
  final bool prevUrgent;
  final bool prevSuppressAutoUrgent;

  const MatrixMoveResult({
    required this.suppressedAutoUrgent,
    required this.prevImportant,
    required this.prevUrgent,
    required this.prevSuppressAutoUrgent,
  });
}

/// Repository for Areas, Projects, Sections, Tags, Tasks, and Subtasks.
///
/// All writes route exclusively through [SyncCoordinator] so every mutation is
/// logged to the Syncthing append-only JSONL journal and merged via HLC.
class TaskRepository {
  final AppDatabase db;
  final SyncCoordinator sync;

  const TaskRepository({
    required this.db,
    required this.sync,
  });

  // --- Reactive streams ---

  Stream<List<Area>> watchAreas() {
    return (db.select(db.areas)
          ..where((a) => a.deletedAt.isNull() & a.isArchived.equals(false))
          ..orderBy([(a) => OrderingTerm.asc(a.sortOrder)]))
        .watch();
  }

  Stream<List<Project>> watchProjects() {
    return (db.select(db.projects)
          ..where((p) => p.deletedAt.isNull())
          ..orderBy([(p) => OrderingTerm.asc(p.sortOrder)]))
        .watch();
  }

  Stream<List<Section>> watchAllSections() {
    return (db.select(db.sections)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
        .watch();
  }

  Stream<List<Tag>> watchTags() {
    return (db.select(db.tags)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Stream<List<Task>> watchAllTasks() {
    return (db.select(db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch();
  }

  Stream<List<Task>> watchDeletedTasks() {
    return (db.select(db.tasks)
          ..where((t) => t.deletedAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
        .watch();
  }

  Stream<List<Subtask>> watchAllSubtasks() {
    return (db.select(db.subtasks)
          ..where((s) => s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
        .watch();
  }

  Stream<List<TaskTag>> watchAllTaskTags() {
    return (db.select(db.taskTags)..where((tt) => tt.deletedAt.isNull()))
        .watch();
  }

  Stream<List<SavedFilter>> watchSavedFilters() {
    return (db.select(db.savedFilters)
          ..where((sf) => sf.deletedAt.isNull())
          ..orderBy([(sf) => OrderingTerm.asc(sf.sortOrder)]))
        .watch();
  }

  // --- Areas ---

  Future<String> createArea({
    required String name,
    String icon = 'folder',
    String colorToken = 'slate',
  }) async {
    final existing = await (db.select(db.areas)
          ..where((a) => a.deletedAt.isNull())
          ..orderBy([(a) => OrderingTerm.desc(a.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = existing == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(existing.sortOrder);
    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;

    await sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.area,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'name': name.trim(),
        'icon': icon,
        'colorToken': colorToken,
        'sortOrder': sortOrder,
        'isArchived': false,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> updateArea(
    String areaId, {
    String? name,
    String? colorToken,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.area,
      entityId: areaId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'name': ?name?.trim(),
        'colorToken': ?colorToken,
        'updatedAt': now,
      },
    );
  }

  Future<void> deleteArea(String areaId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final areaProjects = await (db.select(db.projects)
          ..where((p) => p.areaId.equals(areaId) & p.deletedAt.isNull()))
        .get();
    final areaTasks = await (db.select(db.tasks)
          ..where((t) => t.areaId.equals(areaId) & t.deletedAt.isNull()))
        .get();
    final areaHabits = await (db.select(db.habits)
          ..where((h) => h.areaId.equals(areaId) & h.deletedAt.isNull()))
        .get();
    final areaGoals = await (db.select(db.goals)
          ..where((g) => g.areaId.equals(areaId) & g.deletedAt.isNull()))
        .get();
    final areaSectionKey = AreaSectionHelper.scopeKeyForArea(areaId);
    final areaSections = await (db.select(db.sections)
          ..where(
            (s) => s.projectId.equals(areaSectionKey) & s.deletedAt.isNull(),
          ))
        .get();
    final areaSectionIds = areaSections.map((s) => s.id).toSet();
    final clearedSectionTaskIds = areaSectionIds.isEmpty
        ? const <String>{}
        : (await (db.select(db.tasks)
                  ..where(
                    (t) =>
                        t.deletedAt.isNull() & t.sectionId.isIn(areaSectionIds),
                  ))
                .get())
            .map((t) => t.id)
            .toSet();
    final areaTaskIds = areaTasks.map((t) => t.id).toSet();

    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.core,
        entityType: SyncEntityType.area,
        entityId: areaId,
        op: SyncOp.delete,
        fields: <String, Object?>{'deletedAt': now, 'updatedAt': now},
      ),
      for (final s in areaSections)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.section,
          entityId: s.id,
          op: SyncOp.delete,
          fields: <String, Object?>{'deletedAt': now},
        ),
      for (final p in areaProjects)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.project,
          entityId: p.id,
          op: SyncOp.patch,
          fields: <String, Object?>{'areaId': null, 'updatedAt': now},
        ),
      for (final t in areaTasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'areaId': null,
            if (clearedSectionTaskIds.contains(t.id)) 'sectionId': null,
            'updatedAt': now,
          },
        ),
      for (final tid in clearedSectionTaskIds)
        if (!areaTaskIds.contains(tid))
          MutationSpec(
            module: SyncModule.tasks,
            entityType: SyncEntityType.task,
            entityId: tid,
            op: SyncOp.patch,
            fields: <String, Object?>{'sectionId': null, 'updatedAt': now},
          ),
      for (final h in areaHabits)
        MutationSpec(
          module: SyncModule.habits,
          entityType: SyncEntityType.habit,
          entityId: h.id,
          op: SyncOp.patch,
          fields: <String, Object?>{'areaId': null, 'updatedAt': now},
        ),
      for (final g in areaGoals)
        MutationSpec(
          module: SyncModule.goals,
          entityType: SyncEntityType.goal,
          entityId: g.id,
          op: SyncOp.patch,
          fields: <String, Object?>{'areaId': null, 'updatedAt': now},
        ),
    ]);
  }

  // --- Projects & Sections ---

  Future<String> createProject({
    required String name,
    String? areaId,
    String? descriptionMd,
    String? colorToken,
  }) async {
    final existing = await (db.select(db.projects)
          ..where((p) => p.deletedAt.isNull())
          ..orderBy([(p) => OrderingTerm.desc(p.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = existing == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(existing.sortOrder);
    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'areaId': areaId,
        'name': name.trim(),
        'descriptionMd': descriptionMd,
        'colorToken': colorToken ?? 'indigo',
        'status': 'active',
        'sortOrder': sortOrder,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> updateProject(
    String projectId, {
    String? name,
    String? colorToken,
    String? areaId,
    bool updateAreaId = false,
    bool? useStatusSections,
    String? visibleStatusesJson,
    bool updateVisibleStatuses = false,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final projectFields = <String, Object?>{
      'name': ?name?.trim(),
      'colorToken': ?colorToken,
      if (updateAreaId) 'areaId': areaId,
      'useStatusSections': ?useStatusSections,
      if (updateVisibleStatuses) 'visibleStatusesJson': visibleStatusesJson,
      'updatedAt': now,
    };

    if (!updateAreaId) {
      await sync.mutate(
        module: SyncModule.tasks,
        entityType: SyncEntityType.project,
        entityId: projectId,
        op: SyncOp.patch,
        fields: projectFields,
      );
      return;
    }

    final projectTasks = await (db.select(db.tasks)
          ..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull()))
        .get();
    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.tasks,
        entityType: SyncEntityType.project,
        entityId: projectId,
        op: SyncOp.patch,
        fields: projectFields,
      ),
      for (final t in projectTasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'areaId': areaId,
            'updatedAt': now,
          },
        ),
    ]);
  }

  /// Persists and syncs a project's filter configuration via `projects.filter_json`.
  Future<void> setProjectFilter(
    String projectId,
    ProjectFilterConfig config,
  ) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: projectId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'filterJson': config.isDefault ? null : config.toJsonString(),
        'updatedAt': now,
      },
    );
  }

  Future<void> deleteProject(String projectId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final projectSections = await (db.select(db.sections)
          ..where((s) => s.projectId.equals(projectId) & s.deletedAt.isNull()))
        .get();
    final projectTasks = await (db.select(db.tasks)
          ..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull()))
        .get();
    final linked = await (db.select(db.entityLinks)
          ..where(
            (l) =>
                l.deletedAt.isNull() &
                l.targetType.equals('project') &
                l.targetId.equals(projectId),
          ))
        .get();

    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.tasks,
        entityType: SyncEntityType.project,
        entityId: projectId,
        op: SyncOp.delete,
        fields: <String, Object?>{'deletedAt': now, 'updatedAt': now},
      ),
      for (final s in projectSections)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.section,
          entityId: s.id,
          op: SyncOp.delete,
          fields: <String, Object?>{'deletedAt': now},
        ),
      for (final t in projectTasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'projectId': null,
            'sectionId': null,
            'updatedAt': now,
          },
        ),
      for (final l in linked)
        MutationSpec(
          module: SyncModule.core,
          entityType: SyncEntityType.entityLink,
          entityId: l.id,
          op: SyncOp.delete,
          fields: <String, Object?>{'deletedAt': now},
        ),
    ]);
  }

  Future<String> createSection({
    required String projectId,
    required String name,
  }) async {
    final existing = await (db.select(db.sections)
          ..where(
            (s) => s.projectId.equals(projectId) & s.deletedAt.isNull(),
          )
          ..orderBy([(s) => OrderingTerm.desc(s.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = existing == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(existing.sortOrder);
    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.section,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'projectId': projectId,
        'name': name.trim(),
        'sortOrder': sortOrder,
        'createdAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  /// Renames a project section or custom area section and emits a sync patch.
  Future<void> renameSection(String sectionId, String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final existing = await (db.select(db.sections)
          ..where((s) => s.id.equals(sectionId)))
        .getSingleOrNull();
    if (existing == null ||
        existing.deletedAt != null ||
        existing.name == clean) {
      return;
    }
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.section,
      entityId: sectionId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'name': clean,
      },
    );
  }

  /// Persists the explicit display order of [orderedSectionIds] using evenly
  /// spaced fractional index keys and emits sync patches for changed sections.
  Future<void> reorderSections(List<String> orderedSectionIds) async {
    if (orderedSectionIds.isEmpty) return;
    final seen = <String>{};
    final uniqueIds = <String>[
      for (final id in orderedSectionIds)
        if (seen.add(id)) id,
    ];
    final rows = await (db.select(db.sections)
          ..where((s) => s.id.isIn(uniqueIds) & s.deletedAt.isNull()))
        .get();
    final byId = <String, Section>{for (final r in rows) r.id: r};
    final validSections = <Section>[
      for (final id in uniqueIds)
        if (byId.containsKey(id)) byId[id]!,
    ];
    if (validSections.length < 2) return;

    final keys = FractionalIndex.generateN(validSections.length);
    final specs = <MutationSpec>[];
    for (var i = 0; i < validSections.length; i++) {
      final sec = validSections[i];
      if (sec.sortOrder == keys[i]) continue;
      specs.add(
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.section,
          entityId: sec.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'sortOrder': keys[i],
          },
        ),
      );
    }
    if (specs.isNotEmpty) {
      await sync.mutateBatch(specs);
    }
  }

  Future<void> deleteSection(
    String sectionId, {
    String? actorMemberId,
    String? actorNickname,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final section = await (db.select(db.sections)
          ..where((s) => s.id.equals(sectionId)))
        .getSingleOrNull();
    final sectionTasks = await (db.select(db.tasks)
          ..where((t) => t.sectionId.equals(sectionId) & t.deletedAt.isNull()))
        .get();
    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.tasks,
        entityType: SyncEntityType.section,
        entityId: sectionId,
        op: SyncOp.delete,
        fields: <String, Object?>{'deletedAt': now},
      ),
      for (final t in sectionTasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{'sectionId': null, 'updatedAt': now},
        ),
    ]);
    if (sectionTasks.isNotEmpty) {
      final logicalId = UuidV7.generate();
      final actorCache = <String?, ({String? memberId, String? nickname})>{};
      for (final t in sectionTasks) {
        final actor = actorCache.containsKey(t.projectId)
            ? actorCache[t.projectId]!
            : actorCache[t.projectId] = await _resolveActor(
                projectId: t.projectId,
                actorMemberId: actorMemberId,
                actorNickname: actorNickname,
              );
        await _recordActivity(
          scopeProjectId: t.projectId,
          scopeAreaId: t.areaId,
          taskId: t.id,
          taskTitle: t.title,
          actorMemberId: actor.memberId,
          actorNickname: actor.nickname,
          actionType: 'updated',
          summaryRu:
              'перенёс из удалённой секции «${section?.name ?? ''}» в «Без секции»',
          occurredAt: now,
          logicalChangeId: logicalId,
        );
      }
    }
  }

  Future<void> deleteTag(String tagId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final links = await (db.select(db.taskTags)
          ..where((tt) => tt.tagId.equals(tagId) & tt.deletedAt.isNull()))
        .get();
    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.core,
        entityType: SyncEntityType.tag,
        entityId: tagId,
        op: SyncOp.delete,
        fields: <String, Object?>{'deletedAt': now},
      ),
      for (final tt in links)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.taskTag,
          entityId: '${tt.taskId}:${tt.tagId}',
          op: SyncOp.delete,
          fields: <String, Object?>{
            'taskId': tt.taskId,
            'tagId': tt.tagId,
            'deletedAt': now,
          },
        ),
    ]);
  }

  // --- Tags ---

  Future<String> ensureTag(String name, {String colorToken = 'slate'}) async {
    final clean = name.trim();
    final existing = await (db.select(db.tags)
          ..where((t) => t.name.equals(clean) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (existing != null) return existing.id;

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.tag,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'name': clean,
        'colorToken': colorToken,
        'createdAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> setTaskTag({
    required String taskId,
    required String tagId,
    required bool attached,
  }) {
    final entityId = '$taskId:$tagId';
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.taskTag,
      entityId: entityId,
      op: attached ? SyncOp.upsert : SyncOp.delete,
      fields: <String, Object?>{
        'taskId': taskId,
        'tagId': tagId,
        'deletedAt': attached ? null : now,
      },
    );
  }

  // --- Tasks ---

  Future<String> createTask({
    required String title,
    String? descriptionMd,
    String? areaId,
    String? projectId,
    String? sectionId,
    TaskStatus status = TaskStatus.todo,
    bool isImportant = false,
    bool isUrgent = false,
    bool isEvent = false,
    LocalDate? scheduledDate,
    String? scheduledTime,
    LocalDate? deadline,
    RecurrenceRule? recurrence,
    String? reminderOffsetsJson,
    String? linkedHabitId,
    String? assigneeMemberId,
    String? creatorMemberId,
    String? actorNickname,
  }) async {
    final last = await (db.select(db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = last == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(last.sortOrder);

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;

    String? effectiveAreaId = areaId;
    if (effectiveAreaId == null && projectId != null) {
      final project = await (db.select(db.projects)
            ..where((p) => p.id.equals(projectId)))
          .getSingleOrNull();
      effectiveAreaId = project?.areaId;
    }

    final actor = await _resolveActor(
      projectId: projectId,
      actorMemberId: creatorMemberId,
      actorNickname: actorNickname,
    );
    final cleanTitle = title.trim();
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'title': cleanTitle,
        'descriptionMd': descriptionMd,
        'areaId': effectiveAreaId,
        'projectId': projectId,
        'sectionId': sectionId,
        'status': status.value,
        'isImportant': isImportant,
        'isUrgent': isUrgent,
        'suppressAutoUrgent': false,
        'isEvent': isEvent,
        'scheduledDate': scheduledDate?.toIsoString(),
        'scheduledTime': scheduledTime,
        'deadline': deadline?.toIsoString(),
        'recurrenceJson': recurrence?.toJsonString(),
        'reminderOffsetsJson': reminderOffsetsJson,
        'linkedHabitId': linkedHabitId,
        'assigneeMemberId': assigneeMemberId,
        'creatorMemberId': actor.memberId,
        'completedByMemberId':
            !isEvent && status.isClosed ? actor.memberId : null,
        'sortOrder': sortOrder,
        'completedAt': !isEvent && status.isClosed ? now : null,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    await _recordActivity(
      scopeProjectId: projectId,
      scopeAreaId: effectiveAreaId,
      taskId: id,
      taskTitle: cleanTitle,
      actorMemberId: actor.memberId,
      actorNickname: actor.nickname,
      actionType: 'created',
      summaryRu: isEvent ? 'создал событие' : 'создал задачу',
      occurredAt: now,
    );
    return id;
  }

  /// Creates multiple tasks from resolved Quick Capture batch lines in source order (§1).
  ///
  /// Handles case-insensitive tag creation/linking, partial-failure tracking,
  /// and ActivityLog recording.
  Future<BatchCaptureCommitResult> createTasksBatch(
    List<CaptureLineItem> items, {
    String? actorMemberId,
    String? actorNickname,
    Map<String, String>? tagColorTokens,
    bool Function(String? projectId)? canCreateInProject,
  }) async {
    final candidates = items.where((i) => i.isTask).toList(growable: false);
    if (candidates.isEmpty) {
      return const BatchCaptureCommitResult(
        createdTaskIds: <String>[],
        totalAttempted: 0,
      );
    }

    final createdIds = <String>[];
    final failedLines = <int>[];
    final errorsByLine = <int, String>{};
    final logicalId = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;

    // Preload projects & tags to avoid N+1 lookups.
    final projects = await (db.select(db.projects)
          ..where((p) => p.deletedAt.isNull()))
        .get();
    final projectsById = <String, Project>{for (final p in projects) p.id: p};

    final existingTags = await (db.select(db.tags)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final tagIdByLowerName = <String, String>{
      for (final t in existingTags) t.name.trim().toLowerCase(): t.id,
    };

    final lastTask = await (db.select(db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    var cursorOrder = lastTask == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(lastTask.sortOrder);

    final deferredSync = sync.webDavConfig != null && sync.webDavConfig!.isValid;

    for (var idx = 0; idx < candidates.length; idx++) {
      final item = candidates[idx];
      if (item.hasBlockingError) {
        failedLines.add(item.lineNumber);
        errorsByLine[item.lineNumber] =
            item.issues.firstWhere((e) => e.isBlocking).messageRu;
        continue;
      }
      if (item.title.trim().isEmpty) {
        failedLines.add(item.lineNumber);
        errorsByLine[item.lineNumber] = 'Пустое название задачи';
        continue;
      }
      if (canCreateInProject != null && !canCreateInProject(item.projectId)) {
        failedLines.add(item.lineNumber);
        errorsByLine[item.lineNumber] = 'Нет права «Создаёт» в этом проекте';
        continue;
      }

      try {
        final taskId = UuidV7.generate();
        final sortOrder = idx == 0 ? cursorOrder : FractionalIndex.after(cursorOrder);
        cursorOrder = sortOrder;

        final effectiveAreaId = item.areaId ??
            (item.projectId != null ? projectsById[item.projectId!]?.areaId : null);
        final status = TaskStatus.fromValue(item.status);
        final cleanTitle = item.title.trim();

        final actor = await _resolveActor(
          projectId: item.projectId,
          actorMemberId: actorMemberId,
          actorNickname: actorNickname,
          preloadedProject:
              item.projectId != null ? projectsById[item.projectId!] : null,
        );

        final specs = <MutationSpec>[
          MutationSpec(
            module: SyncModule.tasks,
            entityType: SyncEntityType.task,
            entityId: taskId,
            op: SyncOp.upsert,
            fields: <String, Object?>{
              'title': cleanTitle,
              'descriptionMd': null,
              'areaId': effectiveAreaId,
              'projectId': item.projectId,
              'sectionId': item.sectionId,
              'status': status.value,
              'isImportant': item.isImportant,
              'isUrgent': item.isUrgent,
              'suppressAutoUrgent': false,
              'isEvent': item.isEvent,
              'scheduledDate': item.scheduledDate?.toIsoString(),
              'scheduledTime': item.scheduledTime,
              'deadline': item.deadline?.toIsoString(),
              'recurrenceJson': null,
              'reminderOffsetsJson': null,
              'linkedHabitId': null,
              'assigneeMemberId': null,
              'creatorMemberId': actor.memberId,
              'completedByMemberId':
                  !item.isEvent && status.isClosed ? actor.memberId : null,
              'sortOrder': sortOrder,
              'completedAt': !item.isEvent && status.isClosed ? now : null,
              'createdAt': now + idx,
              'updatedAt': now + idx,
              'deletedAt': null,
            },
          ),
        ];

        // Ensure tags case-insensitively and attach taskTag links.
        for (final rawTag in item.tags) {
          final cleanTag = rawTag.trim();
          if (cleanTag.isEmpty) continue;
          final lower = cleanTag.toLowerCase();
          var tagId = tagIdByLowerName[lower];
          if (tagId == null) {
            tagId = UuidV7.generate();
            tagIdByLowerName[lower] = tagId;
            specs.add(
              MutationSpec(
                module: SyncModule.core,
                entityType: SyncEntityType.tag,
                entityId: tagId,
                op: SyncOp.upsert,
                fields: <String, Object?>{
                  'name': cleanTag,
                  'colorToken': tagColorTokens?[lower] ?? 'slate',
                  'createdAt': now + idx,
                  'deletedAt': null,
                },
              ),
            );
          }
          specs.add(
            MutationSpec(
              module: SyncModule.tasks,
              entityType: SyncEntityType.taskTag,
              entityId: '$taskId:$tagId',
              op: SyncOp.upsert,
              fields: <String, Object?>{
                'taskId': taskId,
                'tagId': tagId,
                'deletedAt': null,
              },
            ),
          );
        }

        await sync.mutateBatch(specs);
        await _recordActivity(
          scopeProjectId: item.projectId,
          scopeAreaId: effectiveAreaId,
          taskId: taskId,
          taskTitle: cleanTitle,
          actorMemberId: actor.memberId,
          actorNickname: actor.nickname,
          actionType: 'created',
          summaryRu: item.isEvent ? 'создал событие' : 'создал задачу',
          occurredAt: now + idx,
          logicalChangeId: logicalId,
        );
        createdIds.add(taskId);
      } catch (e) {
        failedLines.add(item.lineNumber);
        errorsByLine[item.lineNumber] = 'Не удалось сохранить: $e';
      }
    }

    return BatchCaptureCommitResult(
      createdTaskIds: createdIds,
      failedLineNumbers: failedLines,
      errorsByLine: errorsByLine,
      deferredSync: deferredSync,
      totalAttempted: candidates.length,
    );
  }

  Future<void> patchTask(
    String taskId,
    Map<String, Object?> fields, {
    String? actorMemberId,
    String? actorNickname,
    String? summaryOverrideRu,
    bool skipActivityLog = false,
  }) async {
    final needsExisting = !skipActivityLog || fields.containsKey('status');
    final existing = needsExisting
        ? await (db.select(db.tasks)..where((t) => t.id.equals(taskId)))
            .getSingleOrNull()
        : null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextProjectId = fields.containsKey('projectId')
        ? fields['projectId'] as String?
        : existing?.projectId;
    final actor = needsExisting
        ? await _resolveActor(
            projectId: nextProjectId,
            actorMemberId: actorMemberId,
            actorNickname: actorNickname,
          )
        : (memberId: actorMemberId, nickname: actorNickname);

    final effectiveFields = <String, Object?>{
      ...fields,
      'updatedAt': now,
    };
    if (existing != null && !existing.isEvent && fields.containsKey('status')) {
      final prevStatus = TaskStatus.fromValue(existing.status);
      final nextStatus = TaskStatus.fromValue(fields['status'] as String?);
      if (nextStatus.isClosed && !prevStatus.isClosed) {
        if (!effectiveFields.containsKey('completedByMemberId') ||
            effectiveFields['completedByMemberId'] == null) {
          if (actor.memberId != null) {
            effectiveFields['completedByMemberId'] = actor.memberId;
          }
        }
        if (!effectiveFields.containsKey('completedAt') ||
            effectiveFields['completedAt'] == null) {
          effectiveFields['completedAt'] = now;
        }
      } else if (!nextStatus.isClosed && prevStatus.isClosed) {
        if (!effectiveFields.containsKey('completedByMemberId')) {
          effectiveFields['completedByMemberId'] = null;
        }
        if (!effectiveFields.containsKey('completedAt')) {
          effectiveFields['completedAt'] = null;
        }
      }
    }

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.patch,
      fields: effectiveFields,
    );
    if (!skipActivityLog && existing != null) {
      final summary =
          summaryOverrideRu ?? await _summarizePatch(existing, effectiveFields);
      if (summary != null) {
        final actionType = _classifyPatchAction(existing, effectiveFields);
        final shouldSkipDuplicateDesc = summaryOverrideRu == null &&
            actionType == 'updated' &&
            _isDescriptionOnlyFields(effectiveFields) &&
            await _shouldSkipCoalescedDescriptionLog(
              taskId: existing.id,
              actorMemberId: actor.memberId,
              summaryRu: summary,
              occurredAt: now,
            );
        if (!shouldSkipDuplicateDesc) {
          final nextAreaId = effectiveFields.containsKey('areaId')
              ? effectiveFields['areaId'] as String?
              : existing.areaId;
          await _recordActivity(
            scopeProjectId: nextProjectId,
            scopeAreaId: nextAreaId,
            taskId: existing.id,
            taskTitle: (effectiveFields['title'] as String?) ?? existing.title,
            actorMemberId: actor.memberId,
            actorNickname: actor.nickname,
            actionType: actionType,
            summaryRu: summary,
            diffJson: _safeEncodeDiff(effectiveFields),
            occurredAt: now,
          );
        }
      }
    }
  }

  /// Applies a staged [TaskBulkFieldDraft] to a frozen set of tasks with
  /// revision checks, permission hooks, completion transitions, and ActivityLogs (§2).
  Future<BulkUpdateResult> applyBulkUpdate({
    required List<Task> tasks,
    required TaskBulkFieldDraft draft,
    Map<String, int>? expectedUpdatedAtByTaskId,
    MultiworkAccessEvaluator Function(String? projectId)? accessForProject,
    String? actorMemberId,
    String? actorNickname,
    LocalDate? today,
  }) async {
    if (tasks.isEmpty || !draft.hasChanges) {
      return const BulkUpdateResult(updatedTaskIds: <String>[]);
    }

    final conflicts = <BulkUpdateConflict>[];
    final errors = <String, String>{};
    final updated = <String>[];
    final skipped = <String>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    final logicalId = UuidV7.generate();
    final completionDay = today ?? LocalDate.today();

    final ids = tasks.map((t) => t.id).toList(growable: false);
    final freshRows =
        await (db.select(db.tasks)..where((t) => t.id.isIn(ids))).get();
    final freshById = <String, Task>{for (final t in freshRows) t.id: t};

    // Detect concurrent modification conflicts before committing any task.
    if (expectedUpdatedAtByTaskId != null) {
      for (final task in tasks) {
        final fresh = freshById[task.id];
        final expected = expectedUpdatedAtByTaskId[task.id];
        if (fresh == null || fresh.deletedAt != null) {
          errors[task.id] = 'Задача была удалена';
          continue;
        }
        if (expected != null && fresh.updatedAt != expected) {
          conflicts.add(
            BulkUpdateConflict(
              taskId: task.id,
              taskTitle: fresh.title,
              expectedUpdatedAt: expected,
              actualUpdatedAt: fresh.updatedAt,
            ),
          );
        }
      }
      if (conflicts.isNotEmpty) {
        return BulkUpdateResult(
          updatedTaskIds: const <String>[],
          conflicts: conflicts,
          errorsByTaskId: errors,
        );
      }
    }

    final projects = await (db.select(db.projects)
          ..where((p) => p.deletedAt.isNull()))
        .get();
    final projectsById = <String, Project>{for (final p in projects) p.id: p};

    for (final original in tasks) {
      final task = freshById[original.id];
      if (task == null || task.deletedAt != null) {
        skipped.add(original.id);
        continue;
      }

      final access = accessForProject?.call(task.projectId) ??
          const MultiworkAccessEvaluator.solo();
      if (!access.canEdit &&
          !(draft.assigneeMemberId.isDirty &&
              draft.touchedFieldKeys.length == 1 &&
              access.canAssign)) {
        errors[task.id] = 'Нет права «Редактирует»';
        continue;
      }
      if (draft.assigneeMemberId.isDirty && !access.canAssign) {
        errors[task.id] = 'Нет права «Назначает исполнителя»';
        continue;
      }

      try {
        final actor = await _resolveActor(
          projectId: task.projectId,
          actorMemberId: actorMemberId,
          actorNickname: actorNickname,
          preloadedProject:
              task.projectId != null ? projectsById[task.projectId!] : null,
        );
        // Handle completion status transition through domain helper for
        // recurring archive + next cycle + linked habit trigger.
        if (draft.status.isSet &&
            draft.status.value == TaskStatus.done &&
            !TaskStatus.fromValue(task.status).isClosed &&
            !task.isEvent) {
          await toggleTaskCompletion(
            task,
            today: completionDay,
            actorMemberId: actor.memberId,
            actorNickname: actor.nickname,
            logicalChangeId: logicalId,
          );
        }

        final patch = <String, Object?>{};
        if (draft.status.isSet &&
            !(draft.status.value == TaskStatus.done &&
                !TaskStatus.fromValue(task.status).isClosed &&
                !task.isEvent)) {
          final nextStatus = draft.status.value!;
          patch['status'] = nextStatus.value;
          if (nextStatus.isClosed) {
            patch['completedAt'] = now;
            patch['completedByMemberId'] = actor.memberId;
          } else {
            patch['completedAt'] = null;
            patch['completedByMemberId'] = null;
          }
        }
        if (draft.scheduledDate.isSet) {
          patch['scheduledDate'] = draft.scheduledDate.value!.toIsoString();
        } else if (draft.scheduledDate.isClear) {
          patch['scheduledDate'] = null;
        }
        if (draft.scheduledTime.isSet) {
          patch['scheduledTime'] = draft.scheduledTime.value;
        } else if (draft.scheduledTime.isClear) {
          patch['scheduledTime'] = null;
        }
        if (draft.deadline.isSet) {
          patch['deadline'] = draft.deadline.value!.toIsoString();
          patch['suppressAutoUrgent'] = false;
        } else if (draft.deadline.isClear) {
          patch['deadline'] = null;
        }
        if (draft.projectId.isSet) {
          final nextProjId = draft.projectId.value!;
          patch['projectId'] = nextProjId;
          final proj = projectsById[nextProjId];
          if (proj != null && !draft.areaId.isDirty) {
            patch['areaId'] = proj.areaId;
          }
        } else if (draft.projectId.isClear) {
          patch['projectId'] = null;
          if (!draft.sectionId.isDirty) {
            patch['sectionId'] = null;
          }
        }
        if (draft.sectionId.isSet) {
          patch['sectionId'] = draft.sectionId.value;
        } else if (draft.sectionId.isClear) {
          patch['sectionId'] = null;
        }
        if (draft.areaId.isSet) {
          patch['areaId'] = draft.areaId.value;
        } else if (draft.areaId.isClear) {
          patch['areaId'] = null;
        }
        if (draft.assigneeMemberId.isSet) {
          patch['assigneeMemberId'] = draft.assigneeMemberId.value;
        } else if (draft.assigneeMemberId.isClear) {
          patch['assigneeMemberId'] = null;
        }
        if (draft.linkedHabitId.isSet) {
          patch['linkedHabitId'] = draft.linkedHabitId.value;
        } else if (draft.linkedHabitId.isClear) {
          patch['linkedHabitId'] = null;
        }
        if (draft.isImportant.isSet) {
          patch['isImportant'] = draft.isImportant.value;
        }
        if (draft.isUrgent.isSet) {
          patch['isUrgent'] = draft.isUrgent.value;
        }
        if (draft.suppressAutoUrgent.isSet) {
          patch['suppressAutoUrgent'] = draft.suppressAutoUrgent.value;
        }
        if (draft.recurrenceJson.isSet) {
          patch['recurrenceJson'] = draft.recurrenceJson.value;
        } else if (draft.recurrenceJson.isClear) {
          patch['recurrenceJson'] = null;
        }
        if (draft.reminderOffsets.isSet) {
          final offsets = draft.reminderOffsets.value;
          patch['reminderOffsetsJson'] = offsets == null
              ? null
              : TaskReminderHelper.encodeOffsets(offsets);
        } else if (draft.reminderOffsets.isClear) {
          patch['reminderOffsetsJson'] = null;
        }

        final specs = <MutationSpec>[];
        if (patch.isNotEmpty) {
          specs.add(
            MutationSpec(
              module: SyncModule.tasks,
              entityType: SyncEntityType.task,
              entityId: task.id,
              op: SyncOp.patch,
              fields: <String, Object?>{
                ...patch,
                'updatedAt': now,
              },
            ),
          );
        }

        for (final entry in draft.tagDeltas.entries) {
          specs.add(
            MutationSpec(
              module: SyncModule.tasks,
              entityType: SyncEntityType.taskTag,
              entityId: '${task.id}:${entry.key}',
              op: entry.value ? SyncOp.upsert : SyncOp.delete,
              fields: <String, Object?>{
                'taskId': task.id,
                'tagId': entry.key,
                'deletedAt': entry.value ? null : now,
              },
            ),
          );
        }

        if (specs.isNotEmpty) {
          await sync.mutateBatch(specs);
          final summary = await _summarizePatch(task, patch) ??
              (draft.tagDeltas.isNotEmpty ? 'изменил теги' : 'изменил задачу');
          final nextProjectId = patch.containsKey('projectId')
              ? patch['projectId'] as String?
              : task.projectId;
          final nextAreaId = patch.containsKey('areaId')
              ? patch['areaId'] as String?
              : task.areaId;
          await _recordActivity(
            scopeProjectId: nextProjectId,
            scopeAreaId: nextAreaId,
            taskId: task.id,
            taskTitle: task.title,
            actorMemberId: actor.memberId,
            actorNickname: actor.nickname,
            actionType: _classifyPatchAction(task, patch),
            summaryRu: summary,
            diffJson: _safeEncodeDiff(patch),
            occurredAt: now,
            logicalChangeId: logicalId,
          );
        }

        updated.add(task.id);
      } catch (e) {
        errors[task.id] = 'Не удалось сохранить: $e';
      }
    }

    return BulkUpdateResult(
      updatedTaskIds: updated,
      skippedTaskIds: skipped,
      conflicts: conflicts,
      errorsByTaskId: errors,
    );
  }

  Future<void> deleteTask(
    String taskId, {
    String? actorMemberId,
    String? actorNickname,
    String? logicalChangeId,
  }) async {
    final existing = await (db.select(db.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.delete,
      fields: <String, Object?>{
        'deletedAt': now,
        'updatedAt': now,
      },
    );
    if (existing != null) {
      final actor = await _resolveActor(
        projectId: existing.projectId,
        actorMemberId: actorMemberId,
        actorNickname: actorNickname,
      );
      await _recordActivity(
        scopeProjectId: existing.projectId,
        scopeAreaId: existing.areaId,
        taskId: existing.id,
        taskTitle: existing.title,
        actorMemberId: actor.memberId,
        actorNickname: actor.nickname,
        actionType: 'deleted',
        summaryRu: 'удалил задачу',
        occurredAt: now,
        logicalChangeId: logicalChangeId,
      );
    }
  }

  Future<void> restoreDeletedTask(
    String taskId, {
    String? actorMemberId,
    String? actorNickname,
  }) async {
    final existing = await (db.select(db.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'deletedAt': null,
        'updatedAt': now,
      },
    );
    if (existing != null) {
      final actor = await _resolveActor(
        projectId: existing.projectId,
        actorMemberId: actorMemberId,
        actorNickname: actorNickname,
      );
      await _recordActivity(
        scopeProjectId: existing.projectId,
        scopeAreaId: existing.areaId,
        taskId: existing.id,
        taskTitle: existing.title,
        actorMemberId: actor.memberId,
        actorNickname: actor.nickname,
        actionType: 'updated',
        summaryRu: 'восстановил задачу',
        occurredAt: now,
      );
    }
  }

  /// Toggles task completion, handling recurring tasks by archiving the
  /// completed occurrence, advancing dates, and resetting subtasks.
  Future<void> toggleTaskCompletion(
    Task task, {
    LocalDate? today,
    String? actorMemberId,
    String? actorNickname,
    String? logicalChangeId,
  }) async {
    if (task.isEvent) return;
    final actor = await _resolveActor(
      projectId: task.projectId,
      actorMemberId: actorMemberId,
      actorNickname: actorNickname,
    );
    final currentStatus = TaskStatus.fromValue(task.status);
    final now = DateTime.now().millisecondsSinceEpoch;
    final completionDay = today ?? LocalDate.today();

    if (currentStatus.isClosed) {
      await patchTask(
        task.id,
        <String, Object?>{
          'status': TaskStatus.todo.value,
          'completedAt': null,
          'completedByMemberId': null,
        },
        actorMemberId: actor.memberId,
        actorNickname: actor.nickname,
        summaryOverrideRu: 'вернул в работу',
      );
      return;
    }

    final rule = RecurrenceRule.tryParse(task.recurrenceJson);
    if (rule == null) {
      final specs = <MutationSpec>[
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: task.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'status': TaskStatus.done.value,
            'completedAt': now,
            'completedByMemberId': actor.memberId,
            'updatedAt': now,
          },
        ),
        ...await _linkedHabitSpecs(
          task.linkedHabitId,
          completionDay: completionDay,
          nowMs: now,
        ),
      ];
      await sync.mutateBatch(specs);
      await _recordActivity(
        scopeProjectId: task.projectId,
        scopeAreaId: task.areaId,
        taskId: task.id,
        taskTitle: task.title,
        actorMemberId: actor.memberId,
        actorNickname: actor.nickname,
        actionType: 'completed',
        summaryRu: 'выполнил задачу',
        occurredAt: now,
        logicalChangeId: logicalChangeId,
      );
      return;
    }

    final next = RecurrenceCalculator.computeNext(
      rule: rule,
      currentScheduled: LocalDate.tryParse(task.scheduledDate),
      currentDeadline: LocalDate.tryParse(task.deadline),
      completionDate: completionDay,
    );

    final subtasks = await (db.select(db.subtasks)
          ..where((s) => s.taskId.equals(task.id) & s.deletedAt.isNull()))
        .get();

    final historyId = UuidV7.generate();
    final specs = <MutationSpec>[
      // Save completed snapshot into history
      MutationSpec(
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: historyId,
        op: SyncOp.upsert,
        fields: <String, Object?>{
          'title': task.title,
          'descriptionMd': task.descriptionMd,
          'areaId': task.areaId,
          'projectId': task.projectId,
          'sectionId': task.sectionId,
          'status': TaskStatus.done.value,
          'isImportant': task.isImportant,
          'isUrgent': task.isUrgent,
          'suppressAutoUrgent': task.suppressAutoUrgent,
          'isEvent': false,
          'scheduledDate': task.scheduledDate ?? completionDay.toIsoString(),
          'scheduledTime': task.scheduledTime,
          'deadline': task.deadline,
          'recurrenceJson': null,
          'linkedHabitId': task.linkedHabitId,
          'assigneeMemberId': task.assigneeMemberId,
          'creatorMemberId': task.creatorMemberId,
          'completedByMemberId': actor.memberId,
          'sortOrder': task.sortOrder,
          'completedAt': now,
          'createdAt': now,
          'updatedAt': now,
          'deletedAt': null,
        },
      ),
      // Advance current recurring task to next cycle
      MutationSpec(
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: task.id,
        op: SyncOp.patch,
        fields: <String, Object?>{
          'status': TaskStatus.todo.value,
          'scheduledDate': next.nextScheduled?.toIsoString(),
          'deadline': next.nextDeadline?.toIsoString(),
          'suppressAutoUrgent': false,
          'completedAt': null,
          'completedByMemberId': null,
          'updatedAt': now,
        },
      ),
      // Reset all checklist subtasks for the new cycle
      for (final sub in subtasks)
        if (sub.isDone)
          MutationSpec(
            module: SyncModule.tasks,
            entityType: SyncEntityType.subtask,
            entityId: sub.id,
            op: SyncOp.patch,
            fields: const <String, Object?>{'isDone': false},
          ),
      ...await _linkedHabitSpecs(
        task.linkedHabitId,
        completionDay: completionDay,
        nowMs: now,
      ),
    ];

    await sync.mutateBatch(specs);
    await _recordActivity(
      scopeProjectId: task.projectId,
      scopeAreaId: task.areaId,
      taskId: task.id,
      taskTitle: task.title,
      actorMemberId: actor.memberId,
      actorNickname: actor.nickname,
      actionType: 'completed',
      summaryRu: 'выполнил повторяющуюся задачу',
      occurredAt: now,
      logicalChangeId: logicalChangeId,
    );
  }

  Future<List<MutationSpec>> _linkedHabitSpecs(
    String? linkedHabitId, {
    required LocalDate completionDay,
    required int nowMs,
  }) async {
    if (linkedHabitId == null || linkedHabitId.isEmpty) {
      return const <MutationSpec>[];
    }
    final habit = await (db.select(db.habits)
          ..where((h) => h.id.equals(linkedHabitId) & h.deletedAt.isNull()))
        .getSingleOrNull();
    if (habit == null) return const <MutationSpec>[];

    final dateKey = completionDay.toIsoString();
    final logId = '${habit.id}:$dateKey';
    final type = HabitType.fromValue(habit.habitType);

    double value = 1.0;
    if (type == HabitType.quantitative) {
      final existing = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals(logId)))
          .getSingleOrNull();
      final existingVal =
          (existing != null && existing.deletedAt == null) ? existing.value : 0.0;
      final target = habit.targetValue ?? 1.0;
      final step =
          (habit.stepValue != null && habit.stepValue! > 0) ? habit.stepValue! : target;
      value = math.max(existingVal + step, target);
    }

    return <MutationSpec>[
      MutationSpec(
        module: SyncModule.habits,
        entityType: SyncEntityType.habitLog,
        entityId: logId,
        op: SyncOp.upsert,
        fields: <String, Object?>{
          'habitId': habit.id,
          'dateKey': dateKey,
          'status': HabitLogStatus.completed.value,
          'value': value,
          'updatedAt': nowMs,
          'deletedAt': null,
        },
      ),
    ];
  }

  /// Auto-completes passed non-recurring (or exhausted recurring) events and
  /// immediately advances active recurring events to the first occurrence that
  /// has not yet passed as of [now].
  ///
  /// Returns the number of events updated. Idempotent and safe to call
  /// repeatedly; emits sync patches only for events that actually change.
  Future<int> processPassedEvents({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final nowMs = current.millisecondsSinceEpoch;
    final candidates = await (db.select(db.tasks)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.isEvent.equals(true) &
                t.status.isNotIn(<String>[
                  TaskStatus.done.value,
                  TaskStatus.cancelled.value,
                ]),
          ))
        .get();
    if (candidates.isEmpty) return 0;

    final specs = <MutationSpec>[];
    for (final task in candidates) {
      final resolution = EventRolloverHelper.resolve(task, now: current);
      if (resolution == null) continue;

      if (resolution.shouldComplete) {
        specs.add(
          MutationSpec(
            module: SyncModule.tasks,
            entityType: SyncEntityType.task,
            entityId: task.id,
            op: SyncOp.patch,
            fields: <String, Object?>{
              'status': TaskStatus.done.value,
              'completedAt': nowMs,
              'completedByMemberId': null,
              'updatedAt': nowMs,
            },
          ),
        );
      } else {
        specs.add(
          MutationSpec(
            module: SyncModule.tasks,
            entityType: SyncEntityType.task,
            entityId: task.id,
            op: SyncOp.patch,
            fields: <String, Object?>{
              'status': TaskStatus.todo.value,
              'scheduledDate': resolution.nextScheduledDate?.toIsoString(),
              'deadline': resolution.nextDeadline?.toIsoString(),
              if (resolution.nextRecurrenceJson != task.recurrenceJson)
                'recurrenceJson': resolution.nextRecurrenceJson,
              'completedAt': null,
              'completedByMemberId': null,
              'updatedAt': nowMs,
            },
          ),
        );
      }
    }

    if (specs.isEmpty) return 0;
    await sync.mutateBatch(specs);
    return specs.length;
  }

  /// Reschedules all overdue tasks to [today].
  Future<void> rescheduleOverdueToToday(
    List<Task> tasks,
    LocalDate today,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final todayIso = today.toIsoString();
    final specs = <MutationSpec>[
      for (final t in tasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'scheduledDate': todayIso,
            'updatedAt': now,
          },
        ),
    ];
    await sync.mutateBatch(specs);
  }

  /// Restores previous `scheduledDate` values for a batch of tasks (e.g. Undo).
  Future<void> restoreScheduledDates(
    Map<String, String?> previousDates,
  ) async {
    if (previousDates.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final specs = <MutationSpec>[
      for (final entry in previousDates.entries)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: entry.key,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'scheduledDate': entry.value,
            'updatedAt': now,
          },
        ),
    ];
    await sync.mutateBatch(specs);
  }

  // --- Subtasks ---

  Future<String> addSubtask({
    required String taskId,
    required String title,
  }) async {
    final last = await (db.select(db.subtasks)
          ..where((s) => s.taskId.equals(taskId) & s.deletedAt.isNull())
          ..orderBy([(s) => OrderingTerm.desc(s.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = last == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(last.sortOrder);

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.subtask,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'taskId': taskId,
        'title': title.trim(),
        'isDone': false,
        'sortOrder': sortOrder,
        'createdAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> toggleSubtask(Subtask subtask) {
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.subtask,
      entityId: subtask.id,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'isDone': !subtask.isDone,
      },
    );
  }

  Future<void> deleteSubtask(String subtaskId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.subtask,
      entityId: subtaskId,
      op: SyncOp.delete,
      fields: <String, Object?>{'deletedAt': now},
    );
  }

  Future<void> reorderSubtask({
    required String subtaskId,
    required String newSortOrder,
  }) {
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.subtask,
      entityId: subtaskId,
      op: SyncOp.patch,
      fields: <String, Object?>{'sortOrder': newSortOrder},
    );
  }

  // --- Reordering & Eisenhower Matrix ---

  /// Updates a task's fractional [newSortOrder] along with optional [sectionId]
  /// and [extraFields], logging section moves to [ActivityLogs].
  Future<void> reorderTask({
    required String taskId,
    required String newSortOrder,
    String? sectionId,
    bool updateSectionId = false,
    Map<String, Object?> extraFields = const <String, Object?>{},
    String? actorMemberId,
    String? actorNickname,
  }) async {
    final fields = <String, Object?>{
      ...extraFields,
      if (updateSectionId) 'sectionId': sectionId,
      'sortOrder': newSortOrder,
    };
    final sectionChanged =
        updateSectionId || extraFields.containsKey('sectionId');
    await patchTask(
      taskId,
      fields,
      actorMemberId: actorMemberId,
      actorNickname: actorNickname,
      skipActivityLog: !sectionChanged && extraFields.isEmpty,
    );
  }

  /// Formats tasks as clean Markdown for Bulk Copy `.md` (§2).
  static String formatTasksAsMarkdown(
    List<Task> tasks, {
    Map<String, Project>? projectsById,
    Map<String, List<Tag>>? tagsByTaskId,
    LocalDate? relativeTo,
    bool Function(Task task)? canIncludeMetadata,
  }) {
    final ref = relativeTo ?? LocalDate.today();
    final buffer = StringBuffer();
    for (var i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      final status = TaskStatus.fromValue(t.status);
      final checkbox = status == TaskStatus.done ? '[x]' : '[ ]';
      final escapedTitle = _escapeMarkdownTitle(t.title);
      final parts = <String>['- $checkbox $escapedTitle'];

      if (status == TaskStatus.cancelled) {
        parts.add('Отменено');
      }

      final allowMeta = canIncludeMetadata == null || canIncludeMetadata(t);
      if (allowMeta) {
        final sched = LocalDate.tryParse(t.scheduledDate);
        if (sched != null) {
          parts.add('План: ${sched.formatDayMonthRussian()}');
        }
        final dead = LocalDate.tryParse(t.deadline);
        if (dead != null) {
          final prefix = dead < ref ? 'Просрочено: ' : 'До: ';
          parts.add('$prefix${dead.formatDayMonthRussian()}');
        }
        if (t.scheduledTime != null && t.scheduledTime!.trim().isNotEmpty) {
          parts.add(t.scheduledTime!.trim());
        }
        final proj =
            (t.projectId != null && projectsById != null)
                ? projectsById[t.projectId!]
                : null;
        final tags =
            tagsByTaskId != null ? (tagsByTaskId[t.id] ?? const <Tag>[]) : const <Tag>[];
        final contextParts = <String>[
          if (proj != null) '@${proj.name}',
          for (final tag in tags) '#${tag.name}',
        ];
        if (contextParts.isNotEmpty) {
          parts.add(contextParts.join(' '));
        }
      }

      if (i > 0) buffer.writeln();
      buffer.write(parts.join(' · '));
    }
    return buffer.toString();
  }

  static String _escapeMarkdownTitle(String raw) {
    final folded = raw.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    return folded
        .replaceAll(r'\', r'\\')
        .replaceAll('[', r'\[')
        .replaceAll(']', r'\]')
        .replaceAll('*', r'\*')
        .replaceAll('_', r'\_')
        .replaceAll('`', r'\`');
  }

  static const int _descriptionLogCoalesceWindowMs = 60 * 1000;

  static bool _isDescriptionOnlyFields(Map<String, Object?> fields) {
    return fields.containsKey('descriptionMd') &&
        fields.keys.every((k) => k == 'descriptionMd' || k == 'updatedAt');
  }

  static bool _isDescriptionOnlyDiff(String? diffJson) {
    if (diffJson == null || diffJson.isEmpty) return false;
    try {
      final decoded = jsonDecode(diffJson);
      if (decoded is! Map<String, dynamic>) return false;
      return decoded.containsKey('descriptionMd') &&
          decoded.keys.every((k) => k == 'descriptionMd' || k == 'updatedAt');
    } catch (_) {
      return false;
    }
  }

  Future<bool> _shouldSkipCoalescedDescriptionLog({
    required String taskId,
    required String? actorMemberId,
    required String summaryRu,
    required int occurredAt,
  }) async {
    final latest = await (db.select(db.activityLogs)
          ..where((l) => l.taskId.equals(taskId))
          ..orderBy([
            (l) => OrderingTerm.desc(l.occurredAt),
            (l) => OrderingTerm.desc(l.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    if (latest == null) return false;
    if (latest.actionType != 'updated') return false;
    if (latest.actorMemberId != actorMemberId) return false;
    if (latest.summaryRu != summaryRu) return false;
    if (!_isDescriptionOnlyDiff(latest.diffJson)) return false;
    final delta = occurredAt - latest.occurredAt;
    return delta >= 0 && delta < _descriptionLogCoalesceWindowMs;
  }

  Future<({String? memberId, String? nickname})> _resolveActor({
    required String? projectId,
    String? actorMemberId,
    String? actorNickname,
    Project? preloadedProject,
  }) async {
    final explicitId =
        (actorMemberId != null && actorMemberId.trim().isNotEmpty)
            ? actorMemberId.trim()
            : null;
    final explicitNick =
        (actorNickname != null && actorNickname.trim().isNotEmpty)
            ? actorNickname.trim()
            : null;

    if (explicitId != null && explicitNick != null) {
      return (memberId: explicitId, nickname: explicitNick);
    }
    if (projectId == null || projectId.isEmpty) {
      return (memberId: explicitId, nickname: explicitNick);
    }

    final project = preloadedProject ??
        await (db.select(db.projects)..where((p) => p.id.equals(projectId)))
            .getSingleOrNull();
    if (project == null || !project.isMultiwork) {
      return (memberId: explicitId, nickname: explicitNick);
    }

    final memberId = explicitId ??
        ((project.currentMemberId != null &&
                project.currentMemberId!.trim().isNotEmpty)
            ? project.currentMemberId!.trim()
            : (project.ownerMemberId != null &&
                    project.ownerMemberId!.trim().isNotEmpty)
                ? project.ownerMemberId!.trim()
                : null);

    String? nickname = explicitNick;
    if (nickname == null && memberId != null) {
      final member = await (db.select(db.projectMembers)
            ..where((m) => m.id.equals(memberId)))
          .getSingleOrNull();
      if (member != null) {
        nickname = ProjectMemberModel.fromRow(member).displayName;
      } else if (memberId == project.currentMemberId &&
          project.currentMemberNickname != null &&
          project.currentMemberNickname!.trim().isNotEmpty) {
        nickname = project.currentMemberNickname!.trim();
      }
    }

    return (memberId: memberId, nickname: nickname);
  }

  Future<void> _recordActivity({
    required String? scopeProjectId,
    required String? scopeAreaId,
    required String taskId,
    required String taskTitle,
    required String? actorMemberId,
    required String? actorNickname,
    required String actionType,
    required String summaryRu,
    String? diffJson,
    required int occurredAt,
    String? logicalChangeId,
  }) async {
    try {
      await db.into(db.activityLogs).insert(
            ActivityLogsCompanion.insert(
              id: UuidV7.generate(),
              scopeProjectId: Value(scopeProjectId),
              scopeAreaId: Value(scopeAreaId),
              taskId: taskId,
              taskTitle: taskTitle,
              actorMemberId: Value(actorMemberId),
              actorNickname: Value(actorNickname),
              actionType: actionType,
              summaryRu: summaryRu,
              diffJson: Value(diffJson),
              occurredAt: occurredAt,
              logicalChangeId: logicalChangeId ?? UuidV7.generate(),
            ),
          );
    } catch (_) {
      // Activity log write failure must never block core task mutations.
    }
  }

  String _classifyPatchAction(Task existing, Map<String, Object?> fields) {
    if (fields.containsKey('status')) {
      final prev = TaskStatus.fromValue(existing.status);
      final next = TaskStatus.fromValue(fields['status'] as String?);
      if (next == TaskStatus.done && prev != TaskStatus.done) {
        return 'completed';
      }
    }
    return 'updated';
  }

  Future<String?> _summarizePatch(
    Task existing,
    Map<String, Object?> fields,
  ) async {
    final parts = <String>[];
    if (fields.containsKey('deadline') && fields['deadline'] != existing.deadline) {
      final from = LocalDate.tryParse(existing.deadline)?.formatDayMonthRussian() ?? '—';
      final to = LocalDate.tryParse(fields['deadline'] as String?)?.formatDayMonthRussian() ?? '—';
      parts.add('изменил дедлайн $from → $to');
    }
    if (fields.containsKey('scheduledDate') &&
        fields['scheduledDate'] != existing.scheduledDate) {
      final from =
          LocalDate.tryParse(existing.scheduledDate)?.formatDayMonthRussian() ?? '—';
      final to = LocalDate.tryParse(fields['scheduledDate'] as String?)
              ?.formatDayMonthRussian() ??
          '—';
      parts.add('изменил план $from → $to');
    }
    if (fields.containsKey('sectionId') &&
        fields['sectionId'] != existing.sectionId) {
      final secId = fields['sectionId'] as String?;
      if (secId == null) {
        parts.add('перенёс в «Без секции»');
      } else {
        final sec = await (db.select(db.sections)..where((s) => s.id.equals(secId)))
            .getSingleOrNull();
        parts.add('перенёс в секцию «${sec?.name ?? secId}»');
      }
    }
    if (fields.containsKey('assigneeMemberId') &&
        fields['assigneeMemberId'] != existing.assigneeMemberId) {
      final nextId = fields['assigneeMemberId'] as String?;
      if (nextId == null) {
        parts.add('снял исполнителя');
      } else {
        final m = await (db.select(db.projectMembers)
              ..where((row) => row.id.equals(nextId)))
            .getSingleOrNull();
        parts.add('назначил @${m?.nickname ?? nextId}');
      }
    }
    if (fields.containsKey('status') && fields['status'] != existing.status) {
      final next = TaskStatus.fromValue(fields['status'] as String?);
      parts.add('статус → «${next.label}»');
    }
    if (fields.containsKey('descriptionMd')) {
      final prevDesc = (existing.descriptionMd ?? '').trim();
      final nextDesc = ((fields['descriptionMd'] as String?) ?? '').trim();
      if (prevDesc != nextDesc) {
        if (prevDesc.isEmpty && nextDesc.isNotEmpty) {
          parts.add('добавил описание');
        } else if (prevDesc.isNotEmpty && nextDesc.isEmpty) {
          parts.add('удалил описание');
        } else {
          parts.add('изменил описание');
        }
      }
    }
    if (parts.isNotEmpty) return parts.join(', ');
    if (fields.keys.every(
      (k) => k == 'sortOrder' || k == 'updatedAt' || k == 'descriptionMd',
    )) {
      return null;
    }
    return 'обновил задачу';
  }

  String? _safeEncodeDiff(Map<String, Object?> fields) {
    try {
      return jsonEncode(fields);
    } catch (_) {
      return null;
    }
  }

  /// Moves [task] to a target Eisenhower quadrant (`isImportant`, `isUrgent`),
  /// automatically setting `suppressAutoUrgent = true` if an auto-urgent task
  /// is dragged into a non-urgent quadrant (PLAN.md §5.1.3).
  Future<MatrixMoveResult> moveTaskToMatrixQuadrant({
    required Task task,
    required bool targetImportant,
    required bool targetUrgent,
    required LocalDate today,
    int autoUrgentDays = 2,
  }) async {
    final result = MatrixMoveResult(
      suppressedAutoUrgent: false,
      prevImportant: task.isImportant,
      prevUrgent: task.isUrgent,
      prevSuppressAutoUrgent: task.suppressAutoUrgent,
    );

    if (targetUrgent) {
      await patchTask(task.id, <String, Object?>{
        'isImportant': targetImportant,
        'isUrgent': true,
        'suppressAutoUrgent': false,
      });
      return result;
    }

    final status = TaskStatus.fromValue(task.status);
    final deadline = LocalDate.tryParse(task.deadline);
    final wouldBeAutoUrgent = !status.isClosed &&
        deadline != null &&
        deadline.differenceInDays(today) <= autoUrgentDays;

    final didSuppressNow = wouldBeAutoUrgent && !task.suppressAutoUrgent;
    await patchTask(task.id, <String, Object?>{
      'isImportant': targetImportant,
      'isUrgent': false,
      'suppressAutoUrgent': wouldBeAutoUrgent ? true : task.suppressAutoUrgent,
    });

    return MatrixMoveResult(
      suppressedAutoUrgent: didSuppressNow,
      prevImportant: task.isImportant,
      prevUrgent: task.isUrgent,
      prevSuppressAutoUrgent: task.suppressAutoUrgent,
    );
  }

  // --- Saved Filters ---

  Future<String> createSavedFilter({
    required String name,
    required TaskFilterConfig config,
  }) async {
    final last = await (db.select(db.savedFilters)
          ..where((sf) => sf.deletedAt.isNull())
          ..orderBy([(sf) => OrderingTerm.desc(sf.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = last == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(last.sortOrder);

    final id = UuidV7.generate();
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.savedFilter,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'name': name.trim(),
        'filterConfigJson': config.toJsonString(),
        'sortOrder': sortOrder,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> updateSavedFilter(
    String id, {
    String? name,
    TaskFilterConfig? config,
  }) {
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.savedFilter,
      entityId: id,
      op: SyncOp.patch,
      fields: <String, Object?>{
        if (name != null) 'name': name.trim(),
        if (config != null) 'filterConfigJson': config.toJsonString(),
      },
    );
  }

  Future<void> deleteSavedFilter(String id) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.savedFilter,
      entityId: id,
      op: SyncOp.delete,
      fields: <String, Object?>{'deletedAt': now},
    );
  }
}
