import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/habits/domain/habit_engine.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';

Habit _habit({
  String id = 'h-1',
  String habitType = 'binary',
  String scheduleType = 'daily',
  int? targetPerWeek,
  int? weekdaysMask,
  int? intervalDays,
  String anchorDate = '2026-11-02', // Monday
  double? targetValue,
  String? reminderTime,
}) {
  return Habit(
    id: id,
    name: 'Тест',
    icon: 'check_circle',
    colorToken: 'sage',
    areaId: null,
    habitType: habitType,
    scheduleType: scheduleType,
    targetPerWeek: targetPerWeek,
    weekdaysMask: weekdaysMask,
    intervalDays: intervalDays,
    anchorDate: anchorDate,
    timeOfDay: 'anytime',
    targetValue: targetValue,
    stepValue: null,
    unit: null,
    reminderTime: reminderTime,
    reminderWeekdaysMask: null,
    reminderDate: null,
    sortOrder: 'V',
    isArchived: false,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

HabitLog _log(
  String habitId,
  LocalDate date, {
  String status = 'completed',
  double value = 1.0,
}) {
  return HabitLog(
    id: '$habitId:${date.toIsoString()}',
    habitId: habitId,
    dateKey: date.toIsoString(),
    status: status,
    value: value,
    updatedAt: 1000,
    deletedAt: null,
  );
}

void main() {
  group('times_per_week AT_RISK, WEEK_FAILED, and Sun->Mon week transition', () {
    final habit = _habit(
      scheduleType: 'times_per_week',
      targetPerWeek: 3,
      anchorDate: '2026-11-09',
    );
    // Week of 2026-11-23 (Mon) .. 2026-11-29 (Sun)
    final mon = LocalDate(2026, 11, 23);
    final tue = LocalDate(2026, 11, 24);
    final fri = LocalDate(2026, 11, 27);
    final sat = LocalDate(2026, 11, 28);
    final sun = LocalDate(2026, 11, 29);
    final nextMon = LocalDate(2026, 11, 30);

    test('Friday with 0/3 is AT_RISK (remaining 3 == daysLeft 3)', () {
      final eval = HabitEngine.evaluate(
        habit: habit,
        logsByDate: const <LocalDate, HabitLog>{},
        today: fri,
      );
      expect(eval.doneThisWeek, 0);
      expect(eval.riskState, HabitRiskState.atRisk);
    });

    test('Friday with 1/3 done earlier in week is onTrack (remaining 2 < daysLeft 3)', () {
      final eval = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{mon: _log(habit.id, mon)},
        today: fri,
      );
      expect(eval.doneThisWeek, 1);
      expect(eval.riskState, HabitRiskState.onTrack);
    });

    test('Saturday with 1/3 is AT_RISK, Saturday with 0/3 is WEEK_FAILED', () {
      final evalAtRisk = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{mon: _log(habit.id, mon)},
        today: sat,
      );
      expect(evalAtRisk.riskState, HabitRiskState.atRisk);

      final evalFailed = HabitEngine.evaluate(
        habit: habit,
        logsByDate: const <LocalDate, HabitLog>{},
        today: sat,
      );
      expect(evalFailed.riskState, HabitRiskState.weekFailed);
    });

    test('Sun -> Mon transition counts closed successful weeks without freezes', () {
      // Previous two weeks: 2026-11-09 (3/3), 2026-11-16 (3/3), 2026-11-23 (3/3)
      final logs = <LocalDate, HabitLog>{
        LocalDate(2026, 11, 9): _log(habit.id, LocalDate(2026, 11, 9)),
        LocalDate(2026, 11, 10): _log(habit.id, LocalDate(2026, 11, 10)),
        LocalDate(2026, 11, 11): _log(habit.id, LocalDate(2026, 11, 11)),
        LocalDate(2026, 11, 16): _log(habit.id, LocalDate(2026, 11, 16)),
        LocalDate(2026, 11, 17): _log(habit.id, LocalDate(2026, 11, 17)),
        LocalDate(2026, 11, 18): _log(habit.id, LocalDate(2026, 11, 18)),
        mon: _log(habit.id, mon),
        tue: _log(habit.id, tue),
        sun: _log(habit.id, sun),
      };

      final onSunday = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: sun,
      );
      expect(onSunday.doneThisWeek, 3);
      expect(onSunday.currentStreak, 3);
      expect(onSunday.riskState, HabitRiskState.completedToday);

      // Next Monday resets doneThisWeek to 0, keeps 3-week streak from closed weeks
      final onMonday = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: nextMon,
      );
      expect(onMonday.doneThisWeek, 0);
      expect(onMonday.currentStreak, 3);
      expect(onMonday.riskState, HabitRiskState.onTrack);

      // If last week had only 2/3, streak strictly resets to 0 (no freeze)
      logs.remove(sun);
      final brokenOnMonday = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: nextMon,
      );
      expect(brokenOnMonday.currentStreak, 0);
      expect(brokenOnMonday.bestStreak, 2);
    });
  });

  group('Streaks across daily, specific_weekdays, every_n_days, quantitative, anti', () {
    test('daily streak and evening AT_RISK threshold (19:00 and reminderTime)', () {
      final habit = _habit(anchorDate: '2026-11-20', reminderTime: '18:30');
      final today = LocalDate(2026, 11, 26);
      final logs = <LocalDate, HabitLog>{
        LocalDate(2026, 11, 24): _log(habit.id, LocalDate(2026, 11, 24)),
        LocalDate(2026, 11, 25): _log(habit.id, LocalDate(2026, 11, 25)),
      };

      final morning = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: today,
        currentMinutesOfDay: 10 * 60,
      );
      expect(morning.currentStreak, 2);
      expect(morning.riskState, HabitRiskState.onTrack);

      final evening = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: today,
        currentMinutesOfDay: 18 * 60 + 30,
      );
      expect(evening.riskState, HabitRiskState.atRisk);
    });

    test('specific_weekdays skips unscheduled days without breaking streak', () {
      // Mon(0), Wed(2), Fri(4) => 0x15
      final habit = _habit(
        scheduleType: 'specific_weekdays',
        weekdaysMask: 0x15,
        anchorDate: '2026-11-23',
      );
      final mon = LocalDate(2026, 11, 23);
      final wed = LocalDate(2026, 11, 25);
      final fri = LocalDate(2026, 11, 27);

      final eval = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          mon: _log(habit.id, mon),
          wed: _log(habit.id, wed),
          fri: _log(habit.id, fri),
        },
        today: fri,
      );
      expect(eval.currentStreak, 3);
      expect(eval.isDueToday, isTrue);

      // Thursday is not scheduled
      final thu = LocalDate(2026, 11, 26);
      final evalThu = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          mon: _log(habit.id, mon),
          wed: _log(habit.id, wed),
        },
        today: thu,
        currentMinutesOfDay: 22 * 60,
      );
      expect(evalThu.isDueToday, isFalse);
      expect(evalThu.riskState, HabitRiskState.onTrack);
      expect(evalThu.currentStreak, 2);
    });

    test('every_n_days enforces sliding window without freezes', () {
      final habit = _habit(
        scheduleType: 'every_n_days',
        intervalDays: 2,
        anchorDate: '2026-11-20',
      );
      final d1 = LocalDate(2026, 11, 20);
      final d2 = LocalDate(2026, 11, 22);
      final d3 = LocalDate(2026, 11, 24);

      final evalOk = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          d1: _log(habit.id, d1),
          d2: _log(habit.id, d2),
          d3: _log(habit.id, d3),
        },
        today: LocalDate(2026, 11, 26),
      );
      expect(evalOk.currentStreak, 3);
      expect(evalOk.isDueToday, isTrue);

      // On Nov 27 (3 days since Nov 24 > interval 2), streak breaks!
      final evalBroken = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          d1: _log(habit.id, d1),
          d2: _log(habit.id, d2),
          d3: _log(habit.id, d3),
        },
        today: LocalDate(2026, 11, 27),
      );
      expect(evalBroken.currentStreak, 0);
      expect(evalBroken.bestStreak, 3);
    });

    test('quantitative habit counts partial as incomplete and full target as completed', () {
      final habit = _habit(
        habitType: 'quantitative',
        targetValue: 2000,
        anchorDate: '2026-11-25',
      );
      final today = LocalDate(2026, 11, 26);

      final partial = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          today: _log(habit.id, today, status: 'partial', value: 1500),
        },
        today: today,
      );
      expect(partial.isCompletedToday, isFalse);
      expect(partial.currentStreak, 0);

      final complete = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          today: _log(habit.id, today, status: 'completed', value: 2000),
        },
        today: today,
      );
      expect(complete.isCompletedToday, isTrue);
      expect(complete.currentStreak, 1);
    });

    test('anti habit relapse strictly resets current streak to 0', () {
      final habit = _habit(
        habitType: 'anti',
        anchorDate: '2026-11-23',
      );
      final d1 = LocalDate(2026, 11, 23);
      final d2 = LocalDate(2026, 11, 24);
      final d3 = LocalDate(2026, 11, 25);
      final today = LocalDate(2026, 11, 26);

      final logs = <LocalDate, HabitLog>{
        d1: _log(habit.id, d1, status: 'completed'),
        d2: _log(habit.id, d2, status: 'completed'),
        d3: _log(habit.id, d3, status: 'completed'),
        today: _log(habit.id, today, status: 'relapse', value: 0),
      };

      final eval = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: today,
      );
      expect(eval.isCompletedToday, isFalse);
      expect(eval.currentStreak, 0);
      expect(eval.bestStreak, 3);
    });

    test('anti habit with weekly allowance tolerates up to targetPerWeek relapses',
        () {
      // Allow up to 2 relapses per week (Monday-Sunday)
      final habit = _habit(
        habitType: 'anti',
        scheduleType: 'times_per_week',
        targetPerWeek: 2,
        anchorDate: '2026-11-16', // Previous week Monday
      );
      final wed = LocalDate(2026, 11, 25);
      final thu = LocalDate(2026, 11, 26);

      // 1 relapse -> strictly under limit (onTrack, currentStreak 1 prev week)
      final oneRelapse = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          wed: _log(habit.id, wed, status: 'relapse', value: 0),
        },
        today: thu,
      );
      expect(oneRelapse.isAntiWeeklyLimit, isTrue);
      expect(oneRelapse.relapsesThisWeek, 1);
      expect(oneRelapse.riskState, HabitRiskState.onTrack);
      expect(oneRelapse.currentStreak, greaterThanOrEqualTo(1));

      // 2 relapses -> reached allowance (atRisk)
      final twoRelapses = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          wed: _log(habit.id, wed, status: 'relapse', value: 0),
          thu: _log(habit.id, thu, status: 'relapse', value: 0),
        },
        today: thu,
      );
      expect(twoRelapses.relapsesThisWeek, 2);
      expect(twoRelapses.riskState, HabitRiskState.atRisk);

      // 3 relapses -> exceeded allowance (weekFailed, currentStreak == 0)
      final tue = LocalDate(2026, 11, 24);
      final threeRelapses = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          tue: _log(habit.id, tue, status: 'relapse', value: 0),
          wed: _log(habit.id, wed, status: 'relapse', value: 0),
          thu: _log(habit.id, thu, status: 'relapse', value: 0),
        },
        today: thu,
      );
      expect(threeRelapses.relapsesThisWeek, 3);
      expect(threeRelapses.riskState, HabitRiskState.weekFailed);
      expect(threeRelapses.currentStreak, 0);
    });

    test('times_per_week highlights atRisk on Saturday/Sunday when remaining > 0',
        () {
      final habit = _habit(
        scheduleType: 'times_per_week',
        targetPerWeek: 1,
        anchorDate: '2026-11-23',
      );
      final sat = LocalDate(2026, 11, 28); // Saturday
      final sun = LocalDate(2026, 11, 29); // Sunday

      final onSaturday = HabitEngine.evaluate(
        habit: habit,
        logsByDate: const <LocalDate, HabitLog>{},
        today: sat,
      );
      expect(onSaturday.riskState, HabitRiskState.atRisk);

      final onSundayDone = HabitEngine.evaluate(
        habit: habit,
        logsByDate: <LocalDate, HabitLog>{
          sun: _log(habit.id, sun),
        },
        today: sun,
      );
      expect(onSundayDone.riskState, HabitRiskState.completedToday);
    });

    test('compareByFrequency orders habits from highest to lowest weekly frequency',
        () {
      final weeklyOnce = _habit(
        id: 'weekly-1',
        scheduleType: 'times_per_week',
        targetPerWeek: 1,
      );
      final weeklyThree = _habit(
        id: 'weekly-3',
        scheduleType: 'times_per_week',
        targetPerWeek: 3,
      );
      final everyTwo = _habit(
        id: 'every-2',
        scheduleType: 'every_n_days',
        intervalDays: 2,
      );
      final weekdaysThree = _habit(
        id: 'weekdays-3',
        scheduleType: 'specific_weekdays',
        weekdaysMask: (1 << 0) | (1 << 2) | (1 << 4),
      );
      final daily = _habit(
        id: 'daily',
        scheduleType: 'daily',
      );

      final sorted = <Habit>[
        weeklyOnce,
        everyTwo,
        weeklyThree,
        weekdaysThree,
        daily,
      ]..sort(HabitEngine.compareByFrequency);

      expect(
        sorted.map((h) => h.id).toList(),
        <String>['daily', 'every-2', 'weekdays-3', 'weekly-3', 'weekly-1'],
      );
    });
  });
}
