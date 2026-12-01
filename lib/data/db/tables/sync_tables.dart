import 'package:drift/drift.dart';

/// Byte offsets read per peer JSONL event log file (local-only).
class SyncCursors extends Table {
  TextColumn get filePath => text()();
  IntColumn get byteOffset => integer().withDefault(const Constant(0))();
  IntColumn get lastModifiedMs => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {filePath};
}

/// Processed event IDs for strict idempotency (local-only).
class AppliedEvents extends Table {
  TextColumn get eventId => text()();
  IntColumn get appliedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};
}

/// Per-field HLC timestamps for deterministic Field-Level LWW CRDT merges (local-only).
class FieldClocks extends Table {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get fieldName => text()();
  TextColumn get hlc => text()();

  @override
  Set<Column<Object>> get primaryKey => {entityType, entityId, fieldName};
}
