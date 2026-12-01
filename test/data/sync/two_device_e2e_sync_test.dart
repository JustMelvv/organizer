import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/features/goals/data/goal_repository.dart';
import 'package:personal_os/features/goals/domain/goal_models.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/health/data/health_repository.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'Two-device (Windows + Android) offline mutations converge identically via Syncthing JSONL across Tasks, Habits, Goals, Reviews & Health',
      () async {
    final sharedDir =
        await Directory.systemTemp.createTemp('personal_os_2dev_sync_');
    addTearDown(() async {
      if (await sharedDir.exists()) {
        await sharedDir.delete(recursive: true);
      }
    });

    final dbWin = AppDatabase(NativeDatabase.memory());
    final dbAnd = AppDatabase(NativeDatabase.memory());
    addTearDown(dbWin.close);
    addTearDown(dbAnd.close);

    // Pre-populate distinct device IDs so JSONL files live under events/win-dev & events/and-dev
    await dbWin.into(dbWin.appSettings).insert(
          AppSettingsCompanion.insert(
            deviceId: 'win-dev',
            syncFolderPath: const Value.absent(),
            updatedAt: 1000,
          ),
        );
    await dbAnd.into(dbAnd.appSettings).insert(
          AppSettingsCompanion.insert(
            deviceId: 'and-dev',
            syncFolderPath: const Value.absent(),
            updatedAt: 1000,
          ),
        );

    final syncWin = SyncCoordinator(db: dbWin);
    final syncAnd = SyncCoordinator(db: dbAnd);
    addTearDown(syncWin.dispose);
    addTearDown(syncAnd.dispose);

    await syncWin.setSyncFolder(sharedDir.path);
    await syncAnd.setSyncFolder(sharedDir.path);

    final tasksWin = TaskRepository(db: dbWin, sync: syncWin);
    final tasksAnd = TaskRepository(db: dbAnd, sync: syncAnd);
    final habitsWin = HabitRepository(db: dbWin, sync: syncWin);
    final habitsAnd = HabitRepository(db: dbAnd, sync: syncAnd);
    final goalsWin = GoalRepository(db: dbWin, sync: syncWin);
    final goalsAnd = GoalRepository(db: dbAnd, sync: syncAnd);
    final healthWin = HealthRepository(db: dbWin, sync: syncWin);
    final healthAnd = HealthRepository(db: dbAnd, sync: syncAnd);

    final today = LocalDate(2026, 11, 26);

    // Step 1: Windows creates shared entities across all modules, then syncs to Android
    final areaId = await tasksWin.createArea(name: 'Работа', colorToken: 'indigo');
    final sharedTaskId = await tasksWin.createTask(
      title: 'Исходный заголовок',
      areaId: areaId,
      scheduledDate: today,
    );
    final sub1Id = await tasksWin.addSubtask(taskId: sharedTaskId, title: 'Шаг 1');
    final sub2Id = await tasksWin.addSubtask(taskId: sharedTaskId, title: 'Шаг 2');
    final waterHabitId = await habitsWin.createHabit(
      name: 'Вода',
      habitType: HabitType.quantitative,
      targetValue: 2000,
      stepValue: 250,
      unit: 'мл',
      anchorDate: today,
    );
    final sharedGoalId = await goalsWin.createGoal(
      title: 'Стартовая цель',
      areaId: areaId,
      horizon: GoalHorizon.quarter,
      periodKey: '2026-Q4',
      startDate: today,
    );
    await goalsWin.linkEntity(
      goalId: sharedGoalId,
      targetType: EntityLinkType.habit,
      targetId: waterHabitId,
      weight: 2.0,
    );

    await syncAnd.syncNow();

    // Step 2: Concurrent offline edits on Windows and Android across all modules
    await tasksWin.patchTask(sharedTaskId, <String, Object?>{
      'title': 'Переименовано на ПК',
    });
    await tasksWin.deleteSubtask(sub1Id);
    final winTaskId = await tasksWin.createTask(
      title: 'Задача с Windows',
      isImportant: true,
    );
    await tasksWin.createSavedFilter(
      name: 'Важные с ПК',
      config: const TaskFilterConfig(isImportant: true),
    );
    final waterHabitWin = await (dbWin.select(dbWin.habits)
          ..where((h) => h.id.equals(waterHabitId)))
        .getSingle();
    await habitsWin.incrementQuantitativeDay(waterHabitWin, today);

    // Windows edits goal title, writes review wins, and logs weight + workout
    await goalsWin.updateGoal(sharedGoalId, <String, Object?>{
      'title': 'Цель обновлена с ПК',
    });
    await goalsWin.upsertReview(
      type: ReviewType.weekly,
      periodKey: GoalPeriodHelper.isoWeekKey(today),
      periodStart: today.startOfWeek,
      periodEnd: today.endOfWeek,
      winsMd: 'Закрыли ключевую задачу',
    );
    await healthWin.setWeight(today, 74.2);
    await healthWin.setWorkout(today, workoutFlag: true, workoutType: 'Силовая');

    // Android simultaneously edits different fields of the same Task, Goal, Review, and HealthLog
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await tasksAnd.patchTask(sharedTaskId, <String, Object?>{
      'status': TaskStatus.inProgress.value,
      'deadline': '2026-11-29',
    });
    final sub2And = await (dbAnd.select(dbAnd.subtasks)
          ..where((s) => s.id.equals(sub2Id)))
        .getSingle();
    await tasksAnd.toggleSubtask(sub2And);
    final andTaskId = await tasksAnd.createTask(
      title: 'Задача с Android',
      isUrgent: true,
    );
    final waterHabitAnd = await (dbAnd.select(dbAnd.habits)
          ..where((h) => h.id.equals(waterHabitId)))
        .getSingle();
    await habitsAnd.setQuantitativeValue(waterHabitAnd, today.subtractDays(1), 2000);

    await goalsAnd.updateGoal(sharedGoalId, <String, Object?>{
      'periodKey': '2026-Q4',
      'targetDate': '2026-12-31',
    });
    await goalsAnd.linkEntity(
      goalId: sharedGoalId,
      targetType: EntityLinkType.task,
      targetId: sharedTaskId,
    );
    await goalsAnd.upsertReview(
      type: ReviewType.weekly,
      periodKey: GoalPeriodHelper.isoWeekKey(today),
      periodStart: today.startOfWeek,
      periodEnd: today.endOfWeek,
      nextFocusMd: 'Фокус на сон и спорт',
      rating: 5,
      includeRating: true,
      status: ReviewStatus.completed,
    );
    await healthAnd.setSleep(today, sleepHours: 8.0, sleepQuality: 5);
    await healthAnd.setEnergy(today, 5);

    // Step 3: Syncthing delivers logs between devices -> both run syncNow()
    await syncWin.syncNow();
    await syncAnd.syncNow();

    // Verify identical tasks
    final winTasks = await (dbWin.select(dbWin.tasks)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final andTasks = await (dbAnd.select(dbAnd.tasks)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    expect(winTasks.length, 3);
    expect(andTasks.length, 3);

    final sharedWin = winTasks.firstWhere((t) => t.id == sharedTaskId);
    final sharedAnd = andTasks.firstWhere((t) => t.id == sharedTaskId);
    expect(sharedWin.title, 'Переименовано на ПК');
    expect(sharedAnd.title, 'Переименовано на ПК');
    expect(sharedWin.status, TaskStatus.inProgress.value);
    expect(sharedAnd.status, TaskStatus.inProgress.value);
    expect(sharedWin.deadline, '2026-11-29');
    expect(sharedAnd.deadline, '2026-11-29');
    expect(winTasks.any((t) => t.id == winTaskId), isTrue);
    expect(andTasks.any((t) => t.id == andTaskId), isTrue);

    // Verify subtasks
    final winSubs = await (dbWin.select(dbWin.subtasks)
          ..orderBy([(s) => OrderingTerm.asc(s.id)]))
        .get();
    final andSubs = await (dbAnd.select(dbAnd.subtasks)
          ..orderBy([(s) => OrderingTerm.asc(s.id)]))
        .get();
    expect(winSubs.map((s) => (s.id, s.isDone, s.deletedAt != null)),
        andSubs.map((s) => (s.id, s.isDone, s.deletedAt != null)));
    expect(winSubs.firstWhere((s) => s.id == sub1Id).deletedAt, isNotNull);
    expect(winSubs.firstWhere((s) => s.id == sub2Id).isDone, isTrue);

    // Verify habit logs
    final winLogs = await (dbWin.select(dbWin.habitLogs)
          ..orderBy([(l) => OrderingTerm.asc(l.id)]))
        .get();
    final andLogs = await (dbAnd.select(dbAnd.habitLogs)
          ..orderBy([(l) => OrderingTerm.asc(l.id)]))
        .get();
    expect(winLogs.length, 2);
    expect(andLogs.length, 2);
    for (var i = 0; i < winLogs.length; i++) {
      expect(winLogs[i].id, andLogs[i].id);
      expect(winLogs[i].status, andLogs[i].status);
      expect(winLogs[i].value, andLogs[i].value);
    }

    // Verify Goals + EntityLinks converged identically
    final winGoals = await dbWin.select(dbWin.goals).get();
    final andGoals = await dbAnd.select(dbAnd.goals).get();
    expect(winGoals.length, 1);
    expect(andGoals.length, 1);
    expect(winGoals.single.title, 'Цель обновлена с ПК');
    expect(andGoals.single.title, 'Цель обновлена с ПК');
    expect(winGoals.single.startDate, today.toIsoString());
    expect(andGoals.single.startDate, today.toIsoString());
    expect(winGoals.single.targetDate, '2026-12-31');
    expect(andGoals.single.targetDate, '2026-12-31');

    final winLinks = await (dbWin.select(dbWin.entityLinks)
          ..orderBy([(l) => OrderingTerm.asc(l.id)]))
        .get();
    final andLinks = await (dbAnd.select(dbAnd.entityLinks)
          ..orderBy([(l) => OrderingTerm.asc(l.id)]))
        .get();
    expect(winLinks.length, 2);
    expect(andLinks.length, 2);
    expect(winLinks.map((l) => l.id), andLinks.map((l) => l.id));
    expect(
      winLinks.firstWhere((l) => l.targetType == EntityLinkType.habit).weight,
      2.0,
    );
    expect(
      andLinks.firstWhere((l) => l.targetType == EntityLinkType.habit).weight,
      2.0,
    );

    // Verify Reviews converged identically (wins from Win + focus/rating from Android)
    final winReviews = await dbWin.select(dbWin.reviews).get();
    final andReviews = await dbAnd.select(dbAnd.reviews).get();
    expect(winReviews.length, 1);
    expect(andReviews.length, 1);
    expect(winReviews.single.winsMd, 'Закрыли ключевую задачу');
    expect(andReviews.single.winsMd, 'Закрыли ключевую задачу');
    expect(winReviews.single.nextFocusMd, 'Фокус на сон и спорт');
    expect(andReviews.single.nextFocusMd, 'Фокус на сон и спорт');
    expect(winReviews.single.rating, 5);
    expect(andReviews.single.rating, 5);
    expect(winReviews.single.status, 'completed');
    expect(andReviews.single.status, 'completed');

    // Verify HealthDailyLogs converged identically (weight+workout from Win + sleep+energy from Android)
    final winHealth = await dbWin.select(dbWin.healthDailyLogs).get();
    final andHealth = await dbAnd.select(dbAnd.healthDailyLogs).get();
    expect(winHealth.length, 1);
    expect(andHealth.length, 1);
    expect(winHealth.single.weightKg, 74.2);
    expect(andHealth.single.weightKg, 74.2);
    expect(winHealth.single.workoutFlag, isTrue);
    expect(andHealth.single.workoutFlag, isTrue);
    expect(winHealth.single.sleepHours, 8.0);
    expect(andHealth.single.sleepHours, 8.0);
    expect(winHealth.single.energy, 5);
    expect(andHealth.single.energy, 5);

    // Verify backups export Phase 4 tables too
    final jsonBackup = await syncWin.exportJson();
    final mdBackup = await syncWin.exportMarkdown();
    final jsonText = await jsonBackup.readAsString();
    final mdText = await mdBackup.readAsString();
    expect(jsonText, contains('Цель обновлена с ПК'));
    expect(jsonText, contains('healthDailyLogs'));
    expect(mdText, contains('## Цели'));
    expect(mdText, contains('## Обзоры (Ревью)'));
    expect(mdText, contains('## Здоровье и состояние'));
  });
}
