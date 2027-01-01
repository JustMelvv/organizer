import 'package:drift/drift.dart';

import '../../core/hlc/hlc_clock.dart';
import '../db/app_database.dart';
import 'sync_event.dart';

class MergeResult {
  final int appliedCount;
  final int skippedDuplicates;
  final int ignoredUnknownModules;
  final HlcTimestamp? maxObservedHlc;

  const MergeResult({
    required this.appliedCount,
    required this.skippedDuplicates,
    required this.ignoredUnknownModules,
    required this.maxObservedHlc,
  });
}

/// Applies [SyncEvent]s to Drift SQLite inside a single transaction using
/// deterministic Field-Level Last-Write-Wins (HLC) resolution.
class FieldLwwMergeEngine {
  final AppDatabase db;
  final String Function()? fallbackDeviceId;

  const FieldLwwMergeEngine(this.db, {this.fallbackDeviceId});

  static const Set<String> _knownEntityTypes = <String>{
    SyncEntityType.area,
    SyncEntityType.tag,
    SyncEntityType.entityLink,
    SyncEntityType.appSettings,
    SyncEntityType.project,
    SyncEntityType.section,
    SyncEntityType.projectMember,
    SyncEntityType.activityLog,
    SyncEntityType.task,
    SyncEntityType.subtask,
    SyncEntityType.taskTag,
    SyncEntityType.savedFilter,
    SyncEntityType.habit,
    SyncEntityType.habitLog,
    SyncEntityType.goal,
    SyncEntityType.review,
    SyncEntityType.healthDailyLog,
  };

  Future<MergeResult> applyEvents(
    List<SyncEvent> events, {
    HlcClock? clock,
  }) async {
    if (events.isEmpty) {
      return const MergeResult(
        appliedCount: 0,
        skippedDuplicates: 0,
        ignoredUnknownModules: 0,
        maxObservedHlc: null,
      );
    }

    var appliedCount = 0;
    var skippedDuplicates = 0;
    var ignoredUnknown = 0;
    HlcTimestamp? maxObserved;

    await db.transaction(() async {
      // Pre-load already applied event IDs in chunks to avoid N+1 SELECTs.
      final alreadyAppliedIds = <String>{};
      final uniqueIds = events.map((e) => e.id).toSet().toList();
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

      // Cache per-entity field clocks within this transaction.
      final clockCache = <String, Map<String, HlcTimestamp>>{};
      final pendingFieldClocks = <String, FieldClocksCompanion>{};
      final pendingApplied = <AppliedEventsCompanion>[];

      for (final event in events) {
        if (!alreadyAppliedIds.add(event.id)) {
          skippedDuplicates++;
          continue;
        }

        final incomingTs = HlcTimestamp.tryParse(event.hlc);
        if (incomingTs == null) {
          ignoredUnknown++;
          continue;
        }
        if (maxObserved == null || incomingTs > maxObserved!) {
          maxObserved = incomingTs;
        }
        if (clock != null && event.deviceId != clock.deviceId) {
          clock.receive(incomingTs);
        }

        if (!_knownEntityTypes.contains(event.entityType)) {
          pendingApplied.add(
            AppliedEventsCompanion.insert(
              eventId: event.id,
              appliedAt: incomingTs.epochMs,
            ),
          );
          ignoredUnknown++;
          continue;
        }

        final normalizedFields = <String, Object?>{...event.fields};
        if (event.op == SyncOp.delete &&
            !normalizedFields.containsKey('deletedAt')) {
          normalizedFields['deletedAt'] = incomingTs.epochMs;
        }

        final entityKey = '${event.entityType}|${event.entityId}';
        var clockByField = clockCache[entityKey];
        if (clockByField == null) {
          final existingClocks = await (db.select(db.fieldClocks)
                ..where(
                  (fc) =>
                      fc.entityType.equals(event.entityType) &
                      fc.entityId.equals(event.entityId),
                ))
              .get();
          clockByField = <String, HlcTimestamp>{
            for (final fc in existingClocks)
              fc.fieldName: ?HlcTimestamp.tryParse(fc.hlc),
          };
          clockCache[entityKey] = clockByField;
        }

        final winningFields = <String, Object?>{};
        for (final entry in normalizedFields.entries) {
          if (event.entityType == SyncEntityType.appSettings &&
              !_syncedSettingsFields.contains(entry.key)) {
            continue;
          }
          final stored = clockByField[entry.key];
          if (stored == null || incomingTs > stored) {
            winningFields[entry.key] = entry.value;
          }
        }

        if (winningFields.isNotEmpty) {
          await _applyEntityFields(
            entityType: event.entityType,
            entityId: event.entityId,
            fields: winningFields,
            epochMs: incomingTs.epochMs,
          );

          for (final fieldName in winningFields.keys) {
            clockByField[fieldName] = incomingTs;
            pendingFieldClocks['$entityKey|$fieldName'] =
                FieldClocksCompanion.insert(
              entityType: event.entityType,
              entityId: event.entityId,
              fieldName: fieldName,
              hlc: event.hlc,
            );
          }
        }

        pendingApplied.add(
          AppliedEventsCompanion.insert(
            eventId: event.id,
            appliedAt: incomingTs.epochMs,
          ),
        );
        appliedCount++;
      }

      if (pendingFieldClocks.isNotEmpty || pendingApplied.isNotEmpty) {
        await db.batch((b) {
          if (pendingFieldClocks.isNotEmpty) {
            b.insertAllOnConflictUpdate(
              db.fieldClocks,
              pendingFieldClocks.values.toList(),
            );
          }
          if (pendingApplied.isNotEmpty) {
            b.insertAll(
              db.appliedEvents,
              pendingApplied,
              mode: InsertMode.insertOrIgnore,
            );
          }
        });
      }
    });

    return MergeResult(
      appliedCount: appliedCount,
      skippedDuplicates: skippedDuplicates,
      ignoredUnknownModules: ignoredUnknown,
      maxObservedHlc: maxObserved,
    );
  }

