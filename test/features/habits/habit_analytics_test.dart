import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/habits/domain/habit_analytics.dart';

Habit _habit({
  required String id,
  String name = 'Привычка',
  String habitType = 'binary',
  String scheduleType = 'daily',
  int? targetPerWeek,
  int? weekdaysMask,
  int? intervalDays,
  String anchorDate = '2026-09-01',
  String? areaId,
  double? targetValue,
}) {
  return Habit(
    id: id,
    name: name,
    icon: 'check_circle',
    colorToken: 'sage',
    areaId: areaId,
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
    reminderTime: null,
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
  final today = LocalDate(2026, 11, 26); // Thursday

  group('HabitAnalyticsEngine 7 / 30 / 90 day rates', () {
    test('daily habit anchored 10 days ago calculates exact 7/30/90 rates', () {
      // Anchor 2026-11-17 -> 10 days up to 2026-11-26
      final h = _habit(id: 'h-daily', anchorDate: '2026-11-17');
      final logs = <LocalDate, HabitLog>{
        for (var i = 0; i < 5; i++)
          today.subtractDays(i): _log('h-daily', today.subtractDays(i)),
      };

      final r7 = HabitAnalyticsEngine.computePeriodRate(
        habit: h,
        logsByDate: logs,
        today: today,
        days: 7,
      );
      expect(r7.completed, 5);
      expect(r7.due, 7);
      expect(r7.percent, 71);

      final r30 = HabitAnalyticsEngine.computePeriodRate(
        habit: h,
        logsByDate: logs,
        today: today,
        days: 30,
      );
      expect(r30.completed, 5);
      expect(r30.due, 10);
      expect(r30.percent, 50);

      final r90 = HabitAnalyticsEngine.computePeriodRate(
        habit: h,
        logsByDate: logs,
        today: today,
        days: 90,
      );
      expect(r90.completed, 5);
      expect(r90.due, 10);
      expect(r90.percent, 50);
    });

    test('specific_weekdays only counts scheduled weekdays in denominator', () {
      // Mon (bit 0) + Wed (bit 2) + Fri (bit 4) = 1 | 4 | 16 = 21
      final h = _habit(
        id: 'h-wd',
        scheduleType: 'specific_weekdays',
        weekdaysMask: 21,
        anchorDate: '2026-11-01',
      );
      // In last 7 days ending Thu 2026-11-26:
      // Fri 20, Mon 23, Wed 25 -> 3 due days
      final logs = <LocalDate, HabitLog>{
        LocalDate(2026, 11, 23): _log('h-wd', LocalDate(2026, 11, 23)),
        LocalDate(2026, 11, 25): _log('h-wd', LocalDate(2026, 11, 25)),
        // Bonus Tuesday does not inflate due count
        LocalDate(2026, 11, 24): _log('h-wd', LocalDate(2026, 11, 24)),
      };

      final r7 = HabitAnalyticsEngine.computePeriodRate(
        habit: h,
        logsByDate: logs,
        today: today,
        days: 7,
      );
      expect(r7.due, 3);
      expect(r7.completed, 2);
      expect(r7.percent, 67);
    });

    test('times_per_week caps completed per week and handles active partial week',
        () {
      // 3x/week starting Monday 2026-11-16
      final h = _habit(
        id: 'h-tpw',
        scheduleType: 'times_per_week',
        targetPerWeek: 3,
        anchorDate: '2026-11-16',
      );
      final logs = <LocalDate, HabitLog>{
        // Week 1 (Nov 16..22): completed 4 times -> capped at 3/3
        LocalDate(2026, 11, 16): _log('h-tpw', LocalDate(2026, 11, 16)),
        LocalDate(2026, 11, 17): _log('h-tpw', LocalDate(2026, 11, 17)),
        LocalDate(2026, 11, 18): _log('h-tpw', LocalDate(2026, 11, 18)),
        LocalDate(2026, 11, 19): _log('h-tpw', LocalDate(2026, 11, 19)),
        // Week 2 (Nov 23..26 Thu, 4 days elapsed): completed 3 times -> 3/3!
        LocalDate(2026, 11, 23): _log('h-tpw', LocalDate(2026, 11, 23)),
        LocalDate(2026, 11, 24): _log('h-tpw', LocalDate(2026, 11, 24)),
        LocalDate(2026, 11, 26): _log('h-tpw', LocalDate(2026, 11, 26)),
      };

      final r30 = HabitAnalyticsEngine.computePeriodRate(
        habit: h,
        logsByDate: logs,
        today: today,
        days: 30,
      );
      expect(r30.completed, 6);
      expect(r30.due, 6);
      expect(r30.percent, 100);
    });
  });

  group('Heatmaps & GlobalHabitsAnalytics', () {
    test('quantizes quantitative partial progress and anti-habit relapse', () {
      final quant = _habit(
        id: 'h-q',
        habitType: 'quantitative',
        targetValue: 2000,
        anchorDate: '2026-11-01',
      );
      final cells = HabitAnalyticsEngine.buildHabitHeatmap(
        habit: quant,
        logsByDate: <LocalDate, HabitLog>{
          today.subtractDays(2): _log(
            'h-q',
            today.subtractDays(2),
            status: 'partial',
            value: 500, // 25% -> level 1
          ),
          today.subtractDays(1): _log(
            'h-q',
            today.subtractDays(1),
            status: 'partial',
            value: 1000, // 50% -> level 2
          ),
          today: _log(
            'h-q',
            today,
            status: 'completed',
            value: 2000, // 100% -> level 4
          ),
        },
        today: today,
        weeks: 4,
      );

      final byDate = <LocalDate, HeatmapCellData>{
        for (final c in cells) c.date: c,
      };
      expect(byDate[today.subtractDays(2)]!.level, 1);
      expect(byDate[today.subtractDays(1)]!.level, 2);
      expect(byDate[today]!.level, 4);

      final anti = _habit(
        id: 'h-a',
        habitType: 'anti',
        anchorDate: '2026-11-01',
      );
      final antiCells = HabitAnalyticsEngine.buildHabitHeatmap(
        habit: anti,
        logsByDate: <LocalDate, HabitLog>{
          today: _log('h-a', today, status: 'relapse', value: 0),
        },
        today: today,
        weeks: 2,
      );
      final todayAnti = antiCells.firstWhere((c) => c.date == today);
      expect(todayAnti.isRelapse, isTrue);
      expect(todayAnti.level, 0);
    });

    test('computes global area stability breakdown and ranking order', () {
      const areaHealth = Area(
        id: 'a-health',
        name: 'Здоровье',
        icon: 'favorite',
        colorToken: 'sage',
        sortOrder: 'V',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );

      final h1 = _habit(
        id: 'h1',
        name: 'Сильная',
        areaId: 'a-health',
        anchorDate: today.subtractDays(6).toIsoString(),
      );
      final h2 = _habit(
        id: 'h2',
        name: 'Проседающая',
        anchorDate: today.subtractDays(6).toIsoString(),
      );

      final logsByHabit = <String, Map<LocalDate, HabitLog>>{
        'h1': <LocalDate, HabitLog>{
          for (var i = 0; i < 7; i++)
            today.subtractDays(i): _log('h1', today.subtractDays(i)),
        },
        'h2': <LocalDate, HabitLog>{
          today: _log('h2', today),
        },
      };

      final global = HabitAnalyticsEngine.computeGlobalAnalytics(
        habits: <Habit>[h2, h1],
        logsByHabit: logsByHabit,
        areas: const <Area>[areaHealth],
        today: today,
      );

      expect(global.ranking.first.habit.id, 'h1');
      expect(global.ranking.last.habit.id, 'h2');
      expect(global.byArea.length, 2);
      expect(global.byArea.first.area?.id, 'a-health');
      expect(global.byArea.first.percent, 100);
      expect(global.perfectDays90, 1);
    });
  });
}
