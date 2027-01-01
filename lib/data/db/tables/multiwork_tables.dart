import 'package:drift/drift.dart';

/// Authenticated member roster for a Multiwork project.
///
/// Stored per project and isolated from personal WebDAV credentials.
@TableIndex(name: 'idx_project_members_project', columns: {#projectId})
class ProjectMembers extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text()();
  TextColumn get nickname => text()();
  BoolColumn get isOwner => boolean().withDefault(const Constant(false))();
  BoolColumn get canViewOthers =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get canCreate => boolean().withDefault(const Constant(false))();
  BoolColumn get canEdit => boolean().withDefault(const Constant(false))();
  BoolColumn get canDelete => boolean().withDefault(const Constant(false))();
  BoolColumn get canAssign => boolean().withDefault(const Constant(false))();
  BoolColumn get canManageSections =>
      boolean().withDefault(const Constant(false))();
  IntColumn get inviteVersion => integer().withDefault(const Constant(1))();
  BoolColumn get isRemoved => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Isolated per-project WebDAV connection settings (local-only, never synced
/// to the personal `OrganizerSync` journal).
class ProjectWebDavConfigs extends Table {
  TextColumn get projectId => text()();
  TextColumn get preset => text().withDefault(const Constant('custom'))();
  TextColumn get url => text().withDefault(const Constant(''))();
  TextColumn get username => text().withDefault(const Constant(''))();
  TextColumn get password => text().withDefault(const Constant(''))();
  TextColumn get remoteFolder => text()();
  TextColumn get inviteSecret => text().nullable()();
  BoolColumn get lastTestOk => boolean().nullable()();
  TextColumn get lastTestMessage => text().nullable()();
  IntColumn get lastTestedAt => integer().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {projectId};
}

/// Activity commit feed powering Dynamics (§6).
///
/// Display retention is capped at 500 entries per scope without truncating the
/// underlying CRDT sync log.
@TableIndex(
  name: 'idx_activity_logs_project_time',
  columns: {#scopeProjectId, #occurredAt},
)
@TableIndex(
  name: 'idx_activity_logs_area_time',
  columns: {#scopeAreaId, #occurredAt},
)
@TableIndex(name: 'idx_activity_logs_task', columns: {#taskId})
class ActivityLogs extends Table {
  TextColumn get id => text()();
  TextColumn get scopeProjectId => text().nullable()();
  TextColumn get scopeAreaId => text().nullable()();
  TextColumn get taskId => text()();
  TextColumn get taskTitle => text()();
  TextColumn get actorMemberId => text().nullable()();
  TextColumn get actorNickname => text().nullable()();
  /// One of: `'created'`, `'completed'`, `'updated'`, `'deleted'`.
  TextColumn get actionType => text()();
  TextColumn get summaryRu => text()();
  TextColumn get diffJson => text().nullable()();
  IntColumn get occurredAt => integer()();
  TextColumn get logicalChangeId => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local-only key-value store for UI/editor preferences (e.g. suppressed
/// mixed-overwrite confirmation fields) without touching `ui_prefs_provider.dart`.
class LocalPrefs extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
