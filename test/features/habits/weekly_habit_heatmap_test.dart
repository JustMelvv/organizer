import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/habits/domain/habit_analytics.dart';

Habit _weeklyHabit({
  int targetPerWeek = 3,
  String anchorDate = '2026-01-01',
}) {
  return Habit(
    id: 'h-week',
    name: 'Спорт',
    icon: 'fitness_center',
    colorToken: 'sage',
    areaId: null,
    habitType: 'binary',
    scheduleType: 'times_per_week',
    targetPerWeek: targetPerWeek,
    weekdaysMask: null,
    intervalDays: null,
    anchorDate: anchorDate,
    timeOfDay: 'anytime',
    targetValue: null,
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

HabitLog _doneLog(LocalDate d) => HabitLog(
      id: 'h-week:${d.toIsoString()}',
      habitId: 'h-week',
      dateKey: d.toIsoString(),
      status: 'completed',
      value: 1.0,
      updatedAt: 1000,
      deletedAt: null,
    );

void main() {
  group('HabitAnalyticsEngine.quantizeIndividualLevel', () {
    test('maps partial and full ratios accurately without promoting 76-99% to 4', () {
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(0, 10), 0);
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(1, 2), 2);
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(2, 3), 3);
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(9, 10), 3);
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(10, 10), 4);
      expect(HabitAnalyticsEngine.quantizeIndividualLevel(12, 10), 4);
    });

    test('displayProgressPercent caps partial at 99 and full/over at 100', () {
      expect(HabitAnalyticsEngine.displayProgressPercent(actual: 0, target: 10), 0);
      expect(HabitAnalyticsEngine.displayProgressPercent(actual: 9.99, target: 10), 99);
      expect(HabitAnalyticsEngine.displayProgressPercent(actual: 10, target: 10), 100);
      expect(HabitAnalyticsEngine.displayProgressPercent(actual: 15, target: 10), 100);
    });
  });

  group('HabitAnalyticsEngine.buildWeeklyHabitHeatmap', () {
    test('generates 13 / 26 / 52 Monday-aligned weeks ending on current week', () {
      final today = LocalDate(2026, 5, 13); // Wednesday
      final h = _weeklyHabit(targetPerWeek: 3, anchorDate: '2026-04-01');
      final logs = <LocalDate, HabitLog>{
        LocalDate(2026, 5, 11): _doneLog(LocalDate(2026, 5, 11)), // Mon current wk
        LocalDate(2026, 5, 12): _doneLog(LocalDate(2026, 5, 12)), // Tue current wk
      };

      for (final weeks in <int>[13, 26, 52]) {
        final cells = HabitAnalyticsEngine.buildWeeklyHabitHeatmap(
          habit: h,
          logsByDate: logs,
          today: today,
          weeks: weeks,
        );
        expect(cells.length, weeks);
        expect(cells.last.isCurrent, isTrue);
        expect(cells.last.start.weekday, DateTime.monday);
        expect(cells.last.end.weekday, DateTime.sunday);
        expect(cells.last.done, 2);
        expect(cells.last.target, 3);
        expect(cells.last.level, 3); // 2/3 -> level 3
        expect(cells.first.isUnavailable, isTrue); // before anchor 2026-04-01
      }
    });

    test('supports 5-Monday month column mapping via (monday.day - 1) ~/ 7', () {
      // March 2026 has 5 Mondays: 2, 9, 16, 23, 30
      final mondays = <int>[2, 9, 16, 23, 30];
      final rows = mondays.map((d) => (LocalDate(2026, 3, d).day - 1) ~/ 7).toList();
      expect(rows, <int>[0, 1, 2, 3, 4]);
    });
  });
}
