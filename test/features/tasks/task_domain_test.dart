import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

Task _task({
  String id = 't-1',
  String status = 'todo',
  bool isImportant = false,
  bool isUrgent = false,
  bool suppressAutoUrgent = false,
  bool isEvent = false,
  String? scheduledDate,
  String? deadline,
  String? recurrenceJson,
}) {
  return Task(
    id: id,
    title: 'Задача',
    descriptionMd: null,
    areaId: null,
    projectId: null,
    sectionId: null,
    status: status,
    isImportant: isImportant,
    isUrgent: isUrgent,
    suppressAutoUrgent: suppressAutoUrgent,
    isEvent: isEvent,
    scheduledDate: scheduledDate,
    scheduledTime: null,
    deadline: deadline,
    recurrenceJson: recurrenceJson,
    reminderOffsetsJson: null,
    sortOrder: 'V',
    completedAt: null,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

void main() {
  group('TaskUrgencyHelper', () {
    final today = LocalDate(2026, 11, 26);

    test('triggers auto-urgency when deadline <= thresholdDays', () {
      final dueIn2Days = _task(deadline: '2026-11-28');
      final dueIn3Days = _task(deadline: '2026-11-29');
      final overdue = _task(deadline: '2026-11-25');

      expect(TaskUrgencyHelper.isAutoUrgent(dueIn2Days, today), isTrue);
      expect(TaskUrgencyHelper.isEffectiveUrgent(dueIn2Days, today), isTrue);
      expect(TaskUrgencyHelper.isAutoUrgent(dueIn3Days, today), isFalse);
      expect(TaskUrgencyHelper.isAutoUrgent(overdue, today), isTrue);
    });

    test('respects suppressAutoUrgent and closed status', () {
      final suppressed = _task(
        deadline: '2026-11-27',
        suppressAutoUrgent: true,
      );
      expect(TaskUrgencyHelper.isAutoUrgent(suppressed, today), isFalse);
      expect(TaskUrgencyHelper.isEffectiveUrgent(suppressed, today), isFalse);

      // Manual isUrgent still counts even if auto-urgent is suppressed
      final manualAndSuppressed = _task(
        deadline: '2026-11-27',
        isUrgent: true,
        suppressAutoUrgent: true,
      );
      expect(
        TaskUrgencyHelper.isEffectiveUrgent(manualAndSuppressed, today),
        isTrue,
      );

      final closed = _task(status: 'done', deadline: '2026-11-26');
      expect(TaskUrgencyHelper.isAutoUrgent(closed, today), isFalse);
    });
  });

  group('RecurrenceCalculator & TaskRepository', () {
    test('calculates calendar and after_completion dates accurately', () {
      // Calendar weekly Mon/Thu from Thu Nov 26 -> Mon Nov 30
      const weeklyRule = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.weekly,
        weekdays: <int>[1, 4],
      );
      final weeklyNext = RecurrenceCalculator.computeNext(
        rule: weeklyRule,
        currentScheduled: LocalDate(2026, 11, 26),
        currentDeadline: LocalDate(2026, 11, 28),
        completionDate: LocalDate(2026, 11, 26),
      );
      expect(weeklyNext.nextScheduled, LocalDate(2026, 11, 30));
      expect(weeklyNext.nextDeadline, LocalDate(2026, 12, 2));

      // Calendar monthly last day (-1)
      const lastDayRule = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.monthly,
        dayOfMonth: -1,
      );
      final febNext = RecurrenceCalculator.computeNext(
        rule: lastDayRule,
        currentScheduled: LocalDate(2026, 1, 31),
        currentDeadline: null,
        completionDate: LocalDate(2026, 1, 31),
      );
      expect(febNext.nextScheduled, LocalDate(2026, 2, 28));

      // After completion: scheduled Jan 10, actually completed Jan 15, +3 days -> Jan 18
      const afterRule = RecurrenceRule(
        mode: RecurrenceMode.afterCompletion,
        unit: RecurrenceUnit.daily,
        interval: 3,
      );
      final afterNext = RecurrenceCalculator.computeNext(
        rule: afterRule,
        currentScheduled: LocalDate(2026, 1, 10),
        currentDeadline: LocalDate(2026, 1, 12),
        completionDate: LocalDate(2026, 1, 15),
      );
      expect(afterNext.nextScheduled, LocalDate(2026, 1, 18));
      expect(afterNext.nextDeadline, LocalDate(2026, 1, 20));
    });

    test('completing recurring task records history, shifts dates, and resets subtasks', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final today = LocalDate(2026, 11, 26);
      final taskId = await repo.createTask(
        title: 'Оплатить счета',
        scheduledDate: today,
        deadline: today.addDays(2),
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.monthly,
        ),
      );
      final subId = await repo.addSubtask(taskId: taskId, title: 'Проверить сумму');
      final sub = await (db.select(db.subtasks)
            ..where((s) => s.id.equals(subId)))
          .getSingle();
      await repo.toggleSubtask(sub);

      final task = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      await repo.toggleTaskCompletion(task, today: today);

      final allTasks = await db.select(db.tasks).get();
      expect(allTasks.length, 2);

      final current = allTasks.firstWhere((t) => t.id == taskId);
      final history = allTasks.firstWhere((t) => t.id != taskId);

      expect(history.status, 'done');
      expect(history.recurrenceJson, isNull);

      expect(current.status, 'todo');
      expect(current.scheduledDate, '2026-12-26');
      expect(current.deadline, '2026-12-28');

      final resetSub = await (db.select(db.subtasks)
            ..where((s) => s.id.equals(subId)))
          .getSingle();
      expect(resetSub.isDone, isFalse);
    });

    test('fixed monthly anchor keeps 30 and 1 without drifting across Feb', () {
      const fixedRule = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.monthly,
        dayOfMonth: 30,
        deadlineDayOfMonth: 1,
        deadlineMonthOffset: 1,
        dateAnchor: RecurrenceDateAnchor.fixed,
      );
      // Jan 30 -> Feb 28 (clamped), deadline Feb 1 -> Mar 1
      final febCycle = RecurrenceCalculator.computeNext(
        rule: fixedRule,
        currentScheduled: LocalDate(2026, 1, 30),
        currentDeadline: LocalDate(2026, 2, 1),
        completionDate: LocalDate(2026, 2, 1),
      );
      expect(febCycle.nextScheduled, LocalDate(2026, 2, 28));
      expect(febCycle.nextDeadline, LocalDate(2026, 3, 1));

      // Next cycle from Feb 28 / Mar 1 snaps back to Mar 30 / Apr 1 (no drift!)
      final marCycle = RecurrenceCalculator.computeNext(
        rule: fixedRule,
        currentScheduled: febCycle.nextScheduled,
        currentDeadline: febCycle.nextDeadline,
        completionDate: LocalDate(2026, 2, 28),
      );
      expect(marCycle.nextScheduled, LocalDate(2026, 3, 30));
      expect(marCycle.nextDeadline, LocalDate(2026, 4, 1));
    });

    test('monthly 1st day of month option formats and computes next occurrence cleanly', () {
      const firstDayRule = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.monthly,
        dayOfMonth: 1,
        dateAnchor: RecurrenceDateAnchor.fixed,
      );
      expect(firstDayRule.formatRussian(), '1-й день месяца');

      final janToFeb = RecurrenceCalculator.computeNext(
        rule: firstDayRule,
        currentScheduled: LocalDate(2026, 1, 15),
        currentDeadline: null,
        completionDate: LocalDate(2026, 1, 15),
      );
      expect(janToFeb.nextScheduled, LocalDate(2026, 2, 1));

      final febToMar = RecurrenceCalculator.computeNext(
        rule: firstDayRule,
        currentScheduled: janToFeb.nextScheduled,
        currentDeadline: null,
        completionDate: LocalDate(2026, 2, 1),
      );
      expect(febToMar.nextScheduled, LocalDate(2026, 3, 1));

      // Deadline-only task with dayOfMonth: 1 also resolves to the 1st.
      final deadlineOnly = RecurrenceCalculator.computeNext(
        rule: firstDayRule,
        currentScheduled: null,
        currentDeadline: LocalDate(2026, 2, 28),
        completionDate: LocalDate(2026, 2, 28),
      );
      expect(deadlineOnly.nextScheduled, isNull);
      expect(deadlineOnly.nextDeadline, LocalDate(2026, 3, 1));
    });

    test('events cannot be completed and are excluded from inbox & auto-urgent', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final today = LocalDate(2026, 11, 26);
      final eventId = await repo.createTask(
        title: 'Концерт',
        scheduledDate: today,
        scheduledTime: '19:00',
        isEvent: true,
      );
      final ev = await (db.select(db.tasks)
            ..where((t) => t.id.equals(eventId)))
          .getSingle();

      expect(ev.isEvent, isTrue);
      expect(TaskViewPredicates.isInbox(ev), isFalse);
      expect(TaskUrgencyHelper.isAutoUrgent(ev, today), isFalse);

      await repo.toggleTaskCompletion(ev, today: today);
      final afterToggle = await (db.select(db.tasks)
            ..where((t) => t.id.equals(eventId)))
          .getSingle();
      expect(afterToggle.status, 'todo');
      expect(afterToggle.completedAt, isNull);
    });

    test('deleteArea, deleteProject, deleteSection, and resetAllData work cleanly', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final areaId = await repo.createArea(name: 'Работа', colorToken: 'violet');
      final projId = await repo.createProject(
        name: 'Релиз',
        colorToken: 'blue',
        areaId: areaId,
      );
      final secId = await repo.createSection(projectId: projId, name: 'QA');
      final taskId = await repo.createTask(
        title: 'Проверить сборку',
        areaId: areaId,
        projectId: projId,
        sectionId: secId,
      );

      await repo.deleteSection(secId);
      final afterSecDel = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(afterSecDel.sectionId, isNull);
      expect(afterSecDel.projectId, projId);

      await repo.deleteProject(projId);
      final afterProjDel = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(afterProjDel.projectId, isNull);

      await repo.deleteArea(areaId);
      final afterAreaDel = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(afterAreaDel.areaId, isNull);

      await sync.resetAllData();
      final remainingTasks = await db.select(db.tasks).get();
      expect(remainingTasks, isEmpty);
      final settings = await db.select(db.appSettings).get();
      expect(settings.length, 1);
    });
  });
}
