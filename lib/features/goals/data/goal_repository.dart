import 'package:drift/drift.dart';

import '../../../core/date/local_date.dart';
import '../../../core/ordering/fractional_index.dart';
import '../../../core/utils/uuid_v7.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_coordinator.dart';
import '../../../data/sync/sync_event.dart';
import '../domain/goal_models.dart';

/// Repository for Goals, Reviews, and `entity_links`. All mutations route
/// strictly through [SyncCoordinator].
class GoalRepository {
  final AppDatabase db;
  final SyncCoordinator sync;

  const GoalRepository({
    required this.db,
    required this.sync,
  });

  Stream<List<Goal>> watchGoals() {
    return (db.select(db.goals)
          ..where((g) => g.deletedAt.isNull())
          ..orderBy([(g) => OrderingTerm.asc(g.sortOrder)]))
        .watch();
  }

  Stream<List<Goal>> watchDeletedGoals() {
    return (db.select(db.goals)
          ..where((g) => g.deletedAt.isNotNull())
          ..orderBy([(g) => OrderingTerm.desc(g.deletedAt)]))
        .watch();
  }

  Future<void> restoreDeletedGoal(String goalId) {
    return updateGoal(goalId, const <String, Object?>{'deletedAt': null});
  }

  Stream<List<Review>> watchReviews() {
    return (db.select(db.reviews)
          ..where((r) => r.deletedAt.isNull())
          ..orderBy([(r) => OrderingTerm.desc(r.periodStart)]))
        .watch();
  }

  Stream<List<EntityLink>> watchEntityLinks() {
    return (db.select(db.entityLinks)..where((l) => l.deletedAt.isNull()))
        .watch();
  }

  Future<String> createGoal({
    required String title,
    String? descriptionMd,
    String? areaId,
    GoalHorizon horizon = GoalHorizon.quarter,
    String? periodKey,
    LocalDate? startDate,
    LocalDate? targetDate,
    GoalProgressMode progressMode = GoalProgressMode.auto,
    double targetValue = 100.0,
    double currentValue = 0.0,
    String? unit,
    String colorToken = 'indigo',
  }) async {
    final last = await (db.select(db.goals)
          ..where((g) => g.deletedAt.isNull())
          ..orderBy([(g) => OrderingTerm.desc(g.sortOrder)])
          ..limit(1))
        .getSingleOrNull();
    final sortOrder = last == null
        ? FractionalIndex.initial()
        : FractionalIndex.after(last.sortOrder);

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;
    final resolvedStart = startDate ?? LocalDate.today();
    final resolvedTarget = horizon == GoalHorizon.indefinite
        ? targetDate
        : (targetDate ?? GoalPeriodHelper.presetDates(horizon, resolvedStart).end);
    final resolvedHorizon =
        resolvedTarget == null ? GoalHorizon.indefinite : horizon;
    final resolvedPeriod = (periodKey != null && periodKey.trim().isNotEmpty)
        ? periodKey.trim()
        : GoalPeriodHelper.derivePeriodKey(
            horizon: resolvedHorizon,
            start: resolvedStart,
            end: resolvedTarget,
          );

    await sync.mutate(
      module: SyncModule.goals,
      entityType: SyncEntityType.goal,
      entityId: id,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'title': title.trim(),
        'descriptionMd': descriptionMd?.trim(),
        'areaId': areaId,
        'horizon': resolvedHorizon.value,
        'periodKey': resolvedPeriod,
        'startDate': resolvedStart.toIsoString(),
        'targetDate': resolvedTarget?.toIsoString(),
        'status': GoalStatus.active.value,
        'progressMode': progressMode.value,
        'targetValue': targetValue <= 0 ? 100.0 : targetValue,
        'currentValue': currentValue,
        'unit': unit?.trim().isEmpty == true ? null : unit?.trim(),
        'colorToken': colorToken,
        'sortOrder': sortOrder,
        'createdAt': now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );
    return id;
  }

