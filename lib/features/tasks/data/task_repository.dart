import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../core/date/local_date.dart';
import '../../../core/ordering/fractional_index.dart';
import '../../../core/utils/uuid_v7.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_coordinator.dart';
import '../../../data/sync/sync_event.dart';
import '../../habits/domain/habit_models.dart';
import '../domain/task_filter_config.dart';
import '../domain/task_models.dart';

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

    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.core,
        entityType: SyncEntityType.area,
        entityId: areaId,
        op: SyncOp.delete,
        fields: <String, Object?>{'deletedAt': now, 'updatedAt': now},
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
          fields: <String, Object?>{'areaId': null, 'updatedAt': now},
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

  Future<void> deleteSection(String sectionId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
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

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'title': title.trim(),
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
        'sortOrder': sortOrder,
        'completedAt': !isEvent && status.isClosed ? now : null,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> patchTask(String taskId, Map<String, Object?> fields) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        ...fields,
        'updatedAt': now,
      },
    );
  }

  Future<void> deleteTask(String taskId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.delete,
      fields: <String, Object?>{
        'deletedAt': now,
        'updatedAt': now,
      },
    );
  }

  Future<void> restoreDeletedTask(String taskId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.task,
      entityId: taskId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'deletedAt': null,
        'updatedAt': now,
      },
    );
  }

  /// Toggles task completion, handling recurring tasks by archiving the
  /// completed occurrence, advancing dates, and resetting subtasks.
  Future<void> toggleTaskCompletion(
    Task task, {
    LocalDate? today,
  }) async {
    if (task.isEvent) return;
    final currentStatus = TaskStatus.fromValue(task.status);
    final now = DateTime.now().millisecondsSinceEpoch;
    final completionDay = today ?? LocalDate.today();

    if (currentStatus.isClosed) {
      await patchTask(task.id, <String, Object?>{
        'status': TaskStatus.todo.value,
        'completedAt': null,
      });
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

  /// Updates a task's fractional [newSortOrder] along with optional [extraFields].
  Future<void> reorderTask({
    required String taskId,
    required String newSortOrder,
    Map<String, Object?> extraFields = const <String, Object?>{},
  }) {
    return patchTask(taskId, <String, Object?>{
      ...extraFields,
      'sortOrder': newSortOrder,
    });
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
