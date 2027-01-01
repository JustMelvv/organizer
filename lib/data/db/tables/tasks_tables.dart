import 'package:drift/drift.dart';

/// Task projects (`module: "tasks"`).
class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get areaId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get descriptionMd => text().nullable()();
  TextColumn get icon => text().nullable()();
  TextColumn get colorToken => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  BoolColumn get useStatusSections =>
      boolean().withDefault(const Constant(false))();
  TextColumn get visibleStatusesJson => text().nullable()();
  TextColumn get filterJson => text().nullable()();
  BoolColumn get isMultiwork =>
      boolean().withDefault(const Constant(false))();
  TextColumn get ownerMemberId => text().nullable()();
  TextColumn get currentMemberId => text().nullable()();
  TextColumn get currentMemberNickname => text().nullable()();
  TextColumn get sortOrder => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Sections inside a project (`module: "tasks"`).
@TableIndex(name: 'idx_sections_project', columns: {#projectId})
class Sections extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text()();
  TextColumn get name => text()();
  TextColumn get sortOrder => text()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tasks (`module: "tasks"`).
@TableIndex(name: 'idx_tasks_status_deleted', columns: {#status, #deletedAt})
@TableIndex(name: 'idx_tasks_scheduled_date', columns: {#scheduledDate})
@TableIndex(name: 'idx_tasks_deadline', columns: {#deadline})
@TableIndex(
  name: 'idx_tasks_project_section',
  columns: {#projectId, #sectionId},
)
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get descriptionMd => text().nullable()();
  TextColumn get areaId => text().nullable()();
  TextColumn get projectId => text().nullable()();
  TextColumn get sectionId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('todo'))();
  BoolColumn get isImportant =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isUrgent => boolean().withDefault(const Constant(false))();
  BoolColumn get suppressAutoUrgent =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isEvent => boolean().withDefault(const Constant(false))();
  TextColumn get scheduledDate => text().nullable()();
  TextColumn get scheduledTime => text().nullable()();
  TextColumn get deadline => text().nullable()();
  TextColumn get recurrenceJson => text().nullable()();
  TextColumn get reminderOffsetsJson => text().nullable()();
  TextColumn get linkedHabitId => text().nullable()();
  TextColumn get assigneeMemberId => text().nullable()();
  TextColumn get creatorMemberId => text().nullable()();
  TextColumn get completedByMemberId => text().nullable()();
  TextColumn get sortOrder => text()();
  IntColumn get completedAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Flat 1-level checklist items within a task (`module: "tasks"`).
@TableIndex(name: 'idx_subtasks_task', columns: {#taskId})
class Subtasks extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text()();
  TextColumn get title => text()();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  TextColumn get sortOrder => text()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Many-to-many join between tasks and tags with CRDT tombstone (`module: "tasks"`).
class TaskTags extends Table {
  TextColumn get taskId => text()();
  TextColumn get tagId => text()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {taskId, tagId};
}

/// Saved filter presets for the Table view (`module: "tasks"`).
class SavedFilters extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get filterConfigJson => text()();
  TextColumn get sortOrder => text()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
