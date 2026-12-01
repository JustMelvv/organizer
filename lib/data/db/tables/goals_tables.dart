import 'package:drift/drift.dart';

/// Quarterly, yearly, or custom life goals (`module: "goals"`).
@TableIndex(name: 'idx_goals_status_deleted', columns: {#status, #deletedAt})
@TableIndex(name: 'idx_goals_area', columns: {#areaId})
class Goals extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get descriptionMd => text().nullable()();
  TextColumn get areaId => text().nullable()();
  TextColumn get horizon => text().withDefault(const Constant('quarter'))();
  TextColumn get periodKey => text()();
  TextColumn get startDate => text().nullable()();
  TextColumn get targetDate => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get progressMode => text().withDefault(const Constant('auto'))();
  RealColumn get targetValue => real().withDefault(const Constant(100.0))();
  RealColumn get currentValue => real().withDefault(const Constant(0.0))();
  TextColumn get unit => text().nullable()();
  TextColumn get colorToken => text().withDefault(const Constant('indigo'))();
  TextColumn get sortOrder => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Weekly and monthly structured reviews (`module: "goals"`).
///
/// Deterministic `id` is `"<reviewType>:<periodKey>"` (e.g. `weekly:2026-W48`).
@TableIndex(name: 'idx_reviews_type_period', columns: {#reviewType, #periodKey})
class Reviews extends Table {
  TextColumn get id => text()();
  TextColumn get reviewType => text()();
  TextColumn get periodKey => text()();
  TextColumn get periodStart => text()();
  TextColumn get periodEnd => text()();
  TextColumn get winsMd => text().withDefault(const Constant(''))();
  TextColumn get challengesMd => text().withDefault(const Constant(''))();
  TextColumn get lessonsMd => text().withDefault(const Constant(''))();
  TextColumn get nextFocusMd => text().withDefault(const Constant(''))();
  IntColumn get rating => integer().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  IntColumn get completedAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