  static const Set<String> _syncedSettingsFields = <String>{
    'autoUrgentDays',
    'habitAtRiskHour',
    'dailyHabitsReminderEnabled',
    'dailyHabitsReminderTime',
    'defaultTaskRemindersJson',
    'accentColorToken',
    'updatedAt',
  };

  Future<void> _applyEntityFields({
    required String entityType,
    required String entityId,
    required Map<String, Object?> fields,
    required int epochMs,
  }) async {
    switch (entityType) {
      case SyncEntityType.area:
        await _applyArea(entityId, fields, epochMs);
      case SyncEntityType.tag:
        await _applyTag(entityId, fields, epochMs);
      case SyncEntityType.entityLink:
        await _applyEntityLink(entityId, fields, epochMs);
      case SyncEntityType.appSettings:
        await _applyAppSettings(fields, epochMs);
      case SyncEntityType.project:
        await _applyProject(entityId, fields, epochMs);
      case SyncEntityType.section:
        await _applySection(entityId, fields, epochMs);
      case SyncEntityType.projectMember:
        await _applyProjectMember(entityId, fields, epochMs);
      case SyncEntityType.activityLog:
        await _applyActivityLog(entityId, fields, epochMs);
      case SyncEntityType.task:
        await _applyTask(entityId, fields, epochMs);
      case SyncEntityType.subtask:
        await _applySubtask(entityId, fields, epochMs);
      case SyncEntityType.taskTag:
        await _applyTaskTag(entityId, fields);
      case SyncEntityType.savedFilter:
        await _applySavedFilter(entityId, fields);
      case SyncEntityType.habit:
        await _applyHabit(entityId, fields, epochMs);
      case SyncEntityType.habitLog:
        await _applyHabitLog(entityId, fields, epochMs);
      case SyncEntityType.goal:
        await _applyGoal(entityId, fields, epochMs);
      case SyncEntityType.review:
        await _applyReview(entityId, fields, epochMs);
      case SyncEntityType.healthDailyLog:
        await _applyHealthDailyLog(entityId, fields, epochMs);
    }
  }

  Future<void> _applyArea(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.areas)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = AreasCompanion(
      id: Value(id),
      name: _str(f, 'name', fallback: existing == null ? '' : null),
      icon: _str(f, 'icon'),
      colorToken: _str(f, 'colorToken'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      isArchived: _bool(f, 'isArchived'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.areas).insert(companion);
    } else {
      await (db.update(db.areas)..where((t) => t.id.equals(id))).write(companion);
    }
  }

