import 'package:drift/drift.dart';

/// Daily health & state check-ins (`module: "health"`).
///
/// Primary key [dateKey] is strictly `YYYY-MM-DD` (`LocalDate`).
class HealthDailyLogs extends Table {
  TextColumn get dateKey => text()();
  RealColumn get sleepHours => real().nullable()();
  IntColumn get sleepQuality => integer().nullable()();
  IntColumn get mood => integer().nullable()();
  IntColumn get energy => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  BoolColumn get workoutFlag => boolean().withDefault(const Constant(false))();
  TextColumn get workoutType => text().nullable()();
  TextColumn get notesMd => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {dateKey};
}
