import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/platform/notifications/notification_scheduler.dart';
import 'package:personal_os/platform/notifications/notification_service.dart';

Task _task({
  required String id,
  required String title,
  String status = 'todo',
  bool isEvent = false,
  String? scheduledDate,
  String? scheduledTime,
  String? deadline,
  String? reminderOffsetsJson,
}) {
  return Task(
    id: id,
    title: title,
    descriptionMd: null,
    areaId: null,
    projectId: null,
    sectionId: null,
    status: status,
    isImportant: false,
    isUrgent: false,
    suppressAutoUrgent: false,
    isEvent: isEvent,
    scheduledDate: scheduledDate,
    scheduledTime: scheduledTime,
    deadline: deadline,
    recurrenceJson: null,
    reminderOffsetsJson: reminderOffsetsJson,
    linkedHabitId: null,
    sortOrder: 'V',
    completedAt: null,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

Habit _habit({
  required String id,
  required String name,
  String habitType = 'binary',
  String scheduleType = 'daily',
  int? targetPerWeek,
  int? weekdaysMask,
  String anchorDate = '2026-11-01',
  String? reminderTime = '20:00',
  int? reminderWeekdaysMask,
  String? reminderDate,
  bool isArchived = false,
}) {
  return Habit(
    id: id,
    name: name,
    icon: 'check_circle',
    colorToken: 'sage',
    areaId: null,
    habitType: habitType,
    scheduleType: scheduleType,
    targetPerWeek: targetPerWeek,
    weekdaysMask: weekdaysMask,
    intervalDays: null,
    anchorDate: anchorDate,
    timeOfDay: 'evening',
    targetValue: null,
    stepValue: null,
    unit: null,
    reminderTime: reminderTime,
    reminderWeekdaysMask: reminderWeekdaysMask,
    reminderDate: reminderDate,
    sortOrder: 'V',
    isArchived: isArchived,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

HabitLog _log(String habitId, LocalDate date, {String status = 'completed'}) {
  return HabitLog(
    id: '$habitId:${date.toIsoString()}',
    habitId: habitId,
    dateKey: date.toIsoString(),
    status: status,
    value: 1.0,
    updatedAt: 1000,
    deletedAt: null,
  );
}

void main() {
  // Thursday 2026-11-26 at 10:00
  final now = DateTime(2026, 11, 26, 10, 0);
  final today = LocalDate(2026, 11, 26);

  group('NotificationPlanner', () {
    test('Windows catch-up retains due reminders when sync rebuilds the plan', () {
      final tasks = [
        _task(id: 'due', title: 'Только что наступила',
          scheduledDate: '2026-11-26', scheduledTime: '09:59'),
        _task(id: 'old', title: 'Давно прошла',
          scheduledDate: '2026-11-26', scheduledTime: '09:40'),
      ];
      final planned = NotificationPlanner.planUpcoming(
        tasks: tasks, habits: const [], logsByHabit: const {}, now: now,
        catchUpWindow: const Duration(minutes: 15),
      );
      expect(planned.map((r) => r.entityId), ['due']);
    });

    test('A recorded anti-habit relapse cancels reminder and daily digest', () {
      final habit = _habit(id: 'anti', name: 'Без сладкого', habitType: 'anti');
      final planned = NotificationPlanner.planUpcoming(
        tasks: const [], habits: [habit],
        logsByHabit: {'anti': {today: _log('anti', today, status: 'relapse')}},
        now: now, horizonDays: 1,
        dailyHabitsReminderEnabled: true, dailyHabitsReminderTime: '21:00',
      );
      expect(planned, isEmpty);
    });

    test('plans open tasks within 7 days and skips closed/past/out-of-window tasks',
        () {
      final tasks = <Task>[
        _task(
          id: 't-today-future',
          title: 'Созвон',
          scheduledDate: '2026-11-26',
          scheduledTime: '15:30',
        ),
        _task(
          id: 't-today-past',
          title: 'Утренний созвон',
          scheduledDate: '2026-11-26',
          scheduledTime: '09:00',
        ),
        _task(
          id: 't-closed',
          title: 'Уже сделано',
          status: 'done',
          scheduledDate: '2026-11-27',
          scheduledTime: '12:00',
        ),
        _task(
          id: 't-far',
          title: 'Через 10 дней',
          scheduledDate: '2026-12-06',
          scheduledTime: '12:00',
        ),
      ];

      final planned = NotificationPlanner.planUpcoming(
        tasks: tasks,
        habits: const <Habit>[],
        logsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        now: now,
      );

      expect(planned.length, 1);
      expect(planned.single.entityId, 't-today-future');
      expect(planned.single.localDateTime, DateTime(2026, 11, 26, 15, 30));
    });

    test('smart cancellation omits today reminder when habit is already completed (e.g. via Syncthing)',
        () {
      final habit = _habit(
        id: 'h-meditate',
        name: 'Медитация',
        reminderTime: '20:00',
      );

      final withoutTodayLog = NotificationPlanner.planUpcoming(
        tasks: const <Task>[],
        habits: <Habit>[habit],
        logsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        now: now,
        horizonDays: 3,
      );
      expect(
        withoutTodayLog.map((r) => r.date),
        <LocalDate>[today, today.addDays(1), today.addDays(2)],
      );

      // Synced log arrives for today -> today's reminder is cancelled, future days remain!
      final withSyncedLog = NotificationPlanner.planUpcoming(
        tasks: const <Task>[],
        habits: <Habit>[habit],
        logsByHabit: <String, Map<LocalDate, HabitLog>>{
          'h-meditate': <LocalDate, HabitLog>{
            today: _log('h-meditate', today),
          },
        },
        now: now,
        horizonDays: 3,
      );
      expect(
        withSyncedLog.map((r) => r.date),
        <LocalDate>[today.addDays(1), today.addDays(2)],
      );
    });

    test('respects specific_weekdays and times_per_week weekly target completion',
        () {
      // Mon (0) + Fri (4) -> 1 | 16 = 17
      final weekdayHabit = _habit(
        id: 'h-wd',
        name: 'Зал',
        scheduleType: 'specific_weekdays',
        weekdaysMask: 17,
        reminderTime: '18:00',
      );

      // 2x/week already satisfied on Mon & Tue -> skip Fri..Sun of current week, keep next week
      final weeklyHabit = _habit(
        id: 'h-tpw',
        name: 'Бег',
        scheduleType: 'times_per_week',
        targetPerWeek: 2,
        reminderTime: '19:00',
      );

      final planned = NotificationPlanner.planUpcoming(
        tasks: const <Task>[],
        habits: <Habit>[weekdayHabit, weeklyHabit],
        logsByHabit: <String, Map<LocalDate, HabitLog>>{
          'h-tpw': <LocalDate, HabitLog>{
            LocalDate(2026, 11, 23): _log('h-tpw', LocalDate(2026, 11, 23)),
            LocalDate(2026, 11, 24): _log('h-tpw', LocalDate(2026, 11, 24)),
          },
        },
        now: now,
        horizonDays: 7, // Thu Nov 26 .. Wed Dec 2
      );

      final wdDates = planned
          .where((r) => r.entityId == 'h-wd')
          .map((r) => r.date)
          .toList();
      // Fri Nov 27 & Mon Nov 30
      expect(wdDates, <LocalDate>[LocalDate(2026, 11, 27), LocalDate(2026, 11, 30)]);

      final tpwDates = planned
          .where((r) => r.entityId == 'h-tpw')
          .map((r) => r.date)
          .toList();
      // Current week (Nov 26..29) skipped because 2/2 already done; next week Mon..Wed scheduled
      expect(
        tpwDates,
        <LocalDate>[
          LocalDate(2026, 11, 30),
          LocalDate(2026, 12, 1),
          LocalDate(2026, 12, 2),
        ],
      );
    });

    test('expands multiple task reminder offsets, settings default, opt-out, and deadline fallback',
        () {
      final tasks = <Task>[
        // Inherits default [15, 60] around 15:30 -> 14:30 & 15:15
        _task(
          id: 't-default',
          title: 'По умолчанию',
          scheduledDate: '2026-11-26',
          scheduledTime: '15:30',
        ),
        // Custom multi offsets [0, 30] around 14:00 -> 13:30 & 14:00
        _task(
          id: 't-custom',
          title: 'Свои напоминания',
          scheduledDate: '2026-11-26',
          scheduledTime: '14:00',
          reminderOffsetsJson: '[0, 30]',
        ),
        // Explicitly disabled ('[]') -> 0 reminders
        _task(
          id: 't-off',
          title: 'Выключено',
          scheduledDate: '2026-11-26',
          scheduledTime: '16:00',
          reminderOffsetsJson: '[]',
        ),
        // Deadline-only without scheduledTime, explicit offsets [60] -> 09:00 - 60m = 08:00 next day
        _task(
          id: 't-dl',
          title: 'Дедлайн',
          deadline: '2026-11-27',
          reminderOffsetsJson: '[60]',
        ),
      ];

      final planned = NotificationPlanner.planUpcoming(
        tasks: tasks,
        habits: const <Habit>[],
        logsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        now: now,
        defaultTaskReminderOffsets: const <int>[15, 60],
      );

      final defaultTimes = planned
          .where((r) => r.entityId == 't-default')
          .map((r) => r.localDateTime)
          .toList()
        ..sort();
      expect(defaultTimes, <DateTime>[
        DateTime(2026, 11, 26, 14, 30),
        DateTime(2026, 11, 26, 15, 15),
      ]);

      final customTimes = planned
          .where((r) => r.entityId == 't-custom')
          .map((r) => r.localDateTime)
          .toList()
        ..sort();
      expect(customTimes, <DateTime>[
        DateTime(2026, 11, 26, 13, 30),
        DateTime(2026, 11, 26, 14, 0),
      ]);

      expect(planned.where((r) => r.entityId == 't-off'), isEmpty);

      final dlTimes = planned
          .where((r) => r.entityId == 't-dl')
          .map((r) => r.localDateTime)
          .toList();
      expect(dlTimes, <DateTime>[DateTime(2026, 11, 27, 8, 0)]);

      // All generated notification IDs must be unique across multi-offset reminders
      final ids = planned.map((r) => r.notificationId).toSet();
      expect(ids.length, planned.length);
    });

    test('supports custom habit reminder weekdays, specific date, digest & N-day task offset',
        () {
      // 2026-11-23 is Monday
      final monMorning = DateTime(2026, 11, 23, 8, 0);

      final maskHabit = _habit(
        id: 'h-mask',
        name: 'По дням',
        scheduleType: 'daily',
        reminderTime: '19:00',
        reminderWeekdaysMask: (1 << 1) | (1 << 3), // Tue & Thu only
      );
      final dateHabit = _habit(
        id: 'h-date',
        name: 'Точная дата',
        scheduleType: 'daily',
        reminderTime: '10:00',
        reminderDate: '2026-11-26',
      );
      final weeklyHabit = _habit(
        id: 'h-weekly',
        name: 'Раз в неделю',
        scheduleType: 'times_per_week',
        targetPerWeek: 1,
        reminderTime: null,
      );
      final nDayTask = _task(
        id: 't-3d',
        title: 'Подготовить отчёт',
        scheduledDate: '2026-11-27',
        scheduledTime: '12:00',
        reminderOffsetsJson: '[4320]', // 3 days before
      );

      final planned = NotificationPlanner.planUpcoming(
        tasks: <Task>[nDayTask],
        habits: <Habit>[maskHabit, dateHabit, weeklyHabit],
        logsByHabit: <String, Map<LocalDate, HabitLog>>{
          'h-mask': <LocalDate, HabitLog>{
            LocalDate(2026, 11, 23): _log('h-mask', LocalDate(2026, 11, 23)),
          },
          'h-date': <LocalDate, HabitLog>{
            LocalDate(2026, 11, 23): _log('h-date', LocalDate(2026, 11, 23)),
          },
        },
        now: monMorning,
        horizonDays: 5,
        dailyHabitsReminderEnabled: true,
        dailyHabitsReminderTime: '21:00',
      );

      // h-mask fires only on Tue (24) & Thu (26)
      expect(
        planned.where((r) => r.entityId == 'h-mask').map((r) => r.date),
        <LocalDate>[LocalDate(2026, 11, 24), LocalDate(2026, 11, 26)],
      );

      // h-date fires only on 2026-11-26
      expect(
        planned.where((r) => r.entityId == 'h-date').map((r) => r.date),
        <LocalDate>[LocalDate(2026, 11, 26)],
      );

      // Task offset 4320 min (3 days before Nov 27 12:00) -> Nov 24 12:00
      expect(
        planned
            .where((r) => r.entityId == 't-3d')
            .map((r) => r.localDateTime)
            .toList(),
        <DateTime>[DateTime(2026, 11, 24, 12, 0)],
      );

      // Daily digest: excluded on Mon (2026-11-23) because both daily habits completed,
      // present on Tue..Fri (excluding weeklyHabit which is times_per_week)
      final digests = planned
          .where((r) => r.kind == ReminderTargetKind.habitDigest)
          .toList();
      expect(
        digests.map((r) => r.date),
        <LocalDate>[
          LocalDate(2026, 11, 24),
          LocalDate(2026, 11, 25),
          LocalDate(2026, 11, 26),
          LocalDate(2026, 11, 27),
        ],
      );
      expect(digests.every((r) => !r.body.contains('Раз в неделю')), isTrue);
    });

    test('events use event kind and distinct "Событие наступило" notification copy',
        () {
      final now = DateTime(2026, 11, 28, 10, 0);
      final event = _task(
        id: 'ev-1',
        title: 'Созвон с командой',
        isEvent: true,
        scheduledDate: '2026-11-28',
        scheduledTime: '15:00',
        reminderOffsetsJson: '[0, 15]',
      );

      final planned = NotificationPlanner.planUpcoming(
        tasks: <Task>[event],
        habits: const <Habit>[],
        logsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        now: now,
        horizonDays: 2,
      );

      expect(planned.length, 2);
      expect(
        planned.every((r) => r.kind == ReminderTargetKind.event),
        isTrue,
      );
      expect(planned[0].body, 'Скоро событие (за 15 мин)');
      expect(planned[1].body, 'Событие наступило');
      expect(planned[1].payload, 'event:ev-1:2026-11-28');
    });

    test('parseMarkDonePayload supports Android and Windows actionId formats',
        () {
      expect(
        NotificationService.parseMarkDonePayload(
          actionId: 'mark_done',
          payload: 'task:abc:2026-12-09',
        ),
        'task:abc:2026-12-09',
      );
      expect(
        NotificationService.parseMarkDonePayload(
          actionId: 'mark_done:habit:xyz:2026-12-09',
          payload: 'mark_done:habit:xyz:2026-12-09',
        ),
        'habit:xyz:2026-12-09',
      );
      expect(
        NotificationService.parseMarkDonePayload(
          actionId: null,
          payload: 'task:abc:2026-12-09',
        ),
        isNull,
      );
    });
  });
}
