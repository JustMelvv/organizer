import 'package:drift/drift.dart';

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_coordinator.dart';
import '../../../data/sync/sync_event.dart';

/// Repository for `health_daily_logs`. Every mutation passes through
/// [SyncCoordinator] using deterministic `entityId = YYYY-MM-DD`.
class HealthRepository {
  final AppDatabase db;
  final SyncCoordinator sync;

  const HealthRepository({
    required this.db,
    required this.sync,
  });

  Stream<List<HealthDailyLog>> watchAllHealthLogs() {
    return (db.select(db.healthDailyLogs)
          ..where((h) => h.deletedAt.isNull())
          ..orderBy([(h) => OrderingTerm.desc(h.dateKey)]))
        .watch();
  }

  Stream<HealthDailyLog?> watchHealthLog(LocalDate date) {
    final key = date.toIsoString();
    return (db.select(db.healthDailyLogs)
          ..where((h) => h.dateKey.equals(key) & h.deletedAt.isNull()))
        .watchSingleOrNull();
  }

  /// Field-granular upsert/patch so concurrent edits on two devices merge cleanly.
  Future<void> patchDailyLog(
    LocalDate date,
    Map<String, Object?> fields,
  ) async {
    final key = date.toIsoString();
    final existing = await (db.select(db.healthDailyLogs)
          ..where((h) => h.dateKey.equals(key)))
        .getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch;

    await sync.mutate(
      module: SyncModule.health,
      entityType: SyncEntityType.healthDailyLog,
      entityId: key,
      op: existing == null ? SyncOp.upsert : SyncOp.patch,
      fields: <String, Object?>{
        'dateKey': key,
        if (existing == null) 'createdAt': now,
        ...fields,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
  }

  Future<void> setSleep(
    LocalDate date, {
    double? sleepHours,
    int? sleepQuality,
  }) {
    return patchDailyLog(date, <String, Object?>{
      if (sleepHours != null) 'sleepHours': sleepHours.clamp(0.0, 24.0),
      if (sleepQuality != null) 'sleepQuality': sleepQuality.clamp(1, 5),
    });
  }

  Future<void> clearSleepHours(LocalDate date) {
    return patchDailyLog(date, const <String, Object?>{'sleepHours': null});
  }

  Future<void> clearSleepQuality(LocalDate date) {
    return patchDailyLog(date, const <String, Object?>{'sleepQuality': null});
  }

  Future<void> clearSleep(LocalDate date) {
    return patchDailyLog(date, const <String, Object?>{
      'sleepHours': null,
      'sleepQuality': null,
    });
  }

  Future<void> setMood(LocalDate date, int? mood) {
    return patchDailyLog(date, <String, Object?>{
      'mood': mood?.clamp(1, 5),
    });
  }

  Future<void> setEnergy(LocalDate date, int? energy) {
    return patchDailyLog(date, <String, Object?>{
      'energy': energy?.clamp(1, 5),
    });
  }

  Future<void> setWeight(LocalDate date, double? weightKg) {
    return patchDailyLog(date, <String, Object?>{
      'weightKg': weightKg != null && weightKg > 0 ? weightKg : null,
    });
  }

  Future<void> setWorkout(
    LocalDate date, {
    required bool workoutFlag,
    String? workoutType,
  }) {
    return patchDailyLog(date, <String, Object?>{
      'workoutFlag': workoutFlag,
      'workoutType':
          workoutFlag ? (workoutType?.trim().isEmpty == true ? null : workoutType?.trim()) : null,
    });
  }

  Future<void> setNotes(LocalDate date, String? notesMd) {
    return patchDailyLog(date, <String, Object?>{
      'notesMd':
          notesMd == null || notesMd.trim().isEmpty ? null : notesMd.trim(),
    });
  }

  Future<void> deleteDailyLog(LocalDate date) {
    final key = date.toIsoString();
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.health,
      entityType: SyncEntityType.healthDailyLog,
      entityId: key,
      op: SyncOp.delete,
      fields: <String, Object?>{
        'dateKey': key,
        'deletedAt': now,
        'updatedAt': now,
      },
    );
  }
}
