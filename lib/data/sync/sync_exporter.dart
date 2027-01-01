import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../core/date/local_date.dart';
import '../../core/hlc/hlc_clock.dart';
import '../../core/utils/uuid_v7.dart';
import '../../features/goals/domain/goal_models.dart';
import '../db/app_database.dart';
import 'event_log_writer.dart';
import 'sync_event.dart';

/// Summary of restored records from a JSON backup file.
class BackupImportResult {
  final int tasks;
  final int habits;
  final int goals;
  final int totalRows;

  const BackupImportResult({
    required this.tasks,
    required this.habits,
    required this.goals,
    required this.totalRows,
  });
}

/// Handles initial export of local-only entities into Syncthing JSONL logs
/// as well as user-facing JSON and Markdown backups (`exports/`).
class SyncExporter {
  final AppDatabase db;
  final EventLogWriter writer;

  const SyncExporter({
    required this.db,
    this.writer = const EventLogWriter(),
  });

  /// Exports local records to `events/<ownDeviceId>/`.
  ///
  /// When [onlyMissingFromOwnLog] is `true`, scans existing logs under
  /// `events/<ownDeviceId>/` and exports only entities that were created or
  /// modified on [ownDeviceId] after their last logged HLC (recovering any
  /// local mutations missed by the spool, e.g. from background isolates).
  ///
  /// When [forceFreshHlc] is `true` (e.g. after backup import), generates a new
  /// `clock.now()` HLC per entity and updates `field_clocks` so imported data
  /// propagates cleanly to peers.
  Future<int> exportLocalDatabaseToLog(
    Directory syncDir, {
    required String ownDeviceId,
    required HlcClock clock,
    bool onlyMissingFromOwnLog = false,
    bool forceFreshHlc = false,
  }) async {
    final loggedMaxHlc = <String, HlcTimestamp>{};
    if (onlyMissingFromOwnLog) {
      final ownEventsDir = Directory(p.join(syncDir.path, 'events', ownDeviceId));
      if (await ownEventsDir.exists()) {
        await for (final entity in ownEventsDir.list(followLinks: false)) {
          if (entity is! File || !entity.path.toLowerCase().endsWith('.jsonl')) {
            continue;
          }
          try {
            final raw = await entity.readAsString();
            for (final line in const LineSplitter().convert(raw)) {
              final ev = SyncEvent.tryFromJsonLine(line);
              if (ev == null) continue;
              final ts = HlcTimestamp.tryParse(ev.hlc);
              if (ts == null) continue;
              final key = '${ev.entityType}|${ev.entityId}';
              final prev = loggedMaxHlc[key];
              if (prev == null || ts > prev) {
                loggedMaxHlc[key] = ts;
              }
            }
          } catch (_) {}
        }
      }
    }

    final clocks = await db.select(db.fieldClocks).get();
    final maxHlcByEntity = <String, HlcTimestamp>{};
    for (final fc in clocks) {
      final ts = HlcTimestamp.tryParse(fc.hlc);
      if (ts == null) continue;
      final key = '${fc.entityType}|${fc.entityId}';
      final prev = maxHlcByEntity[key];
      if (prev == null || ts > prev) {
        maxHlcByEntity[key] = ts;
      }
    }

    bool shouldExport(String type, String id) {
      if (!onlyMissingFromOwnLog) return true;
      final key = '$type|$id';
      final dbTs = maxHlcByEntity[key];
      final loggedTs = loggedMaxHlc[key];
      if (loggedTs == null) {
        return dbTs == null || dbTs.deviceId == ownDeviceId;
      }
      return dbTs != null && dbTs.deviceId == ownDeviceId && dbTs > loggedTs;
    }

    final events = <SyncEvent>[];
    String hlcFor(String type, String id) {
      if (forceFreshHlc) {
        return clock.now().toString();
      }
      return (maxHlcByEntity['$type|$id'] ?? clock.now()).toString();
    }

    void maybeAdd({
      required String module,
      required String entityType,
      required String entityId,
      required Map<String, Object?> fields,
    }) {
      if (!shouldExport(entityType, entityId)) return;
      events.add(SyncEvent(
        id: UuidV7.generate(),
        hlc: hlcFor(entityType, entityId),
        deviceId: ownDeviceId,
        module: module,
        entityType: entityType,
        entityId: entityId,
        op: SyncOp.upsert,
        fields: fields,
      ));
    }

    for (final a in await db.select(db.areas).get()) {
      maybeAdd(
        module: SyncModule.core,
        entityType: SyncEntityType.area,
        entityId: a.id,
        fields: _areaFields(a),
      );
    }
    for (final t in await db.select(db.tags).get()) {
      maybeAdd(
        module: SyncModule.core,
        entityType: SyncEntityType.tag,
        entityId: t.id,
        fields: _tagFields(t),
      );
    }
    for (final l in await db.select(db.entityLinks).get()) {
      maybeAdd(
        module: SyncModule.core,
        entityType: SyncEntityType.entityLink,
        entityId: l.id,
        fields: _entityLinkFields(l),
      );
    }
    final settings = await (db.select(db.appSettings)
          ..where((s) => s.id.equals('singleton')))
        .getSingleOrNull();
    if (settings != null) {
      maybeAdd(
        module: SyncModule.core,
        entityType: SyncEntityType.appSettings,
        entityId: 'singleton',
        fields: <String, Object?>{
          'autoUrgentDays': settings.autoUrgentDays,
          'habitAtRiskHour': settings.habitAtRiskHour,
          'dailyHabitsReminderEnabled': settings.dailyHabitsReminderEnabled,
          'dailyHabitsReminderTime': settings.dailyHabitsReminderTime,
          'defaultTaskRemindersJson': settings.defaultTaskRemindersJson,
          'accentColorToken': settings.accentColorToken,
          'updatedAt': settings.updatedAt,
        },
      );
    }
    for (final proj in await db.select(db.projects).get()) {
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.project,
        entityId: proj.id,
        fields: _projectFields(proj),
      );
    }
    for (final sec in await db.select(db.sections).get()) {
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.section,
        entityId: sec.id,
        fields: _sectionFields(sec),
      );
    }
    for (final task in await db.select(db.tasks).get()) {
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.task,
        entityId: task.id,
        fields: _taskFields(task),
      );
    }
    for (final sub in await db.select(db.subtasks).get()) {
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.subtask,
        entityId: sub.id,
        fields: _subtaskFields(sub),
      );
    }
    for (final tt in await db.select(db.taskTags).get()) {
      final entityId = '${tt.taskId}:${tt.tagId}';
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.taskTag,
        entityId: entityId,
        fields: <String, Object?>{
          'taskId': tt.taskId,
          'tagId': tt.tagId,
          'deletedAt': tt.deletedAt,
        },
      );
    }
    for (final sf in await db.select(db.savedFilters).get()) {
      maybeAdd(
        module: SyncModule.tasks,
        entityType: SyncEntityType.savedFilter,
        entityId: sf.id,
        fields: <String, Object?>{
          'name': sf.name,
          'filterConfigJson': sf.filterConfigJson,
          'sortOrder': sf.sortOrder,
          'deletedAt': sf.deletedAt,
        },
      );
    }
    for (final h in await db.select(db.habits).get()) {
      maybeAdd(
        module: SyncModule.habits,
        entityType: SyncEntityType.habit,
        entityId: h.id,
        fields: _habitFields(h),
      );
    }
    for (final log in await db.select(db.habitLogs).get()) {
      maybeAdd(
        module: SyncModule.habits,
        entityType: SyncEntityType.habitLog,
        entityId: log.id,
        fields: _habitLogFields(log),
      );
    }
    for (final g in await db.select(db.goals).get()) {
      maybeAdd(
        module: SyncModule.goals,
        entityType: SyncEntityType.goal,
        entityId: g.id,
        fields: _goalFields(g),
      );
    }
    for (final r in await db.select(db.reviews).get()) {
      maybeAdd(
        module: SyncModule.goals,
        entityType: SyncEntityType.review,
        entityId: r.id,
        fields: _reviewFields(r),
      );
    }
    for (final hl in await db.select(db.healthDailyLogs).get()) {
      maybeAdd(
        module: SyncModule.health,
        entityType: SyncEntityType.healthDailyLog,
        entityId: hl.dateKey,
        fields: _healthDailyLogFields(hl),
      );
    }

    if (events.isEmpty) return 0;

    await writer.appendEventsBatch(syncDir, events);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      await db.batch((b) {
        b.insertAll(
          db.appliedEvents,
          <AppliedEventsCompanion>[
            for (final e in events)
              AppliedEventsCompanion.insert(eventId: e.id, appliedAt: nowMs),
          ],
          mode: InsertMode.insertOrIgnore,
        );
        if (forceFreshHlc) {
          final clockRows = <FieldClocksCompanion>[];
          for (final e in events) {
            for (final fieldName in e.fields.keys) {
              clockRows.add(
                FieldClocksCompanion.insert(
                  entityType: e.entityType,
                  entityId: e.entityId,
                  fieldName: fieldName,
                  hlc: e.hlc,
                ),
              );
            }
          }
          if (clockRows.isNotEmpty) {
            b.insertAllOnConflictUpdate(db.fieldClocks, clockRows);
          }
        }
      });
    });
    return events.length;
  }

  /// Builds a complete JSON-serializable snapshot of all 14 domain tables.
  Future<Map<String, Object?>> buildBackupPayload() async {
    return <String, Object?>{
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'areas': (await db.select(db.areas).get())
          .map((a) => <String, Object?>{'id': a.id, ..._areaFields(a)})
          .toList(),
      'tags': (await db.select(db.tags).get())
          .map((t) => <String, Object?>{'id': t.id, ..._tagFields(t)})
          .toList(),
      'projects': (await db.select(db.projects).get())
          .map((pr) => <String, Object?>{'id': pr.id, ..._projectFields(pr)})
          .toList(),
      'sections': (await db.select(db.sections).get())
          .map((s) => <String, Object?>{'id': s.id, ..._sectionFields(s)})
          .toList(),
      'tasks': (await db.select(db.tasks).get())
          .map((t) => <String, Object?>{'id': t.id, ..._taskFields(t)})
          .toList(),
      'subtasks': (await db.select(db.subtasks).get())
          .map((s) => <String, Object?>{'id': s.id, ..._subtaskFields(s)})
          .toList(),
      'taskTags': (await db.select(db.taskTags).get())
          .map((tt) => <String, Object?>{
                'taskId': tt.taskId,
                'tagId': tt.tagId,
                'deletedAt': tt.deletedAt,
              })
          .toList(),
      'habits': (await db.select(db.habits).get())
          .map((h) => <String, Object?>{'id': h.id, ..._habitFields(h)})
          .toList(),
      'habitLogs': (await db.select(db.habitLogs).get())
          .map((l) => <String, Object?>{'id': l.id, ..._habitLogFields(l)})
          .toList(),
      'goals': (await db.select(db.goals).get())
          .map((g) => <String, Object?>{'id': g.id, ..._goalFields(g)})
          .toList(),
      'reviews': (await db.select(db.reviews).get())
          .map((r) => <String, Object?>{'id': r.id, ..._reviewFields(r)})
          .toList(),
      'healthDailyLogs': (await db.select(db.healthDailyLogs).get())
          .map((hl) => <String, Object?>{..._healthDailyLogFields(hl)})
          .toList(),
      'entityLinks': (await db.select(db.entityLinks).get())
          .map((l) => <String, Object?>{'id': l.id, ..._entityLinkFields(l)})
          .toList(),
      'savedFilters': (await db.select(db.savedFilters).get())
          .map((sf) => <String, Object?>{
                'id': sf.id,
                'name': sf.name,
                'filterConfigJson': sf.filterConfigJson,
                'sortOrder': sf.sortOrder,
                'deletedAt': sf.deletedAt,
              })
          .toList(),
    };
  }

  /// Writes a complete readable JSON dump of all domain tables into [targetDir].
  Future<File> exportBackupJson(Directory targetDir) async {
    await targetDir.create(recursive: true);
    final stamp = _fileTimestamp();
    final file = File(p.join(targetDir.path, 'personal_os_backup_$stamp.json'));
    final payload = await buildBackupPayload();

    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
    return file;
  }

  /// Imports all domain tables from a decoded JSON backup payload inside a transaction.
  Future<BackupImportResult> importBackupMap(Map<String, dynamic> data) async {
    const tableKeys = <String>[
      'areas',
      'tags',
      'projects',
      'sections',
      'tasks',
      'subtasks',
      'taskTags',
      'habits',
      'habitLogs',
      'goals',
      'reviews',
      'healthDailyLogs',
      'entityLinks',
      'savedFilters',
    ];
    final hasKnownTable = tableKeys.any((k) => data[k] is List);
    if (!hasKnownTable) {
      throw const FormatException(
        'Файл не содержит таблицы резервной копии Organizer.',
      );
    }

    List<Map<String, dynamic>> rowsOf(String key) {
      final raw = data[key];
      if (raw is! List) return const <Map<String, dynamic>>[];
      return raw.whereType<Map<String, dynamic>>().toList();
    }

    final areasRows = rowsOf('areas');
    final tagsRows = rowsOf('tags');
    final projectsRows = rowsOf('projects');
    final sectionsRows = rowsOf('sections');
    final tasksRows = rowsOf('tasks');
    final subtasksRows = rowsOf('subtasks');
    final taskTagsRows = rowsOf('taskTags');
    final habitsRows = rowsOf('habits');
    final habitLogsRows = rowsOf('habitLogs');
    final goalsRows = rowsOf('goals');
    final reviewsRows = rowsOf('reviews');
    final healthRows = rowsOf('healthDailyLogs');
    final linksRows = rowsOf('entityLinks');
    final filtersRows = rowsOf('savedFilters');

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var totalRows = 0;

    await db.transaction(() async {
      for (final m in areasRows) {
        final id = _reqStr(m, 'id');
        final name = _optStr(m, 'name') ?? '';
        if (id == null || name.isEmpty) continue;
        await db.into(db.areas).insert(
              AreasCompanion.insert(
                id: id,
                name: name,
                icon: Value(_optStr(m, 'icon') ?? 'folder'),
                colorToken: Value(_optStr(m, 'colorToken') ?? 'slate'),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                isArchived: Value(_bool(m, 'isArchived') ?? false),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in tagsRows) {
        final id = _reqStr(m, 'id');
        final name = _optStr(m, 'name');
        if (id == null || name == null || name.isEmpty) continue;
        await db.into(db.tags).insert(
              TagsCompanion.insert(
                id: id,
                name: name,
                colorToken: Value(_optStr(m, 'colorToken') ?? 'slate'),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in projectsRows) {
        final id = _reqStr(m, 'id');
        final name = _optStr(m, 'name');
        if (id == null || name == null || name.isEmpty) continue;
        await db.into(db.projects).insert(
              ProjectsCompanion.insert(
                id: id,
                areaId: Value(_optStr(m, 'areaId')),
                name: name,
                descriptionMd: Value(_optStr(m, 'descriptionMd')),
                icon: Value(_optStr(m, 'icon')),
                colorToken: Value(_optStr(m, 'colorToken')),
                status: Value(_optStr(m, 'status') ?? 'active'),
                useStatusSections:
                    Value(_bool(m, 'useStatusSections') ?? false),
                visibleStatusesJson: Value(_optStr(m, 'visibleStatusesJson')),
                filterJson: Value(_optStr(m, 'filterJson')),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in sectionsRows) {
        final id = _reqStr(m, 'id');
        final projectId = _optStr(m, 'projectId');
        final name = _optStr(m, 'name');
        if (id == null || projectId == null || name == null) continue;
        await db.into(db.sections).insert(
              SectionsCompanion.insert(
                id: id,
                projectId: projectId,
                name: name,
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                createdAt: _int(m, 'createdAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in tasksRows) {
        final id = _reqStr(m, 'id');
        final title = _optStr(m, 'title');
        if (id == null || title == null) continue;
        await db.into(db.tasks).insert(
              TasksCompanion.insert(
                id: id,
                title: title,
                descriptionMd: Value(_optStr(m, 'descriptionMd')),
                areaId: Value(_optStr(m, 'areaId')),
                projectId: Value(_optStr(m, 'projectId')),
                sectionId: Value(_optStr(m, 'sectionId')),
                status: Value(_optStr(m, 'status') ?? 'todo'),
                isImportant: Value(_bool(m, 'isImportant') ?? false),
                isUrgent: Value(_bool(m, 'isUrgent') ?? false),
                suppressAutoUrgent:
                    Value(_bool(m, 'suppressAutoUrgent') ?? false),
                isEvent: Value(_bool(m, 'isEvent') ?? false),
                scheduledDate: Value(_optStr(m, 'scheduledDate')),
                scheduledTime: Value(_optStr(m, 'scheduledTime')),
                deadline: Value(_optStr(m, 'deadline')),
                recurrenceJson: Value(_optStr(m, 'recurrenceJson')),
                reminderOffsetsJson: Value(_optStr(m, 'reminderOffsetsJson')),
                linkedHabitId: Value(_optStr(m, 'linkedHabitId')),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                completedAt: Value(_int(m, 'completedAt')),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in subtasksRows) {
        final id = _reqStr(m, 'id');
        final taskId = _optStr(m, 'taskId');
        final title = _optStr(m, 'title');
        if (id == null || taskId == null || title == null) continue;
        await db.into(db.subtasks).insert(
              SubtasksCompanion.insert(
                id: id,
                taskId: taskId,
                title: title,
                isDone: Value(_bool(m, 'isDone') ?? false),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                createdAt: _int(m, 'createdAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in taskTagsRows) {
        final taskId = _reqStr(m, 'taskId');
        final tagId = _reqStr(m, 'tagId');
        if (taskId == null || tagId == null) continue;
        await db.into(db.taskTags).insert(
              TaskTagsCompanion.insert(
                taskId: taskId,
                tagId: tagId,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in habitsRows) {
        final id = _reqStr(m, 'id');
        final name = _optStr(m, 'name');
        if (id == null || name == null) continue;
        await db.into(db.habits).insert(
              HabitsCompanion.insert(
                id: id,
                name: name,
                icon: Value(_optStr(m, 'icon') ?? 'check_circle'),
                colorToken: Value(_optStr(m, 'colorToken') ?? 'sage'),
                areaId: Value(_optStr(m, 'areaId')),
                habitType: Value(_optStr(m, 'habitType') ?? 'binary'),
                scheduleType: Value(_optStr(m, 'scheduleType') ?? 'daily'),
                targetPerWeek: Value(_int(m, 'targetPerWeek')),
                weekdaysMask: Value(_int(m, 'weekdaysMask')),
                intervalDays: Value(_int(m, 'intervalDays')),
                anchorDate:
                    _optStr(m, 'anchorDate') ?? LocalDate.today().toIsoString(),
                timeOfDay: Value(_optStr(m, 'timeOfDay') ?? 'anytime'),
                targetValue: Value(_dbl(m, 'targetValue')),
                stepValue: Value(_dbl(m, 'stepValue')),
                unit: Value(_optStr(m, 'unit')),
                reminderTime: Value(_optStr(m, 'reminderTime')),
                reminderWeekdaysMask: Value(_int(m, 'reminderWeekdaysMask')),
                reminderDate: Value(_optStr(m, 'reminderDate')),
                courseStartDate: Value(_optStr(m, 'courseStartDate')),
                courseDurationDays: Value(_int(m, 'courseDurationDays')),
                description: Value(_optStr(m, 'description')),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                isArchived: Value(_bool(m, 'isArchived') ?? false),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in habitLogsRows) {
        final id = _reqStr(m, 'id');
        final habitId = _optStr(m, 'habitId');
        final dateKey = _optStr(m, 'dateKey');
        final status = _optStr(m, 'status');
        if (id == null || habitId == null || dateKey == null || status == null) {
          continue;
        }
        await db.into(db.habitLogs).insert(
              HabitLogsCompanion.insert(
                id: id,
                habitId: habitId,
                dateKey: dateKey,
                status: status,
                value: Value(_dbl(m, 'value') ?? 0.0),
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in goalsRows) {
        final id = _reqStr(m, 'id');
        final title = _optStr(m, 'title');
        if (id == null || title == null) continue;
        await db.into(db.goals).insert(
              GoalsCompanion.insert(
                id: id,
                title: title,
                descriptionMd: Value(_optStr(m, 'descriptionMd')),
                areaId: Value(_optStr(m, 'areaId')),
                horizon: Value(_optStr(m, 'horizon') ?? 'quarter'),
                periodKey: _optStr(m, 'periodKey') ?? '',
                startDate: Value(_optStr(m, 'startDate')),
                targetDate: Value(_optStr(m, 'targetDate')),
                status: Value(_optStr(m, 'status') ?? 'active'),
                progressMode: Value(_optStr(m, 'progressMode') ?? 'auto'),
                targetValue: Value(_dbl(m, 'targetValue') ?? 100.0),
                currentValue: Value(_dbl(m, 'currentValue') ?? 0.0),
                unit: Value(_optStr(m, 'unit')),
                colorToken: Value(_optStr(m, 'colorToken') ?? 'indigo'),
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in reviewsRows) {
        final id = _reqStr(m, 'id');
        final reviewType = _optStr(m, 'reviewType');
        final periodKey = _optStr(m, 'periodKey');
        final periodStart = _optStr(m, 'periodStart');
        final periodEnd = _optStr(m, 'periodEnd');
        if (id == null ||
            reviewType == null ||
            periodKey == null ||
            periodStart == null ||
            periodEnd == null) {
          continue;
        }
        await db.into(db.reviews).insert(
              ReviewsCompanion.insert(
                id: id,
                reviewType: reviewType,
                periodKey: periodKey,
                periodStart: periodStart,
                periodEnd: periodEnd,
                winsMd: Value(_optStr(m, 'winsMd') ?? ''),
                challengesMd: Value(_optStr(m, 'challengesMd') ?? ''),
                lessonsMd: Value(_optStr(m, 'lessonsMd') ?? ''),
                nextFocusMd: Value(_optStr(m, 'nextFocusMd') ?? ''),
                rating: Value(_int(m, 'rating')),
                status: Value(_optStr(m, 'status') ?? 'draft'),
                completedAt: Value(_int(m, 'completedAt')),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in healthRows) {
        final dateKey = _reqStr(m, 'dateKey');
        if (dateKey == null) continue;
        await db.into(db.healthDailyLogs).insert(
              HealthDailyLogsCompanion.insert(
                dateKey: dateKey,
                sleepHours: Value(_dbl(m, 'sleepHours')),
                sleepQuality: Value(_int(m, 'sleepQuality')),
                mood: Value(_int(m, 'mood')),
                energy: Value(_int(m, 'energy')),
                weightKg: Value(_dbl(m, 'weightKg')),
                workoutFlag: Value(_bool(m, 'workoutFlag') ?? false),
                workoutType: Value(_optStr(m, 'workoutType')),
                notesMd: Value(_optStr(m, 'notesMd')),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                updatedAt: _int(m, 'updatedAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in linksRows) {
        final id = _reqStr(m, 'id');
        final sourceType = _optStr(m, 'sourceType');
        final sourceId = _optStr(m, 'sourceId');
        final targetType = _optStr(m, 'targetType');
        final targetId = _optStr(m, 'targetId');
        final relation = _optStr(m, 'relation');
        if (id == null ||
            sourceType == null ||
            sourceId == null ||
            targetType == null ||
            targetId == null ||
            relation == null) {
          continue;
        }
        await db.into(db.entityLinks).insert(
              EntityLinksCompanion.insert(
                id: id,
                sourceType: sourceType,
                sourceId: sourceId,
                targetType: targetType,
                targetId: targetId,
                relation: relation,
                weight: Value(_dbl(m, 'weight') ?? 1.0),
                createdAt: _int(m, 'createdAt') ?? nowMs,
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }

      for (final m in filtersRows) {
        final id = _reqStr(m, 'id');
        final name = _optStr(m, 'name');
        final filterConfigJson = _optStr(m, 'filterConfigJson');
        if (id == null || name == null || filterConfigJson == null) continue;
        await db.into(db.savedFilters).insert(
              SavedFiltersCompanion.insert(
                id: id,
                name: name,
                filterConfigJson: filterConfigJson,
                sortOrder: _optStr(m, 'sortOrder') ?? 'a0',
                deletedAt: Value(_int(m, 'deletedAt')),
              ),
              mode: InsertMode.insertOrReplace,
            );
        totalRows++;
      }
    });

    return BackupImportResult(
      tasks: tasksRows.length,
      habits: habitsRows.length,
      goals: goalsRows.length,
      totalRows: totalRows,
    );
  }

  static String? _reqStr(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v is String && v.isNotEmpty ? v : null;
  }

  static String? _optStr(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v is String ? v : null;
  }

  static int? _int(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v is num ? v.toInt() : null;
  }

  static double? _dbl(Map<String, dynamic> m, String key) {
    final v = m[key];
    return v is num ? v.toDouble() : null;
  }

  static bool? _bool(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v is bool) return v;
    if (v is num) return v != 0;
    return null;
  }

  /// Writes a readable Russian Markdown archive of projects, tasks, and habits.
  Future<File> exportBackupMarkdown(Directory targetDir) async {
    await targetDir.create(recursive: true);
    final stamp = _fileTimestamp();
    final file =
        File(p.join(targetDir.path, 'personal_os_archive_$stamp.md'));

    final areas = await (db.select(db.areas)
          ..where((a) => a.deletedAt.isNull()))
        .get();
    final projects = await (db.select(db.projects)
          ..where((pr) => pr.deletedAt.isNull()))
        .get();
    final tasks = await (db.select(db.tasks)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final subtasks = await (db.select(db.subtasks)
          ..where((s) => s.deletedAt.isNull()))
        .get();
    final habits = await (db.select(db.habits)
          ..where((h) => h.deletedAt.isNull()))
        .get();
    final habitLogs = await (db.select(db.habitLogs)
          ..where((l) => l.deletedAt.isNull()))
        .get();
    final goals = await (db.select(db.goals)
          ..where((g) => g.deletedAt.isNull()))
        .get();
    final reviews = await (db.select(db.reviews)
          ..where((r) => r.deletedAt.isNull()))
        .get();
    final healthLogs = await (db.select(db.healthDailyLogs)
          ..where((hl) => hl.deletedAt.isNull())
          ..orderBy([(hl) => OrderingTerm.desc(hl.dateKey)]))
        .get();

    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projById = <String, Project>{for (final pr in projects) pr.id: pr};
    final subsByTask = <String, List<Subtask>>{};
    for (final s in subtasks) {
      subsByTask.putIfAbsent(s.taskId, () => <Subtask>[]).add(s);
    }

    final md = StringBuffer()
      ..writeln('# Архив «Organizer»')
      ..writeln()
      ..writeln('Экспортировано: ${DateTime.now().toIso8601String()}')
      ..writeln();

    md.writeln('## Сферы и проекты');
    if (areas.isEmpty && projects.isEmpty) {
      md.writeln('_Нет сфер и проектов._');
    } else {
      for (final a in areas) {
        md.writeln('- Сфера: **${a.name}**');
      }
      for (final pr in projects) {
        final areaName = pr.areaId != null ? areaById[pr.areaId]?.name : null;
        final suffix = areaName != null ? ' ($areaName)' : '';
        md.writeln('- Проект: **${pr.name}**$suffix [${pr.status}]');
      }
    }
    md.writeln();

    final activeTasks = tasks
        .where((t) => t.status != 'done' && t.status != 'cancelled')
        .toList();
    final closedTasks = tasks
        .where((t) => t.status == 'done' || t.status == 'cancelled')
        .toList();

    void writeTaskList(String heading, List<Task> list) {
      md.writeln('## $heading (${list.length})');
      if (list.isEmpty) {
        md.writeln('_Пусто._');
        md.writeln();
        return;
      }
      for (final t in list) {
        final mark = t.status == 'done' ? 'x' : ' ';
        final flags = <String>[
          if (t.isImportant) 'Важно',
          if (t.isUrgent) 'Срочно',
          if (t.projectId != null && projById[t.projectId] != null)
            '@${projById[t.projectId]!.name}',
          if (t.scheduledDate != null) 'план ${t.scheduledDate}',
          if (t.deadline != null) 'до ${t.deadline}',
        ];
        final meta = flags.isEmpty ? '' : ' _(${flags.join(' · ')})_';
        md.writeln('- [$mark] ${t.title}$meta');
        for (final sub in subsByTask[t.id] ?? const <Subtask>[]) {
          final smark = sub.isDone ? 'x' : ' ';
          md.writeln('  - [$smark] ${sub.title}');
        }
      }
      md.writeln();
    }

    writeTaskList('Активные задачи', activeTasks);
    writeTaskList('Завершённые задачи', closedTasks);

    md.writeln('## Привычки (${habits.length})');
    if (habits.isEmpty) {
      md.writeln('_Нет привычек._');
    } else {
      for (final h in habits) {
        final count = habitLogs
            .where((l) => l.habitId == h.id && l.status == 'completed')
            .length;
        md.writeln(
          '- **${h.name}** · тип `${h.habitType}` · расписание `${h.scheduleType}` · выполнено дней: $count',
        );
      }
    }
    md.writeln();

    md.writeln('## Цели (${goals.length})');
    if (goals.isEmpty) {
      md.writeln('_Нет целей._');
    } else {
      final today = LocalDate.today();
      for (final g in goals) {
        final areaName = g.areaId != null ? areaById[g.areaId]?.name : null;
        final suffix = areaName != null ? ' ($areaName)' : '';
        final bounds = GoalPeriodHelper.resolveGoalBounds(
          startDate: g.startDate,
          targetDate: g.targetDate,
          horizon: g.horizon,
          periodKey: g.periodKey,
          createdAt: g.createdAt,
          fallbackToday: today,
        );
        final range = GoalPeriodHelper.formatGoalRangeRussian(
          start: bounds.start,
          end: bounds.end,
          today: today,
        );
        md.writeln(
          '- **${g.title}**$suffix · $range · [${g.status}] · ${g.currentValue}/${g.targetValue}${g.unit != null ? ' ${g.unit}' : ''}',
        );
      }
    }
    md.writeln();

    md.writeln('## Обзоры (Ревью) (${reviews.length})');
    if (reviews.isEmpty) {
      md.writeln('_Нет обзоров._');
    } else {
      for (final r in reviews) {
        final rateLabel = r.rating != null ? ' · оценка ${r.rating}/5' : '';
        md.writeln('- **${r.periodKey}** (${r.reviewType}) [${r.status}]$rateLabel');
      }
    }
    md.writeln();

    md.writeln('## Здоровье и состояние (${healthLogs.length})');
    if (healthLogs.isEmpty) {
      md.writeln('_Нет записей._');
    } else {
      for (final hl in healthLogs.take(30)) {
        final parts = <String>[
          if (hl.sleepHours != null) 'сон ${hl.sleepHours!.toStringAsFixed(1)} ч',
          if (hl.mood != null) 'настроение ${hl.mood}/5',
          if (hl.energy != null) 'энергия ${hl.energy}/5',
          if (hl.weightKg != null) 'вес ${hl.weightKg!.toStringAsFixed(1)} кг',
          if (hl.workoutFlag)
            'тренировка${hl.workoutType != null ? ' (${hl.workoutType})' : ''}',
        ];
        md.writeln('- **${hl.dateKey}**: ${parts.isEmpty ? 'отмечено' : parts.join(' · ')}');
      }
    }

    await file.writeAsString(md.toString(), flush: true);
    return file;
  }

  static String _fileTimestamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  static Map<String, Object?> _areaFields(Area a) => <String, Object?>{
        'name': a.name,
        'icon': a.icon,
        'colorToken': a.colorToken,
        'sortOrder': a.sortOrder,
        'isArchived': a.isArchived,
        'createdAt': a.createdAt,
        'updatedAt': a.updatedAt,
        'deletedAt': a.deletedAt,
      };

  static Map<String, Object?> _tagFields(Tag t) => <String, Object?>{
        'name': t.name,
        'colorToken': t.colorToken,
        'createdAt': t.createdAt,
        'deletedAt': t.deletedAt,
      };

  static Map<String, Object?> _entityLinkFields(EntityLink l) =>
      <String, Object?>{
        'sourceType': l.sourceType,
        'sourceId': l.sourceId,
        'targetType': l.targetType,
        'targetId': l.targetId,
        'relation': l.relation,
        'weight': l.weight,
        'createdAt': l.createdAt,
        'deletedAt': l.deletedAt,
      };

  static Map<String, Object?> _projectFields(Project pr) => <String, Object?>{
        'areaId': pr.areaId,
        'name': pr.name,
        'descriptionMd': pr.descriptionMd,
        'icon': pr.icon,
        'colorToken': pr.colorToken,
        'status': pr.status,
        'useStatusSections': pr.useStatusSections,
        'visibleStatusesJson': pr.visibleStatusesJson,
        'filterJson': pr.filterJson,
        'sortOrder': pr.sortOrder,
        'createdAt': pr.createdAt,
        'updatedAt': pr.updatedAt,
        'deletedAt': pr.deletedAt,
      };

  static Map<String, Object?> _sectionFields(Section s) => <String, Object?>{
        'projectId': s.projectId,
        'name': s.name,
        'sortOrder': s.sortOrder,
        'createdAt': s.createdAt,
        'deletedAt': s.deletedAt,
      };

  static Map<String, Object?> _taskFields(Task t) => <String, Object?>{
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
        'sortOrder': t.sortOrder,
        'completedAt': t.completedAt,
        'createdAt': t.createdAt,
        'updatedAt': t.updatedAt,
        'deletedAt': t.deletedAt,
      };

  static Map<String, Object?> _subtaskFields(Subtask s) => <String, Object?>{
        'taskId': s.taskId,
        'title': s.title,
        'isDone': s.isDone,
        'sortOrder': s.sortOrder,
        'createdAt': s.createdAt,
        'deletedAt': s.deletedAt,
      };

  static Map<String, Object?> _habitFields(Habit h) => <String, Object?>{
        'name': h.name,
        'icon': h.icon,
        'colorToken': h.colorToken,
        'areaId': h.areaId,
        'habitType': h.habitType,
        'scheduleType': h.scheduleType,
        'targetPerWeek': h.targetPerWeek,
        'weekdaysMask': h.weekdaysMask,
        'intervalDays': h.intervalDays,
        'anchorDate': h.anchorDate,
        'timeOfDay': h.timeOfDay,
        'targetValue': h.targetValue,
        'stepValue': h.stepValue,
        'unit': h.unit,
        'reminderTime': h.reminderTime,
        'reminderWeekdaysMask': h.reminderWeekdaysMask,
        'reminderDate': h.reminderDate,
        'courseStartDate': h.courseStartDate,
        'courseDurationDays': h.courseDurationDays,
        'description': h.description,
        'sortOrder': h.sortOrder,
        'isArchived': h.isArchived,
        'createdAt': h.createdAt,
        'updatedAt': h.updatedAt,
        'deletedAt': h.deletedAt,
      };

  static Map<String, Object?> _habitLogFields(HabitLog l) => <String, Object?>{
        'habitId': l.habitId,
        'dateKey': l.dateKey,
        'status': l.status,
        'value': l.value,
        'updatedAt': l.updatedAt,
        'deletedAt': l.deletedAt,
      };

  static Map<String, Object?> _goalFields(Goal g) => <String, Object?>{
        'title': g.title,
        'descriptionMd': g.descriptionMd,
        'areaId': g.areaId,
        'horizon': g.horizon,
        'periodKey': g.periodKey,
        'startDate': g.startDate,
        'targetDate': g.targetDate,
        'status': g.status,
        'progressMode': g.progressMode,
        'targetValue': g.targetValue,
        'currentValue': g.currentValue,
        'unit': g.unit,
        'colorToken': g.colorToken,
        'sortOrder': g.sortOrder,
        'createdAt': g.createdAt,
        'updatedAt': g.updatedAt,
        'deletedAt': g.deletedAt,
      };

  static Map<String, Object?> _reviewFields(Review r) => <String, Object?>{
        'reviewType': r.reviewType,
        'periodKey': r.periodKey,
        'periodStart': r.periodStart,
        'periodEnd': r.periodEnd,
        'winsMd': r.winsMd,
        'challengesMd': r.challengesMd,
        'lessonsMd': r.lessonsMd,
        'nextFocusMd': r.nextFocusMd,
        'rating': r.rating,
        'status': r.status,
        'completedAt': r.completedAt,
        'createdAt': r.createdAt,
        'updatedAt': r.updatedAt,
        'deletedAt': r.deletedAt,
      };

  static Map<String, Object?> _healthDailyLogFields(HealthDailyLog hl) =>
      <String, Object?>{
        'dateKey': hl.dateKey,
        'sleepHours': hl.sleepHours,
        'sleepQuality': hl.sleepQuality,
        'mood': hl.mood,
        'energy': hl.energy,
        'weightKg': hl.weightKg,
        'workoutFlag': hl.workoutFlag,
        'workoutType': hl.workoutType,
        'notesMd': hl.notesMd,
        'createdAt': hl.createdAt,
        'updatedAt': hl.updatedAt,
        'deletedAt': hl.deletedAt,
      };
}
