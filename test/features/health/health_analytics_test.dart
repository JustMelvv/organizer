import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/health/domain/health_analytics.dart';

HealthDailyLog _healthLog(
  LocalDate date, {
  double? sleepHours,
  int? sleepQuality,
  int? mood,
  int? energy,
  double? weightKg,
  bool workoutFlag = false,
}) {
  return HealthDailyLog(
    dateKey: date.toIsoString(),
    sleepHours: sleepHours,
    sleepQuality: sleepQuality,
    mood: mood,
    energy: energy,
    weightKg: weightKg,
    workoutFlag: workoutFlag,
    workoutType: workoutFlag ? 'Силовая' : null,
    notesMd: null,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

Habit _habit(String id, LocalDate anchor) => Habit(
      id: id,
      name: id,
      icon: 'check_circle',
      colorToken: 'sage',
      areaId: null,
      habitType: 'binary',
      scheduleType: 'daily',
      targetPerWeek: null,
      weekdaysMask: null,
      intervalDays: null,
      anchorDate: anchor.toIsoString(),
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

HabitLog _habitLog(String habitId, LocalDate date) => HabitLog(
      id: '$habitId:${date.toIsoString()}',
      habitId: habitId,
      dateKey: date.toIsoString(),
      status: 'completed',
      value: 1.0,
      updatedAt: 1000,
      deletedAt: null,
    );

void main() {
  final today = LocalDate(2026, 11, 26);

  group('HealthAnalyticsEngine.pearsonCorrelation', () {
    test('handles positive, negative, insufficient (<3), and zero-variance inputs', () {
      expect(
        HealthAnalyticsEngine.pearsonCorrelation(const <(double, double)>[
          (1, 10),
          (2, 20),
        ]),
        isNull,
      );
      expect(
        HealthAnalyticsEngine.pearsonCorrelation(const <(double, double)>[
          (5, 1),
          (5, 0),
          (5, 1),
        ]),
        isNull,
      );
      expect(
        HealthAnalyticsEngine.pearsonCorrelation(const <(double, double)>[
          (6, 0.2),
          (7, 0.5),
          (8, 0.8),
        ]),
        closeTo(1.0, 1e-6),
      );
      expect(
        HealthAnalyticsEngine.pearsonCorrelation(const <(double, double)>[
          (6, 0.9),
          (7, 0.6),
          (8, 0.3),
        ]),
        closeTo(-1.0, 1e-6),
      );
    });
  });

  group('HealthAnalyticsEngine period summary & correlation report', () {
    test('computes period averages, weight delta, sleep split, and workout comparison', () {
      final d3 = today.subtractDays(3);
      final d2 = today.subtractDays(2);
      final d1 = today.subtractDays(1);

      final healthLogs = <LocalDate, HealthDailyLog>{
        d3: _healthLog(d3, sleepHours: 6.0, mood: 3, energy: 2, weightKg: 76.0),
        d2: _healthLog(d2, sleepHours: 6.5, mood: 3, energy: 3, weightKg: 75.5),
        d1: _healthLog(
          d1,
          sleepHours: 8.0,
          mood: 5,
          energy: 5,
          weightKg: 75.0,
          workoutFlag: true,
        ),
        today: _healthLog(
          today,
          sleepHours: 8.5,
          mood: 5,
          energy: 5,
          weightKg: 74.8,
          workoutFlag: true,
        ),
      };

      final summary = HealthAnalyticsEngine.summarizePeriod(
        logsByDate: healthLogs,
        today: today,
        days: 7,
      );
      expect(summary.loggedDays, 4);
      expect(summary.avgSleepHours, closeTo(7.25, 1e-6));
      expect(summary.latestWeightKg, 74.8);
      expect(summary.weightDeltaKg, closeTo(-1.2, 1e-6));
      expect(summary.workoutsCount, 2);

      final habit = _habit('h1', d3);
      final habitLogs = <String, Map<LocalDate, HabitLog>>{
        'h1': <LocalDate, HabitLog>{
          d1: _habitLog('h1', d1),
          today: _habitLog('h1', today),
        },
      };

      final report = HealthAnalyticsEngine.buildCorrelationReport(
        healthLogsByDate: healthLogs,
        habits: <Habit>[habit],
        habitLogsByHabit: habitLogs,
        today: today,
        days: 7,
      );

      expect(report.points.length, 7);
      expect(report.habitRateGoodSleep, closeTo(1.0, 1e-6));
      expect(report.habitRateLowSleep, closeTo(0.0, 1e-6));
      expect(report.habitRateWorkoutDay, closeTo(1.0, 1e-6));
      expect(report.habitRateRestDay, closeTo(0.0, 1e-6));
      expect(report.overallSleepHabitCorr, greaterThan(0.9));
      expect(report.perHabit.single.sleepCorrelation, greaterThan(0.9));
    });
  });
}
