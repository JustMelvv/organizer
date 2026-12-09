import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/date/local_date.dart';
import '../../../core/ordering/fractional_index.dart';
import '../../../core/utils/uuid_v7.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_coordinator.dart';
import '../../../data/sync/sync_event.dart';
import '../domain/habit_engine.dart';
import '../domain/habit_models.dart';

/// Repository for Habits and HabitLogs. All writes flow through [SyncCoordinator].
class HabitRepository {
  final AppDatabase db;
  final SyncCoordinator sync;

  static final Expando<Future<void>> _logQueues =
      Expando<Future<void>>('habit_log_queues');

  const HabitRepository({
    required this.db,
    required this.sync,
  });

  /// Serializes read-modify-write log operations per [SyncCoordinator] so
  /// rapid taps on habit cells or doses never read stale state.
  Future<T> _enqueueLogOp<T>(Future<T> Function() action) {
    final prev = _logQueues[sync] ?? Future<void>.value();
    final completer = Completer<T>();
    _logQueues[sync] = prev.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Stream<List<Habit>> watchActiveHabits() {
    return (db.select(db.habits)
          ..where((h) => h.deletedAt.isNull() & h.isArchived.equals(false))
          ..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
        .watch();
  }

  Stream<List<Habit>> watchArchivedHabits() {
    return (db.select(db.habits)
          ..where((h) => h.deletedAt.isNull() & h.isArchived.equals(true))
          ..orderBy([(h) => OrderingTerm.desc(h.updatedAt)]))
        .watch();
  }

  Stream<List<Habit>> watchDeletedHabits() {
    return (db.select(db.habits)
          ..where((h) => h.deletedAt.isNotNull())
          ..orderBy([(h) => OrderingTerm.desc(h.deletedAt)]))
        .watch();
  }

  Stream<List<HabitLog>> watchAllHabitLogs() {
    return (db.select(db.habitLogs)..where((l) => l.deletedAt.isNull()))
        .watch();
  }

  Future<String> createHabit({
    required String name,
    String colorToken = 'sage',
    String? areaId,
    HabitType habitType = HabitType.binary,
    HabitScheduleType scheduleType = HabitScheduleType.daily,
    int? targetPerWeek,
    int? weekdaysMask,
    int? intervalDays,
    LocalDate? anchorDate,
    HabitTimeOfDay timeOfDay = HabitTimeOfDay.anytime,
    double? targetValue,
    double? stepValue,
    String? unit,
    String? reminderTime,
    int? reminderWeekdaysMask,
    String? reminderDate,
    String? courseStartDate,
    int? courseDurationDays,
    String? description,
  }) async {
    final last = await (db.select(db.habits)
          ..where((h) => h.deletedAt.isNull())
          ..orderBy([(h) => OrderingTerm.desc(h.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = last == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(last.sortOrder);

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;
    final effectiveCourseStart = habitType == HabitType.medication
        ? (courseStartDate ?? (anchorDate ?? LocalDate.today()).toIsoString())
        : null;
    final anchor = effectiveCourseStart ??
        (anchorDate ?? LocalDate.today()).toIsoString();

    await sync.mutate(
      module: SyncModule.habits,
      entityType: SyncEntityType.habit,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'name': name.trim(),
        'icon': habitType == HabitType.medication
            ? 'medication'
            : 'check_circle',
        'colorToken': colorToken,
        'areaId': areaId,
        'habitType': habitType.value,
        'scheduleType': scheduleType.value,
        'targetPerWeek': targetPerWeek,
        'weekdaysMask': weekdaysMask,
        'intervalDays': intervalDays,
        'anchorDate': anchor,
        'timeOfDay': timeOfDay.value,
        'targetValue': targetValue,
        'stepValue': stepValue,
        'unit': unit,
        'reminderTime': reminderTime,
        'reminderWeekdaysMask': reminderWeekdaysMask,
        'reminderDate': reminderDate,
        'courseStartDate': effectiveCourseStart,
        'courseDurationDays':
            habitType == HabitType.medication ? courseDurationDays : null,
        'description':
            description?.trim().isEmpty == true ? null : description?.trim(),
        'sortOrder': sortOrder,
        'isArchived': false,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> updateHabit(String habitId, Map<String, Object?> fields) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.habits,
      entityType: SyncEntityType.habit,
      entityId: habitId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        ...fields,
        'updatedAt': now,
      },
    );
  }

  Future<void> archiveHabit(String habitId) {
    return updateHabit(habitId, const <String, Object?>{'isArchived': true});
  }

  Future<void> unarchiveHabit(String habitId) {
    return updateHabit(habitId, const <String, Object?>{'isArchived': false});
  }

  /// Restores an archived habit; if it is an expired finite medication course,
  /// restarts the course from [newStartDate] (defaults to today) so it stays active.
  Future<void> restoreHabit(Habit habit, {LocalDate? newStartDate}) {
    final today = newStartDate ?? LocalDate.today();
    if (HabitType.fromValue(habit.habitType) == HabitType.medication &&
        HabitEngine.isMedicationExpired(habit, today)) {
      final startIso = today.toIsoString();
      return updateHabit(habit.id, <String, Object?>{
        'isArchived': false,
        'courseStartDate': startIso,
        'anchorDate': startIso,
      });
    }
    return unarchiveHabit(habit.id);
  }

  /// Automatically moves active finite medication courses whose end date has passed
  /// prior to [today] into the archive.
  Future<int> archiveExpiredMedications({LocalDate? today}) async {
    final effectiveToday = today ?? LocalDate.today();
    final candidates = await (db.select(db.habits)
          ..where(
            (h) =>
                h.deletedAt.isNull() &
                h.isArchived.equals(false) &
                h.habitType.equals(HabitType.medication.value),
          ))
        .get();
    var count = 0;
    for (final habit in candidates) {
      if (HabitEngine.isMedicationExpired(habit, effectiveToday)) {
        await archiveHabit(habit.id);
        count++;
      }
    }
    return count;
  }

  Future<void> deleteHabit(String habitId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final linkedTasks = await (db.select(db.tasks)
          ..where((t) => t.linkedHabitId.equals(habitId) & t.deletedAt.isNull()))
        .get();
    await sync.mutateBatch(<MutationSpec>[
      MutationSpec(
        module: SyncModule.habits,
        entityType: SyncEntityType.habit,
        entityId: habitId,
        op: SyncOp.delete,
        fields: <String, Object?>{
          'deletedAt': now,
          'updatedAt': now,
        },
      ),
      for (final t in linkedTasks)
        MutationSpec(
          module: SyncModule.tasks,
          entityType: SyncEntityType.task,
          entityId: t.id,
          op: SyncOp.patch,
          fields: <String, Object?>{
            'linkedHabitId': null,
            'updatedAt': now,
          },
        ),
    ]);
  }

  Future<void> restoreDeletedHabit(String habitId) {
    return updateHabit(habitId, const <String, Object?>{
      'deletedAt': null,
      'isArchived': false,
    });
  }

  /// Toggles a `binary` (or single/multi-dose `medication`) habit log for [date].
  Future<void> toggleBinaryDay(Habit habit, LocalDate date) {
    return _enqueueLogOp(() async {
      final logId = '${habit.id}:${date.toIsoString()}';
      final existing = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals(logId)))
          .getSingleOrNull();

      final doseCount = HabitEngine.medicationDoseCount(habit);
      if (HabitType.fromValue(habit.habitType) == HabitType.medication &&
          doseCount > 1) {
        final fullMask = (1 << doseCount) - 1;
        final currentMask = HabitEngine.medicationDoseMask(habit, existing);
        if ((currentMask & fullMask) == fullMask) {
          await _clearDayLogDirect(habit.id, date);
          return;
        }
        var nextMask = currentMask;
        for (var i = 0; i < doseCount; i++) {
          if ((nextMask & (1 << i)) == 0) {
            nextMask |= (1 << i);
            break;
          }
        }
        final status = (nextMask & fullMask) == fullMask
            ? HabitLogStatus.completed.value
            : HabitLogStatus.partial.value;
        await _upsertLog(
          habitId: habit.id,
          date: date,
          status: status,
          value: nextMask.toDouble(),
        );
        return;
      }

      final isCurrentlyDone = existing != null &&
          existing.deletedAt == null &&
          existing.status == HabitLogStatus.completed.value;

      if (isCurrentlyDone) {
        await _clearDayLogDirect(habit.id, date);
      } else {
        await _upsertLog(
          habitId: habit.id,
          date: date,
          status: HabitLogStatus.completed.value,
          value: 1.0,
        );
      }
    });
  }

  /// Toggles an individual scheduled intake [doseIndex] for a multi-dose
  /// `medication` habit on [date].
  Future<void> toggleMedicationDose(
    Habit habit,
    LocalDate date,
    int doseIndex,
  ) {
    return _enqueueLogOp(() async {
      final doseCount = HabitEngine.medicationDoseCount(habit);
      if (doseCount <= 1) {
        // Call inner logic directly without re-entering _enqueueLogOp.
        final logId = '${habit.id}:${date.toIsoString()}';
        final existing = await (db.select(db.habitLogs)
              ..where((l) => l.id.equals(logId)))
            .getSingleOrNull();
        final isCurrentlyDone = existing != null &&
            existing.deletedAt == null &&
            existing.status == HabitLogStatus.completed.value;
        if (isCurrentlyDone) {
          await _clearDayLogDirect(habit.id, date);
        } else {
          await _upsertLog(
            habitId: habit.id,
            date: date,
            status: HabitLogStatus.completed.value,
            value: 1.0,
          );
        }
        return;
      }
      final logId = '${habit.id}:${date.toIsoString()}';
      final existing = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals(logId)))
          .getSingleOrNull();
      final fullMask = (1 << doseCount) - 1;
      final currentMask = HabitEngine.medicationDoseMask(habit, existing);
      final nextMask = currentMask ^ (1 << doseIndex);
      if (nextMask == 0) {
        await _clearDayLogDirect(habit.id, date);
        return;
      }
      final status = (nextMask & fullMask) == fullMask
          ? HabitLogStatus.completed.value
          : HabitLogStatus.partial.value;
      await _upsertLog(
        habitId: habit.id,
        date: date,
        status: status,
        value: nextMask.toDouble(),
      );
    });
  }

  /// Adds `+step` (or wraps back to 0 if already at/above target) for `quantitative`.
  Future<void> incrementQuantitativeDay(Habit habit, LocalDate date) {
    return _enqueueLogOp(() async {
      final logId = '${habit.id}:${date.toIsoString()}';
      final existing = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals(logId)))
          .getSingleOrNull();
      final currentVal = (existing != null && existing.deletedAt == null)
          ? existing.value
          : 0.0;
      final step = (habit.stepValue != null && habit.stepValue! > 0)
          ? habit.stepValue!
          : 1.0;
      final target = habit.targetValue ?? step;

      if (currentVal >= target) {
        await _clearDayLogDirect(habit.id, date);
        return;
      }

      await _setQuantitativeValueDirect(habit, date, currentVal + step);
    });
  }

  Future<void> setQuantitativeValue(
    Habit habit,
    LocalDate date,
    double newValue,
  ) {
    return _enqueueLogOp(
      () => _setQuantitativeValueDirect(habit, date, newValue),
    );
  }

  Future<void> _setQuantitativeValueDirect(
    Habit habit,
    LocalDate date,
    double newValue,
  ) async {
    if (newValue <= 0) {
      await _clearDayLogDirect(habit.id, date);
      return;
    }
    final target = habit.targetValue ?? 1.0;
    final status = newValue >= target
        ? HabitLogStatus.completed.value
        : HabitLogStatus.partial.value;
    await _upsertLog(
      habitId: habit.id,
      date: date,
      status: status,
      value: newValue,
    );
  }

  /// Toggles clean day (`completed`) for an `anti` habit.
  Future<void> toggleAntiCleanDay(Habit habit, LocalDate date) {
    return _enqueueLogOp(() async {
      final logId = '${habit.id}:${date.toIsoString()}';
      final existing = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals(logId)))
          .getSingleOrNull();
      final isClean = existing != null &&
          existing.deletedAt == null &&
          existing.status == HabitLogStatus.completed.value;

      if (isClean) {
        await _clearDayLogDirect(habit.id, date);
      } else {
        await _upsertLog(
          habitId: habit.id,
          date: date,
          status: HabitLogStatus.completed.value,
          value: 1.0,
        );
      }
    });
  }

  /// Records a `relapse` for an `anti` habit on [date] (resets streak).
  Future<void> markAntiRelapse(Habit habit, LocalDate date) {
    return _enqueueLogOp(
      () => _upsertLog(
        habitId: habit.id,
        date: date,
        status: HabitLogStatus.relapse.value,
        value: 0.0,
      ),
    );
  }

  Future<void> clearDayLog(String habitId, LocalDate date) {
    return _enqueueLogOp(() => _clearDayLogDirect(habitId, date));
  }

  Future<void> _clearDayLogDirect(String habitId, LocalDate date) {
    final dateKey = date.toIsoString();
    final logId = '$habitId:$dateKey';
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.habits,
      entityType: SyncEntityType.habitLog,
      entityId: logId,
      op: SyncOp.delete,
      fields: <String, Object?>{
        'habitId': habitId,
        'dateKey': dateKey,
        'status': HabitLogStatus.partial.value,
        'value': 0.0,
        'updatedAt': now,
        'deletedAt': now,
      },
    );
  }

  Future<void> _upsertLog({
    required String habitId,
    required LocalDate date,
    required String status,
    required double value,
  }) {
    final dateKey = date.toIsoString();
    final logId = '$habitId:$dateKey';
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.habits,
      entityType: SyncEntityType.habitLog,
      entityId: logId,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'habitId': habitId,
        'dateKey': dateKey,
        'status': status,
        'value': value,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
  }
}
