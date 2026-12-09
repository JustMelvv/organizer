import 'package:drift/drift.dart';

/// Habits (`module: "habits"`).
class Habits extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon =>
      text().withDefault(const Constant('check_circle'))();
  TextColumn get colorToken =>
      text().withDefault(const Constant('sage'))();
  TextColumn get areaId => text().nullable()();
  TextColumn get habitType =>
      text().withDefault(const Constant('binary'))();
  TextColumn get scheduleType =>
      text().withDefault(const Constant('daily'))();
  IntColumn get targetPerWeek => integer().nullable()();
  IntColumn get weekdaysMask => integer().nullable()();
  IntColumn get intervalDays => integer().nullable()();
  TextColumn get anchorDate => text()();
  TextColumn get timeOfDay =>
      text().withDefault(const Constant('anytime'))();
  RealColumn get targetValue => real().nullable()();
  RealColumn get stepValue => real().nullable()();
  TextColumn get unit => text().nullable()();
  TextColumn get reminderTime => text().nullable()();
  IntColumn get reminderWeekdaysMask => integer().nullable()();
  TextColumn get reminderDate => text().nullable()();
  TextColumn get courseStartDate => text().nullable()();
  IntColumn get courseDurationDays => integer().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get sortOrder => text()();
  BoolColumn get isArchived =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Daily habit logs (`module: "habits"`).
@TableIndex(
  name: 'idx_habit_logs_habit_date',
  columns: {#habitId, #dateKey},
)
@TableIndex(name: 'idx_habit_logs_date_key', columns: {#dateKey})
class HabitLogs extends Table {
  TextColumn get id => text()();
  TextColumn get habitId => text()();
  TextColumn get dateKey => text()();
  TextColumn get status => text()();
  RealColumn get value => real().withDefault(const Constant(0.0))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
