import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

void main() {
  late AppDatabase db;
  late SyncCoordinator sync;
  late TaskRepository repo;
  late Directory tempSyncDir;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempSyncDir = await Directory.systemTemp.createTemp('passed_events_test_');
    sync = SyncCoordinator(db: db);
    await sync.setSyncFolder(tempSyncDir.path);
    repo = TaskRepository(db: db, sync: sync);
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
    if (await tempSyncDir.exists()) {
      await tempSyncDir.delete(recursive: true);
    }
  });

  Future<Task> getTask(String id) {
    return (db.select(db.tasks)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<int> countAppliedEvents() async {
    final rows = await db.select(db.appliedEvents).get();
    return rows.length;
  }

  group('Passed event auto-completion & recurring rollover', () {
    test('a) non-recurring timed event before now completes; after now stays open', () async {
      final now = DateTime(2026, 11, 26, 14, 30);
      final today = LocalDate.fromDateTime(now);

      final pastId = await repo.createTask(
        title: 'Созвон в 14:00',
        isEvent: true,
        scheduledDate: today,
        scheduledTime: '14:00',
      );
      final exactId = await repo.createTask(
        title: 'Стендап в 14:30',
        isEvent: true,
        scheduledDate: today,
        scheduledTime: '14:30',
      );
      final futureId = await repo.createTask(
        title: 'Встреча в 15:00',
        isEvent: true,
        scheduledDate: today,
        scheduledTime: '15:00',
      );

      final changed = await repo.processPassedEvents(now: now);
      expect(changed, 2);

      final past = await getTask(pastId);
      expect(past.status, TaskStatus.done.value);
      expect(past.completedAt, now.millisecondsSinceEpoch);
      expect(past.completedByMemberId, isNull);

      final exact = await getTask(exactId);
      expect(exact.status, TaskStatus.done.value);
      expect(exact.completedAt, now.millisecondsSinceEpoch);

      final future = await getTask(futureId);
      expect(future.status, TaskStatus.todo.value);
      expect(future.completedAt, isNull);
    });

    test('b) non-recurring all-day event yesterday completes; today stays open', () async {
      final now = DateTime(2026, 11, 26, 23, 59);
      final today = LocalDate.fromDateTime(now);

      final yesterdayId = await repo.createTask(
        title: 'Конференция вчера',
        isEvent: true,
        scheduledDate: today.addDays(-1),
      );
      final todayAllDayId = await repo.createTask(
        title: 'День рождения сегодня',
        isEvent: true,
        scheduledDate: today,
      );
      final undatedId = await repo.createTask(
        title: 'Событие без даты',
        isEvent: true,
      );

      final changed = await repo.processPassedEvents(now: now);
      expect(changed, 1);

      final yesterday = await getTask(yesterdayId);
      expect(yesterday.status, TaskStatus.done.value);
      expect(yesterday.completedAt, now.millisecondsSinceEpoch);

      final todayAllDay = await getTask(todayAllDayId);
      expect(todayAllDay.status, TaskStatus.todo.value);
      expect(todayAllDay.completedAt, isNull);

      final undated = await getTask(undatedId);
      expect(undated.status, TaskStatus.todo.value);
      expect(undated.completedAt, isNull);
    });

    test('c) recurring event overdue by 1 occurrence advances immediately and preserves time & reminders', () async {
      final now = DateTime(2026, 11, 26, 10, 15);
      final today = LocalDate.fromDateTime(now);

      final id = await repo.createTask(
        title: 'Ежедневный созвон',
        isEvent: true,
        scheduledDate: today,
        scheduledTime: '10:00',
        reminderOffsetsJson: '[15,60]',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
        ),
      );

      final changed = await repo.processPassedEvents(now: now);
      expect(changed, 1);

      final updated = await getTask(id);
      expect(updated.status, TaskStatus.todo.value);
      expect(updated.scheduledDate, '2026-11-27');
      expect(updated.scheduledTime, '10:00');
      expect(updated.reminderOffsetsJson, '[15,60]');
      expect(updated.completedAt, isNull);
      expect(updated.completedByMemberId, isNull);
    });

    test('d) recurring event overdue by multiple occurrences advances to first unpassed occurrence', () async {
      // Overdue daily event at 18:00 when now is 10:00 -> should land on TODAY at 18:00.
      final morningNow = DateTime(2026, 11, 26, 10, 0);
      final dailyEveningId = await repo.createTask(
        title: 'Вечерняя тренировка',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 15),
        scheduledTime: '18:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
        ),
      );

      // Overdue daily event at 09:00 when now is 10:00 -> should land on TOMORROW at 09:00.
      final dailyMorningId = await repo.createTask(
        title: 'Утренний стендап',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 15),
        scheduledTime: '09:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
        ),
      );

      // Overdue weekly Mon/Thu event -> skips weeks to first future Mon/Thu.
      final weeklyId = await repo.createTask(
        title: 'Синк по Пн/Чт',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 2), // Monday
        scheduledTime: '12:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.weekly,
          weekdays: <int>[DateTime.monday, DateTime.thursday],
        ),
      );

      // Fixed monthly event starting Jan 31 with null dayOfMonth -> stays anchored to 31 (no Feb drift).
      final aprilNow = DateTime(2026, 4, 2, 12, 0);
      final monthlyId = await repo.createTask(
        title: 'Оплата аренды',
        isEvent: true,
        scheduledDate: LocalDate(2026, 1, 31),
        scheduledTime: '10:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.monthly,
          dateAnchor: RecurrenceDateAnchor.fixed,
        ),
      );

      final changedMorning = await repo.processPassedEvents(now: morningNow);
      expect(changedMorning, 4);

      final dailyEvening = await getTask(dailyEveningId);
      expect(dailyEvening.scheduledDate, '2026-11-26');
      expect(dailyEvening.scheduledTime, '18:00');
      expect(dailyEvening.status, TaskStatus.todo.value);

      final dailyMorning = await getTask(dailyMorningId);
      expect(dailyMorning.scheduledDate, '2026-11-27');
      expect(dailyMorning.scheduledTime, '09:00');
      expect(dailyMorning.status, TaskStatus.todo.value);

      // 2026-11-26 is Thursday; 12:00 > 10:00 so it lands on Thu 2026-11-26.
      final weekly = await getTask(weeklyId);
      expect(weekly.scheduledDate, '2026-11-26');
      expect(weekly.scheduledTime, '12:00');
      expect(weekly.status, TaskStatus.todo.value);

      // Anchored monthly event created on Jan 31 -> already jumped past Nov 26 to Nov 30 (no drift across Feb!).
      final monthly = await getTask(monthlyId);
      expect(monthly.scheduledDate, '2026-11-30');
      expect(monthly.status, TaskStatus.todo.value);
      expect(RecurrenceRule.tryParse(monthly.recurrenceJson)?.dayOfMonth, isNull);

      // Also verify an April 2 sweep with a fresh Jan 31 monthly event lands on Apr 30.
      final monthlyAprilId = await repo.createTask(
        title: 'Аренда (апрель)',
        isEvent: true,
        scheduledDate: LocalDate(2026, 1, 31),
        scheduledTime: '10:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.monthly,
          dateAnchor: RecurrenceDateAnchor.fixed,
        ),
      );
      await repo.processPassedEvents(now: aprilNow);
      final monthlyApril = await getTask(monthlyAprilId);
      expect(monthlyApril.scheduledDate, '2026-04-30');
      expect(monthlyApril.status, TaskStatus.todo.value);
      expect(
        RecurrenceRule.tryParse(monthlyApril.recurrenceJson)?.dayOfMonth,
        isNull,
      );
    });

    test('e) recurring event whose recurrence ended (until / count) is marked completed', () async {
      final now = DateTime(2026, 11, 26, 15, 0);

      // Until date exceeded on next step (current is Nov 26 10:00, until is Nov 26)
      final untilEndedId = await repo.createTask(
        title: 'Курс до 26 ноября',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 26),
        scheduledTime: '10:00',
        recurrence: RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          until: LocalDate(2026, 11, 26),
        ),
      );

      // Until date still allows next occurrence (Nov 27 <= Nov 28)
      final untilActiveId = await repo.createTask(
        title: 'Курс до 28 ноября',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 26),
        scheduledTime: '10:00',
        recurrence: RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          until: LocalDate(2026, 11, 28),
        ),
      );

      // Finite count = 1 (last occurrence passed) -> done
      final countOneId = await repo.createTask(
        title: 'Последняя лекция',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 26),
        scheduledTime: '10:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          count: 1,
        ),
      );

      // Finite count = 2, overdue by 3 days -> exhausted -> done
      final countExhaustedId = await repo.createTask(
        title: 'Две лекции в прошлом',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 23),
        scheduledTime: '10:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          count: 2,
        ),
      );

      // Finite count = 5, overdue by 2 occurrences (Nov 25, Nov 26) -> Nov 27 with count = 3
      final countRemainingId = await repo.createTask(
        title: 'Серия из 5 встреч',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 25),
        scheduledTime: '10:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
          count: 5,
        ),
      );

      final changed = await repo.processPassedEvents(now: now);
      expect(changed, 5);

      final untilEnded = await getTask(untilEndedId);
      expect(untilEnded.status, TaskStatus.done.value);
      expect(untilEnded.completedAt, now.millisecondsSinceEpoch);

      final untilActive = await getTask(untilActiveId);
      expect(untilActive.status, TaskStatus.todo.value);
      expect(untilActive.scheduledDate, '2026-11-27');

      final countOne = await getTask(countOneId);
      expect(countOne.status, TaskStatus.done.value);
      expect(countOne.completedAt, now.millisecondsSinceEpoch);

      final countExhausted = await getTask(countExhaustedId);
      expect(countExhausted.status, TaskStatus.done.value);
      expect(countExhausted.completedAt, now.millisecondsSinceEpoch);

      final countRemaining = await getTask(countRemainingId);
      expect(countRemaining.status, TaskStatus.todo.value);
      expect(countRemaining.scheduledDate, '2026-11-27');
      final nextRule = RecurrenceRule.tryParse(countRemaining.recurrenceJson);
      expect(nextRule?.count, 3);
    });

    test('f) non-event overdue tasks and closed/deleted events are NOT touched', () async {
      final now = DateTime(2026, 11, 26, 15, 0);

      final regularTaskId = await repo.createTask(
        title: 'Обычная просроченная задача',
        isEvent: false,
        scheduledDate: LocalDate(2026, 11, 20),
        scheduledTime: '09:00',
      );
      final recurringTaskId = await repo.createTask(
        title: 'Обычная повторяющаяся задача',
        isEvent: false,
        scheduledDate: LocalDate(2026, 11, 20),
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
        ),
      );
      final cancelledEventId = await repo.createTask(
        title: 'Отменённое событие',
        isEvent: true,
        status: TaskStatus.cancelled,
        scheduledDate: LocalDate(2026, 11, 20),
      );
      final deletedEventId = await repo.createTask(
        title: 'Удалённое событие',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 20),
      );
      await repo.deleteTask(deletedEventId);

      final eventsBefore = await countAppliedEvents();
      final changed = await repo.processPassedEvents(now: now);
      final eventsAfter = await countAppliedEvents();

      expect(changed, 0);
      expect(eventsAfter, eventsBefore);

      expect((await getTask(regularTaskId)).status, TaskStatus.todo.value);
      expect((await getTask(regularTaskId)).scheduledDate, '2026-11-20');
      expect((await getTask(recurringTaskId)).status, TaskStatus.todo.value);
      expect((await getTask(recurringTaskId)).scheduledDate, '2026-11-20');
      expect((await getTask(cancelledEventId)).status, TaskStatus.cancelled.value);
      expect((await getTask(deletedEventId)).status, TaskStatus.todo.value);
    });

    test('g) calling processPassedEvents twice is idempotent with zero duplicate writes/events', () async {
      final now = DateTime(2026, 11, 26, 15, 0);

      final singleId = await repo.createTask(
        title: 'Разовое событие',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 25),
      );
      final recurringId = await repo.createTask(
        title: 'Повторяющееся событие',
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 25),
        scheduledTime: '12:00',
        recurrence: const RecurrenceRule(
          mode: RecurrenceMode.calendar,
          unit: RecurrenceUnit.daily,
        ),
      );

      final firstRun = await repo.processPassedEvents(now: now);
      final eventsAfterFirst = await countAppliedEvents();
      final singleAfterFirst = await getTask(singleId);
      final recurringAfterFirst = await getTask(recurringId);

      expect(firstRun, 2);
      expect(singleAfterFirst.status, TaskStatus.done.value);
      expect(recurringAfterFirst.status, TaskStatus.todo.value);
      expect(recurringAfterFirst.scheduledDate, '2026-11-27');

      final secondRun = await repo.processPassedEvents(now: now);
      final eventsAfterSecond = await countAppliedEvents();
      final singleAfterSecond = await getTask(singleId);
      final recurringAfterSecond = await getTask(recurringId);

      expect(secondRun, 0);
      expect(eventsAfterSecond, eventsAfterFirst);
      expect(singleAfterSecond.updatedAt, singleAfterFirst.updatedAt);
      expect(recurringAfterSecond.updatedAt, recurringAfterFirst.updatedAt);
    });

    test('Multiwork passed event does not assign bogus actor attribution', () async {
      final projectId = await repo.createProject(name: 'Командный проект');
      await (db.update(db.projects)..where((p) => p.id.equals(projectId))).write(
        const ProjectsCompanion(
          isMultiwork: Value(true),
          ownerMemberId: Value('m-owner'),
          currentMemberId: Value('m-alice'),
          currentMemberNickname: Value('Алиса'),
        ),
      );

      final now = DateTime(2026, 11, 26, 15, 0);
      final eventId = await repo.createTask(
        title: 'Общий релиз',
        projectId: projectId,
        isEvent: true,
        scheduledDate: LocalDate(2026, 11, 26),
        scheduledTime: '12:00',
      );
      final logsBefore = await db.select(db.activityLogs).get();

      final changed = await repo.processPassedEvents(now: now);
      expect(changed, 1);

      final event = await getTask(eventId);
      expect(event.status, TaskStatus.done.value);
      expect(event.completedByMemberId, isNull);

      final logsAfter = await db.select(db.activityLogs).get();
      expect(logsAfter.length, logsBefore.length);
    });

    test('RecurrenceRule round-trips until and count cleanly and omits them when null', () {
      const plain = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.weekly,
      );
      expect(plain.toJson().containsKey('until'), isFalse);
      expect(plain.toJson().containsKey('count'), isFalse);

      final bounded = RecurrenceRule(
        mode: RecurrenceMode.calendar,
        unit: RecurrenceUnit.daily,
        interval: 2,
        until: LocalDate(2026, 12, 31),
        count: 4,
      );
      final parsed = RecurrenceRule.tryParse(bounded.toJsonString());
      expect(parsed, isNotNull);
      expect(parsed!.interval, 2);
      expect(parsed.until, LocalDate(2026, 12, 31));
      expect(parsed.count, 4);

      final decremented = parsed.copyWith(count: 3);
      expect(decremented.count, 3);
      expect(decremented.until, LocalDate(2026, 12, 31));
    });
  });
}