  Future<void> _applyTag(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.tags)..where((t) => t.id.equals(id)))
        .getSingleOrNull();

    String? resolvedName;
    if (f.containsKey('name') && f['name'] is String) {
      resolvedName = await _resolveUniqueTagName(id, f['name'] as String);
    } else if (existing == null) {
      resolvedName = await _resolveUniqueTagName(id, 'tag-$id');
    }

    final companion = TagsCompanion(
      id: Value(id),
      name: resolvedName != null ? Value(resolvedName) : const Value.absent(),
      colorToken: _str(f, 'colorToken'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.tags).insert(companion);
    } else {
      await (db.update(db.tags)..where((t) => t.id.equals(id))).write(companion);
    }
  }

  Future<String> _resolveUniqueTagName(String id, String desired) async {
    final collision = await (db.select(db.tags)
          ..where((t) => t.name.equals(desired) & t.id.isNotValue(id)))
        .getSingleOrNull();
    if (collision == null) return desired;

    if (collision.deletedAt != null) {
      final archivedName = '__deleted_${collision.id}_$desired';
      await (db.update(db.tags)..where((t) => t.id.equals(collision.id)))
          .write(TagsCompanion(name: Value(archivedName)));
      return desired;
    }

    final suffix = id.length >= 4 ? id.substring(0, 4) : id;
    return '$desired ($suffix)';
  }

  Future<void> _applyEntityLink(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.entityLinks)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = EntityLinksCompanion(
      id: Value(id),
      sourceType:
          _str(f, 'sourceType', fallback: existing == null ? '' : null),
      sourceId: _str(f, 'sourceId', fallback: existing == null ? '' : null),
      targetType:
          _str(f, 'targetType', fallback: existing == null ? '' : null),
      targetId: _str(f, 'targetId', fallback: existing == null ? '' : null),
      relation: _str(f, 'relation', fallback: existing == null ? '' : null),
      weight: _double(f, 'weight'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.entityLinks).insert(companion);
    } else {
      await (db.update(db.entityLinks)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyAppSettings(Map<String, Object?> f, int epochMs) async {
    const singletonId = 'singleton';
    final existing = await (db.select(db.appSettings)
          ..where((t) => t.id.equals(singletonId)))
        .getSingleOrNull();
    final companion = AppSettingsCompanion(
      id: const Value(singletonId),
      autoUrgentDays: _int(f, 'autoUrgentDays'),
      habitAtRiskHour: _int(f, 'habitAtRiskHour'),
      dailyHabitsReminderEnabled: _bool(f, 'dailyHabitsReminderEnabled'),
      dailyHabitsReminderTime: _str(f, 'dailyHabitsReminderTime'),
      defaultTaskRemindersJson: _str(f, 'defaultTaskRemindersJson'),
      accentColorToken: _str(f, 'accentColorToken'),
      deviceId: existing == null
          ? Value(fallbackDeviceId?.call() ?? 'local-device')
          : const Value.absent(),
      updatedAt:
          _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
    );
    if (existing == null) {
      await db.into(db.appSettings).insert(companion);
    } else {
      await (db.update(db.appSettings)..where((t) => t.id.equals(singletonId)))
          .write(companion);
    }
  }

  Future<void> _applyProject(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.projects)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = ProjectsCompanion(
      id: Value(id),
      areaId: _nullableStr(f, 'areaId'),
      name: _str(f, 'name', fallback: existing == null ? '' : null),
      descriptionMd: _nullableStr(f, 'descriptionMd'),
      icon: _nullableStr(f, 'icon'),
      colorToken: _nullableStr(f, 'colorToken'),
      status: _str(f, 'status'),
      useStatusSections: _bool(f, 'useStatusSections'),
      visibleStatusesJson: _nullableStr(f, 'visibleStatusesJson'),
      filterJson: _nullableStr(f, 'filterJson'),
      isMultiwork: _bool(f, 'isMultiwork'),
      ownerMemberId: _nullableStr(f, 'ownerMemberId'),
      currentMemberId: _nullableStr(f, 'currentMemberId'),
      currentMemberNickname: _nullableStr(f, 'currentMemberNickname'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.projects).insert(companion);
    } else {
      await (db.update(db.projects)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applySection(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.sections)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = SectionsCompanion(
      id: Value(id),
      projectId: _str(f, 'projectId', fallback: existing == null ? '' : null),
      name: _str(f, 'name', fallback: existing == null ? '' : null),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.sections).insert(companion);
    } else {
      await (db.update(db.sections)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyProjectMember(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.projectMembers)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = ProjectMembersCompanion(
      id: Value(id),
      projectId: _str(f, 'projectId', fallback: existing == null ? '' : null),
      nickname: _str(f, 'nickname', fallback: existing == null ? '' : null),
      isOwner: _bool(f, 'isOwner'),
      canViewOthers: _bool(f, 'canViewOthers'),
      canCreate: _bool(f, 'canCreate'),
      canEdit: _bool(f, 'canEdit'),
      canDelete: _bool(f, 'canDelete'),
      canAssign: _bool(f, 'canAssign'),
      canManageSections: _bool(f, 'canManageSections'),
      inviteVersion: _int(f, 'inviteVersion', fallback: existing == null ? 1 : null),
      isRemoved: _bool(f, 'isRemoved'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
    );
    if (existing == null) {
      await db.into(db.projectMembers).insert(companion);
    } else {
      await (db.update(db.projectMembers)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyActivityLog(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    // Activity log entries are immutable — insert only if absent.
    final taskId = f['taskId'] is String ? f['taskId'] as String : '';
    if (taskId.isEmpty) return;
    final companion = ActivityLogsCompanion.insert(
      id: id,
      scopeProjectId: Value(
        f['scopeProjectId'] is String ? f['scopeProjectId'] as String : null,
      ),
      scopeAreaId: Value(
        f['scopeAreaId'] is String ? f['scopeAreaId'] as String : null,
      ),
      taskId: taskId,
      taskTitle: f['taskTitle'] is String ? f['taskTitle'] as String : '',
      actorMemberId: Value(
        f['actorMemberId'] is String ? f['actorMemberId'] as String : null,
      ),
      actorNickname: Value(
        f['actorNickname'] is String ? f['actorNickname'] as String : null,
      ),
      actionType:
          f['actionType'] is String ? f['actionType'] as String : 'updated',
      summaryRu: f['summaryRu'] is String ? f['summaryRu'] as String : '',
      diffJson: Value(f['diffJson'] is String ? f['diffJson'] as String : null),
      occurredAt:
          f['occurredAt'] is num ? (f['occurredAt'] as num).toInt() : epochMs,
      logicalChangeId: f['logicalChangeId'] is String &&
              (f['logicalChangeId'] as String).isNotEmpty
          ? f['logicalChangeId'] as String
          : id,
    );
    await db
        .into(db.activityLogs)
        .insert(companion, mode: InsertMode.insertOrIgnore);
  }

  Future<void> _applyTask(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.tasks)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final rawStatus = f.containsKey('status') && f['status'] is String
        ? f['status'] as String
        : null;
    final normalizedStatus = rawStatus == 'backlog' ? 'todo' : rawStatus;
    final companion = TasksCompanion(
      id: Value(id),
      title: _str(f, 'title', fallback: existing == null ? '' : null),
      descriptionMd: _nullableStr(f, 'descriptionMd'),
      areaId: _nullableStr(f, 'areaId'),
      projectId: _nullableStr(f, 'projectId'),
      sectionId: _nullableStr(f, 'sectionId'),
      status: normalizedStatus != null
          ? Value(normalizedStatus)
          : const Value.absent(),
      isImportant: _bool(f, 'isImportant'),
      isUrgent: _bool(f, 'isUrgent'),
      suppressAutoUrgent: _bool(f, 'suppressAutoUrgent'),
      isEvent: _bool(f, 'isEvent'),
      scheduledDate: _nullableStr(f, 'scheduledDate'),
      scheduledTime: _nullableStr(f, 'scheduledTime'),
      deadline: _nullableStr(f, 'deadline'),
      recurrenceJson: _nullableStr(f, 'recurrenceJson'),
      reminderOffsetsJson: _nullableStr(f, 'reminderOffsetsJson'),
      linkedHabitId: _nullableStr(f, 'linkedHabitId'),
      assigneeMemberId: _nullableStr(f, 'assigneeMemberId'),
      creatorMemberId: _nullableStr(f, 'creatorMemberId'),
      completedByMemberId: _nullableStr(f, 'completedByMemberId'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      completedAt: _nullableInt(f, 'completedAt'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.tasks).insert(companion);
    } else {
      await (db.update(db.tasks)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applySubtask(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.subtasks)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = SubtasksCompanion(
      id: Value(id),
      taskId: _str(f, 'taskId', fallback: existing == null ? '' : null),
      title: _str(f, 'title', fallback: existing == null ? '' : null),
      isDone: _bool(f, 'isDone'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.subtasks).insert(companion);
    } else {
      await (db.update(db.subtasks)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyTaskTag(String entityId, Map<String, Object?> f) async {
    final sep = entityId.indexOf(':');
    final taskId = (f['taskId'] as String?) ??
        (sep >= 0 ? entityId.substring(0, sep) : '');
    final tagId = (f['tagId'] as String?) ??
        (sep >= 0 ? entityId.substring(sep + 1) : '');
    if (taskId.isEmpty || tagId.isEmpty) return;

    final existing = await (db.select(db.taskTags)
          ..where((t) => t.taskId.equals(taskId) & t.tagId.equals(tagId)))
        .getSingleOrNull();
    final companion = TaskTagsCompanion(
      taskId: Value(taskId),
      tagId: Value(tagId),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.taskTags).insert(companion);
    } else {
      await (db.update(db.taskTags)
            ..where((t) => t.taskId.equals(taskId) & t.tagId.equals(tagId)))
          .write(companion);
    }
  }

  Future<void> _applySavedFilter(String id, Map<String, Object?> f) async {
    final existing = await (db.select(db.savedFilters)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = SavedFiltersCompanion(
      id: Value(id),
      name: _str(f, 'name', fallback: existing == null ? '' : null),
      filterConfigJson: _str(
        f,
        'filterConfigJson',
        fallback: existing == null ? '{}' : null,
      ),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.savedFilters).insert(companion);
    } else {
      await (db.update(db.savedFilters)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyHabit(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.habits)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = HabitsCompanion(
      id: Value(id),
      name: _str(f, 'name', fallback: existing == null ? '' : null),
      icon: _str(f, 'icon'),
      colorToken: _str(f, 'colorToken'),
      areaId: _nullableStr(f, 'areaId'),
      habitType: _str(f, 'habitType'),
      scheduleType: _str(f, 'scheduleType'),
      targetPerWeek: _nullableInt(f, 'targetPerWeek'),
      weekdaysMask: _nullableInt(f, 'weekdaysMask'),
      intervalDays: _nullableInt(f, 'intervalDays'),
      anchorDate:
          _str(f, 'anchorDate', fallback: existing == null ? '1970-01-01' : null),
      timeOfDay: _str(f, 'timeOfDay'),
      targetValue: _nullableDouble(f, 'targetValue'),
      stepValue: _nullableDouble(f, 'stepValue'),
      unit: _nullableStr(f, 'unit'),
      reminderTime: _nullableStr(f, 'reminderTime'),
      reminderWeekdaysMask: _nullableInt(f, 'reminderWeekdaysMask'),
      reminderDate: _nullableStr(f, 'reminderDate'),
      courseStartDate: _nullableStr(f, 'courseStartDate'),
      courseDurationDays: _nullableInt(f, 'courseDurationDays'),
      description: _nullableStr(f, 'description'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      isArchived: _bool(f, 'isArchived'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.habits).insert(companion);
    } else {
      await (db.update(db.habits)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyHabitLog(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.habitLogs)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final sep = id.lastIndexOf(':');
    final inferredHabitId = sep > 0 ? id.substring(0, sep) : '';
    final inferredDateKey = sep > 0 ? id.substring(sep + 1) : '';

    final companion = HabitLogsCompanion(
      id: Value(id),
      habitId: _str(
        f,
        'habitId',
        fallback: existing == null ? inferredHabitId : null,
      ),
      dateKey: _str(
        f,
        'dateKey',
        fallback: existing == null ? inferredDateKey : null,
      ),
      status: _str(
        f,
        'status',
        fallback: existing == null ? 'completed' : null,
      ),
      value: _double(f, 'value'),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.habitLogs).insert(companion);
    } else {
      await (db.update(db.habitLogs)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyGoal(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.goals)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final companion = GoalsCompanion(
      id: Value(id),
      title: _str(f, 'title', fallback: existing == null ? '' : null),
      descriptionMd: _nullableStr(f, 'descriptionMd'),
      areaId: _nullableStr(f, 'areaId'),
      horizon: _str(f, 'horizon'),
      periodKey: _str(f, 'periodKey', fallback: existing == null ? '' : null),
      startDate: _nullableStr(f, 'startDate'),
      targetDate: _nullableStr(f, 'targetDate'),
      status: _str(f, 'status'),
      progressMode: _str(f, 'progressMode'),
      targetValue: _double(f, 'targetValue'),
      currentValue: _double(f, 'currentValue'),
      unit: _nullableStr(f, 'unit'),
      colorToken: _str(f, 'colorToken'),
      sortOrder: _str(f, 'sortOrder', fallback: existing == null ? 'V' : null),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.goals).insert(companion);
    } else {
      await (db.update(db.goals)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyReview(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final existing = await (db.select(db.reviews)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final sep = id.indexOf(':');
    final inferredType = sep > 0 ? id.substring(0, sep) : 'weekly';
    final inferredKey = sep > 0 ? id.substring(sep + 1) : id;

    final companion = ReviewsCompanion(
      id: Value(id),
      reviewType: _str(
        f,
        'reviewType',
        fallback: existing == null ? inferredType : null,
      ),
      periodKey: _str(
        f,
        'periodKey',
        fallback: existing == null ? inferredKey : null,
      ),
      periodStart: _str(
        f,
        'periodStart',
        fallback: existing == null ? '1970-01-01' : null,
      ),
      periodEnd: _str(
        f,
        'periodEnd',
        fallback: existing == null ? '1970-01-07' : null,
      ),
      winsMd: _str(f, 'winsMd'),
      challengesMd: _str(f, 'challengesMd'),
      lessonsMd: _str(f, 'lessonsMd'),
      nextFocusMd: _str(f, 'nextFocusMd'),
      rating: _nullableInt(f, 'rating'),
      status: _str(f, 'status'),
      completedAt: _nullableInt(f, 'completedAt'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.reviews).insert(companion);
    } else {
      await (db.update(db.reviews)..where((t) => t.id.equals(id)))
          .write(companion);
    }
  }

  Future<void> _applyHealthDailyLog(
    String id,
    Map<String, Object?> f,
    int epochMs,
  ) async {
    final resolvedDateKey =
        (f['dateKey'] is String && (f['dateKey'] as String).isNotEmpty)
            ? f['dateKey'] as String
            : id;
    final existing = await (db.select(db.healthDailyLogs)
          ..where((t) => t.dateKey.equals(resolvedDateKey)))
        .getSingleOrNull();

    final companion = HealthDailyLogsCompanion(
      dateKey: Value(resolvedDateKey),
      sleepHours: _nullableDouble(f, 'sleepHours'),
      sleepQuality: _nullableInt(f, 'sleepQuality'),
      mood: _nullableInt(f, 'mood'),
      energy: _nullableInt(f, 'energy'),
      weightKg: _nullableDouble(f, 'weightKg'),
      workoutFlag: _bool(f, 'workoutFlag'),
      workoutType: _nullableStr(f, 'workoutType'),
      notesMd: _nullableStr(f, 'notesMd'),
      createdAt: _int(f, 'createdAt', fallback: existing == null ? epochMs : null),
      updatedAt: _int(f, 'updatedAt', fallback: existing == null ? epochMs : null),
      deletedAt: _nullableInt(f, 'deletedAt'),
    );
    if (existing == null) {
      await db.into(db.healthDailyLogs).insert(companion);
    } else {
      await (db.update(db.healthDailyLogs)
            ..where((t) => t.dateKey.equals(resolvedDateKey)))
          .write(companion);
    }
  }

  Value<String> _str(
    Map<String, Object?> f,
    String key, {
    String? fallback,
  }) {
    if (f.containsKey(key) && f[key] is String) {
      return Value(f[key] as String);
    }
    return fallback != null ? Value(fallback) : const Value.absent();
  }

  Value<String?> _nullableStr(Map<String, Object?> f, String key) {
    if (!f.containsKey(key)) return const Value.absent();
    final val = f[key];
    return Value(val is String ? val : null);
  }

  Value<bool> _bool(Map<String, Object?> f, String key) {
    if (!f.containsKey(key)) return const Value.absent();
    final val = f[key];
    if (val is bool) return Value(val);
    if (val is num) return Value(val != 0);
    return const Value.absent();
  }

  Value<int> _int(Map<String, Object?> f, String key, {int? fallback}) {
    if (f.containsKey(key) && f[key] is num) {
      return Value((f[key] as num).toInt());
    }
    return fallback != null ? Value(fallback) : const Value.absent();
  }

  Value<int?> _nullableInt(Map<String, Object?> f, String key) {
    if (!f.containsKey(key)) return const Value.absent();
    final val = f[key];
    return Value(val is num ? val.toInt() : null);
  }

  Value<double> _double(Map<String, Object?> f, String key) {
    if (f.containsKey(key) && f[key] is num) {
      return Value((f[key] as num).toDouble());
    }
    return const Value.absent();
  }

  Value<double?> _nullableDouble(Map<String, Object?> f, String key) {
    if (!f.containsKey(key)) return const Value.absent();
    final val = f[key];
    return Value(val is num ? val.toDouble() : null);
  }
}
