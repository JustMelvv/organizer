import 'package:drift/drift.dart';

import 'app_database.dart';

/// Purges soft-deleted tasks, habits, and goals that have stayed in the Trash
/// ("Корзина") longer than [retentionDays] (default 7 days).
class TrashService {
  final AppDatabase db;

  const TrashService(this.db);

  static const int defaultRetentionDays = 7;

  Future<int> purgeExpiredTrash({
    int retentionDays = defaultRetentionDays,
    int? nowMs,
  }) async {
    final cutoffMs = (nowMs ?? DateTime.now().millisecondsSinceEpoch) -
        retentionDays * Duration.millisecondsPerDay;

    final expiredTasks = await (db.select(db.tasks)
          ..where(
            (t) =>
                t.deletedAt.isNotNull() &
                t.deletedAt.isSmallerThanValue(cutoffMs),
          ))
        .get();
    final expiredHabits = await (db.select(db.habits)
          ..where(
            (h) =>
                h.deletedAt.isNotNull() &
                h.deletedAt.isSmallerThanValue(cutoffMs),
          ))
        .get();
    final expiredGoals = await (db.select(db.goals)
          ..where(
            (g) =>
                g.deletedAt.isNotNull() &
                g.deletedAt.isSmallerThanValue(cutoffMs),
          ))
        .get();

    if (expiredTasks.isEmpty &&
        expiredHabits.isEmpty &&
        expiredGoals.isEmpty) {
      return 0;
    }

    var count = 0;
    await db.transaction(() async {
      for (final t in expiredTasks) {
        await _hardDeleteTask(t.id);
        count++;
      }
      for (final h in expiredHabits) {
        await _hardDeleteHabit(h.id);
        count++;
      }
      for (final g in expiredGoals) {
        await _hardDeleteGoal(g.id);
        count++;
      }
    });
    return count;
  }

  Future<void> permanentlyDeleteTask(String taskId) =>
      db.transaction(() => _hardDeleteTask(taskId));

  Future<void> permanentlyDeleteHabit(String habitId) =>
      db.transaction(() => _hardDeleteHabit(habitId));

  Future<void> permanentlyDeleteGoal(String goalId) =>
      db.transaction(() => _hardDeleteGoal(goalId));

  Future<void> _hardDeleteTask(String taskId) async {
    await (db.delete(db.subtasks)..where((s) => s.taskId.equals(taskId))).go();
    await (db.delete(db.taskTags)..where((tt) => tt.taskId.equals(taskId))).go();
    await (db.delete(db.entityLinks)
          ..where(
            (l) =>
                (l.sourceType.equals('task') & l.sourceId.equals(taskId)) |
                (l.targetType.equals('task') & l.targetId.equals(taskId)),
          ))
        .go();
    await (db.delete(db.tasks)..where((t) => t.id.equals(taskId))).go();
  }

  Future<void> _hardDeleteHabit(String habitId) async {
    await (db.delete(db.habitLogs)..where((l) => l.habitId.equals(habitId)))
        .go();
    await (db.delete(db.entityLinks)
          ..where(
            (l) =>
                (l.sourceType.equals('habit') & l.sourceId.equals(habitId)) |
                (l.targetType.equals('habit') & l.targetId.equals(habitId)),
          ))
        .go();
    await (db.delete(db.habits)..where((h) => h.id.equals(habitId))).go();
  }

  Future<void> _hardDeleteGoal(String goalId) async {
    await (db.delete(db.entityLinks)
          ..where(
            (l) =>
                (l.sourceType.equals('goal') & l.sourceId.equals(goalId)) |
                (l.targetType.equals('goal') & l.targetId.equals(goalId)),
          ))
        .go();
    await (db.delete(db.goals)..where((g) => g.id.equals(goalId))).go();
  }
}
