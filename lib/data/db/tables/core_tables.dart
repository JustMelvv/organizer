import 'package:drift/drift.dart';

/// Life areas (`module: "core"`).
class Areas extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('folder'))();
  TextColumn get colorToken =>
      text().withDefault(const Constant('slate'))();
  TextColumn get sortOrder => text()();
  BoolColumn get isArchived =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Shared tags (`module: "core"`).
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get colorToken =>
      text().withDefault(const Constant('slate'))();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Cross-module links seam for future Life OS modules (`goals`, `health`).
@TableIndex(
  name: 'idx_entity_links_source',
  columns: {#sourceType, #sourceId},
)
@TableIndex(
  name: 'idx_entity_links_target',
  columns: {#targetType, #targetId},
)
class EntityLinks extends Table {
  TextColumn get id => text()();
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  TextColumn get relation => text()();
  RealColumn get weight => real().withDefault(const Constant(1.0))();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local and synchronized application settings (`module: "core"`).
@DataClassName('AppSettingsRecord')
class AppSettings extends Table {
  TextColumn get id => text().withDefault(const Constant('singleton'))();
  IntColumn get autoUrgentDays => integer().withDefault(const Constant(2))();
  IntColumn get habitAtRiskHour =>
      integer().withDefault(const Constant(19))();
  BoolColumn get dailyHabitsReminderEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get dailyHabitsReminderTime =>
      text().withDefault(const Constant('20:00'))();
  TextColumn get defaultTaskRemindersJson =>
      text().withDefault(const Constant('[0]'))();
  TextColumn get accentColorToken =>
      text().withDefault(const Constant('slate_blue'))();
  TextColumn get syncFolderPath => text().nullable()();
  TextColumn get deviceId => text()();
  TextColumn get globalHotkey =>
      text().withDefault(const Constant('ctrl+alt+space'))();
  BoolColumn get minimizeToTray =>
      boolean().withDefault(const Constant(true))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