  Future<void> updateGoal(String goalId, Map<String, Object?> fields) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.goals,
      entityType: SyncEntityType.goal,
      entityId: goalId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        ...fields,
        'updatedAt': now,
      },
    );
  }

  Future<void> setGoalStatus(String goalId, GoalStatus status) {
    return updateGoal(goalId, <String, Object?>{
      'status': status.value,
    });
  }

  Future<void> extendGoalDeadline(Goal goal, LocalDate newTargetDate) {
    final currentHorizon = GoalHorizon.fromValue(goal.horizon);
    final nextHorizon = currentHorizon == GoalHorizon.indefinite
        ? GoalHorizon.custom
        : currentHorizon;
    final bounds = GoalPeriodHelper.resolveGoalBounds(
      startDate: goal.startDate,
      targetDate: goal.targetDate,
      horizon: goal.horizon,
      periodKey: goal.periodKey,
      createdAt: goal.createdAt,
    );
    final effectiveStart =
        bounds.start > newTargetDate ? newTargetDate : bounds.start;
    final nextPeriodKey = GoalPeriodHelper.derivePeriodKey(
      horizon: nextHorizon,
      start: effectiveStart,
      end: newTargetDate,
    );
    return updateGoal(goal.id, <String, Object?>{
      'startDate': effectiveStart.toIsoString(),
      'targetDate': newTargetDate.toIsoString(),
      'horizon': nextHorizon.value,
      'periodKey': nextPeriodKey,
    });
  }

  Future<void> updateManualProgress(String goalId, double currentValue) {
    return updateGoal(goalId, <String, Object?>{
      'currentValue': currentValue < 0 ? 0.0 : currentValue,
    });
  }

  Future<void> deleteGoal(String goalId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final linked = await (db.select(db.entityLinks)
          ..where(
            (l) =>
                l.deletedAt.isNull() &
                l.sourceType.equals(EntityLinkType.goal) &
                l.sourceId.equals(goalId),
          ))
        .get();

    final batch = <MutationSpec>[
      MutationSpec(
        module: SyncModule.goals,
        entityType: SyncEntityType.goal,
        entityId: goalId,
        op: SyncOp.delete,
        fields: <String, Object?>{
          'deletedAt': now,
          'updatedAt': now,
        },
      ),
      for (final link in linked)
        MutationSpec(
          module: SyncModule.core,
          entityType: SyncEntityType.entityLink,
          entityId: link.id,
          op: SyncOp.delete,
          fields: <String, Object?>{'deletedAt': now},
        ),
    ];
    await sync.mutateBatch(batch);
  }

  /// Links a goal to a project, task, or habit via `entity_links`.
  Future<String> linkEntity({
    required String goalId,
    required String targetType,
    required String targetId,
    double weight = 1.0,
  }) async {
    final relation = switch (targetType) {
      EntityLinkType.project => EntityLinkRelation.goalToProject,
      EntityLinkType.habit => EntityLinkRelation.goalToHabit,
      _ => EntityLinkRelation.goalToTask,
    };
    final linkId = 'goal:$goalId:$targetType:$targetId';
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.entityLink,
      entityId: linkId,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'sourceType': EntityLinkType.goal,
        'sourceId': goalId,
        'targetType': targetType,
        'targetId': targetId,
        'relation': relation,
        'weight': weight > 0 ? weight : 1.0,
        'createdAt': now,
        'deletedAt': null,
      },
    );
    return linkId;
  }

  Future<void> updateEntityLinkWeight(String linkId, double weight) {
    return sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.entityLink,
      entityId: linkId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'weight': weight > 0 ? weight : 1.0,
      },
    );
  }

  Future<void> unlinkEntity(String linkId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.entityLink,
      entityId: linkId,
      op: SyncOp.delete,
      fields: <String, Object?>{'deletedAt': now},
    );
  }

  /// Creates or updates a review for [type] and [periodKey].
  Future<String> upsertReview({
    required ReviewType type,
    required String periodKey,
    required LocalDate periodStart,
    required LocalDate periodEnd,
    String? winsMd,
    String? challengesMd,
    String? lessonsMd,
    String? nextFocusMd,
    int? rating,
    bool includeRating = false,
    ReviewStatus? status,
  }) async {
    final id = '${type.value}:$periodKey';
    final existing = await (db.select(db.reviews)
          ..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch;

    final fields = <String, Object?>{
      if (existing == null) ...<String, Object?>{
        'reviewType': type.value,
        'periodKey': periodKey,
        'periodStart': periodStart.toIsoString(),
        'periodEnd': periodEnd.toIsoString(),
        'createdAt': now,
      },
      'winsMd': ?winsMd,
      'challengesMd': ?challengesMd,
      'lessonsMd': ?lessonsMd,
      'nextFocusMd': ?nextFocusMd,
      if (includeRating) 'rating': rating,
      if (status != null) 'status': status.value,
      if (status == ReviewStatus.completed) 'completedAt': now,
      if (status == ReviewStatus.draft) 'completedAt': null,
      'updatedAt': now,
      'deletedAt': null,
    };

    await sync.mutate(
      module: SyncModule.goals,
      entityType: SyncEntityType.review,
      entityId: id,
      op: existing == null ? SyncOp.upsert : SyncOp.patch,
      fields: fields,
    );
    return id;
  }

  Future<void> deleteReview(String reviewId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return sync.mutate(
      module: SyncModule.goals,
      entityType: SyncEntityType.review,
      entityId: reviewId,
      op: SyncOp.delete,
      fields: <String, Object?>{
        'deletedAt': now,
        'updatedAt': now,
      },
    );
  }
}
