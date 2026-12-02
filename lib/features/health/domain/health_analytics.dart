import 'dart:math' as math;

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../habits/domain/habit_engine.dart';

/// Selectable health series for correlation charts.
enum HealthMetricKind {
  sleepHours('sleep_hours', 'Сон (ч)'),
  energy('energy', 'Энергия'),
  mood('mood', 'Настроение'),
  weightKg('weight_kg', 'Вес (кг)');

  final String value;
  final String label;

  const HealthMetricKind(this.value, this.label);
}

/// Aggregated period stats for Health & State.
class HealthPeriodSummary {
  final int loggedDays;
  final double? avgSleepHours;
  final double? avgSleepQuality;
  final double? avgMood;
  final double? avgEnergy;
  final double? latestWeightKg;
  final double? weightDeltaKg;
  final int workoutsCount;

  const HealthPeriodSummary({
    required this.loggedDays,
    required this.avgSleepHours,
    required this.avgSleepQuality,
    required this.avgMood,
    required this.avgEnergy,
    required this.latestWeightKg,
    required this.weightDeltaKg,
    required this.workoutsCount,
  });
}

/// Single day point combining health metrics and overall habit completion ratio.
class HealthDailyPoint {
  final LocalDate date;
  final double? sleepHours;
  final int? sleepQuality;
  final int? mood;
  final int? energy;
  final double? weightKg;
  final bool workoutFlag;
  final double? habitCompletionRatio; // 0.0..1.0, null if no habits due

  const HealthDailyPoint({
    required this.date,
    required this.sleepHours,
    required this.sleepQuality,
    required this.mood,
    required this.energy,
    required this.weightKg,
    required this.workoutFlag,
    required this.habitCompletionRatio,
  });

  double? metricValue(HealthMetricKind kind) => switch (kind) {
        HealthMetricKind.sleepHours => sleepHours,
        HealthMetricKind.energy => energy?.toDouble(),
        HealthMetricKind.mood => mood?.toDouble(),
        HealthMetricKind.weightKg => weightKg,
      };
}

/// Pearson correlation between a habit's daily completion and a health metric.
class HabitHealthCorrelation {
  final Habit habit;
  final int sampleCount;
  final double? sleepCorrelation;
  final double? energyCorrelation;
  final double? moodCorrelation;

  const HabitHealthCorrelation({
    required this.habit,
    required this.sampleCount,
    required this.sleepCorrelation,
    required this.energyCorrelation,
    required this.moodCorrelation,
  });
}

/// Full correlation report over a window (`14`, `30`, or `90` days).
class HealthCorrelationReport {
  final List<HealthDailyPoint> points;
  final double? overallSleepHabitCorr;
  final double? overallEnergyHabitCorr;
  final double? overallMoodHabitCorr;
  final double? habitRateGoodSleep; // sleep >= 7.5h
  final double? habitRateLowSleep; // sleep < 7.5h
  final double? habitRateWorkoutDay;
  final double? habitRateRestDay;
  final List<HabitHealthCorrelation> perHabit;

  const HealthCorrelationReport({
    required this.points,
    required this.overallSleepHabitCorr,
    required this.overallEnergyHabitCorr,
    required this.overallMoodHabitCorr,
    required this.habitRateGoodSleep,
    required this.habitRateLowSleep,
    required this.habitRateWorkoutDay,
    required this.habitRateRestDay,
    required this.perHabit,
  });
}

/// Pure analytics engine for daily health summaries and habit correlations.
abstract final class HealthAnalyticsEngine {
  static HealthPeriodSummary summarizePeriod({
    required Map<LocalDate, HealthDailyLog> logsByDate,
    required LocalDate today,
    required int days,
  }) {
    final start = today.subtractDays(days - 1);
    var loggedDays = 0;
    double sleepSum = 0;
    var sleepCount = 0;
    double sqSum = 0;
    var sqCount = 0;
    double moodSum = 0;
    var moodCount = 0;
    double energySum = 0;
    var energyCount = 0;
    var workoutsCount = 0;
    double? firstWeight;
    double? latestWeight;

    for (var d = start; d <= today; d = d.addDays(1)) {
      final log = logsByDate[d];
      if (log == null || log.deletedAt != null) continue;
      loggedDays++;
      if (log.sleepHours != null) {
        sleepSum += log.sleepHours!;
        sleepCount++;
      }
      if (log.sleepQuality != null) {
        sqSum += log.sleepQuality!;
        sqCount++;
      }
      if (log.mood != null) {
        moodSum += log.mood!;
        moodCount++;
      }
      if (log.energy != null) {
        energySum += log.energy!;
        energyCount++;
      }
      if (log.weightKg != null) {
        firstWeight ??= log.weightKg;
        latestWeight = log.weightKg;
      }
      if (log.workoutFlag) workoutsCount++;
    }

    final weightDelta = (firstWeight != null &&
            latestWeight != null &&
            firstWeight != latestWeight)
        ? latestWeight - firstWeight
        : (firstWeight != null && latestWeight != null ? 0.0 : null);

    return HealthPeriodSummary(
      loggedDays: loggedDays,
      avgSleepHours: sleepCount > 0 ? sleepSum / sleepCount : null,
      avgSleepQuality: sqCount > 0 ? sqSum / sqCount : null,
      avgMood: moodCount > 0 ? moodSum / moodCount : null,
      avgEnergy: energyCount > 0 ? energySum / energyCount : null,
      latestWeightKg: latestWeight,
      weightDeltaKg: weightDelta,
      workoutsCount: workoutsCount,
    );
  }

  static HealthCorrelationReport buildCorrelationReport({
    required Map<LocalDate, HealthDailyLog> healthLogsByDate,
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> habitLogsByHabit,
    required LocalDate today,
    required int days,
  }) {
    final start = today.subtractDays(days - 1);
    final points = <HealthDailyPoint>[];

    final sleepPairs = <(double, double)>[];
    final energyPairs = <(double, double)>[];
    final moodPairs = <(double, double)>[];

    final goodSleepRates = <double>[];
    final lowSleepRates = <double>[];
    final workoutRates = <double>[];
    final restRates = <double>[];

    for (var d = start; d <= today; d = d.addDays(1)) {
      final hl = healthLogsByDate[d];
      final activeHl = (hl != null && hl.deletedAt == null) ? hl : null;

      var due = 0;
      var done = 0;
      for (final h in habits) {
        if (h.deletedAt != null || h.isArchived) continue;
        final logs = habitLogsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
        final isDone = HabitEngine.isDayCompleted(h, logs[d]);
        final isDue = HabitEngine.isDueOn(habit: h, date: d, logsByDate: logs);
        if (isDue || isDone) {
          due++;
          if (isDone) done++;
        }
      }
      final habitRatio = due == 0 ? null : (done / due).clamp(0.0, 1.0);

      points.add(
        HealthDailyPoint(
          date: d,
          sleepHours: activeHl?.sleepHours,
          sleepQuality: activeHl?.sleepQuality,
          mood: activeHl?.mood,
          energy: activeHl?.energy,
          weightKg: activeHl?.weightKg,
          workoutFlag: activeHl?.workoutFlag ?? false,
          habitCompletionRatio: habitRatio,
        ),
      );

      if (activeHl != null && habitRatio != null) {
        if (activeHl.sleepHours != null) {
          sleepPairs.add((activeHl.sleepHours!, habitRatio));
          if (activeHl.sleepHours! >= 7.5) {
            goodSleepRates.add(habitRatio);
          } else {
            lowSleepRates.add(habitRatio);
          }
        }
        if (activeHl.energy != null) {
          energyPairs.add((activeHl.energy!.toDouble(), habitRatio));
        }
        if (activeHl.mood != null) {
          moodPairs.add((activeHl.mood!.toDouble(), habitRatio));
        }
        if (activeHl.workoutFlag) {
          workoutRates.add(habitRatio);
        } else {
          restRates.add(habitRatio);
        }
      }
    }

    final perHabit = <HabitHealthCorrelation>[];
    for (final h in habits) {
      if (h.deletedAt != null || h.isArchived) continue;
      final logs = habitLogsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
      final hSleep = <(double, double)>[];
      final hEnergy = <(double, double)>[];
      final hMood = <(double, double)>[];
      var samples = 0;

      for (var d = start; d <= today; d = d.addDays(1)) {
        final hl = healthLogsByDate[d];
        if (hl == null || hl.deletedAt != null) continue;
        final isDone = HabitEngine.isDayCompleted(h, logs[d]);
        final isDue = HabitEngine.isDueOn(habit: h, date: d, logsByDate: logs);
        if (!isDue && !isDone) continue;

        final y = isDone ? 1.0 : 0.0;
        samples++;
        if (hl.sleepHours != null) hSleep.add((hl.sleepHours!, y));
        if (hl.energy != null) hEnergy.add((hl.energy!.toDouble(), y));
        if (hl.mood != null) hMood.add((hl.mood!.toDouble(), y));
      }

      perHabit.add(
        HabitHealthCorrelation(
          habit: h,
          sampleCount: samples,
          sleepCorrelation: pearsonCorrelation(hSleep),
          energyCorrelation: pearsonCorrelation(hEnergy),
          moodCorrelation: pearsonCorrelation(hMood),
        ),
      );
    }

    perHabit.sort((a, b) {
      final aSleep = a.sleepCorrelation;
      final bSleep = b.sleepCorrelation;
      if (aSleep != null && bSleep != null) {
        final absCmp = bSleep.abs().compareTo(aSleep.abs());
        if (absCmp != 0) return absCmp;
        final valCmp = bSleep.compareTo(aSleep);
        if (valCmp != 0) return valCmp;
      } else if (aSleep != null) {
        return -1;
      } else if (bSleep != null) {
        return 1;
      }
      return a.habit.name.compareTo(b.habit.name);
    });

    return HealthCorrelationReport(
      points: points,
      overallSleepHabitCorr: pearsonCorrelation(sleepPairs),
      overallEnergyHabitCorr: pearsonCorrelation(energyPairs),
      overallMoodHabitCorr: pearsonCorrelation(moodPairs),
      habitRateGoodSleep: _avg(goodSleepRates),
      habitRateLowSleep: _avg(lowSleepRates),
      habitRateWorkoutDay: _avg(workoutRates),
      habitRateRestDay: _avg(restRates),
      perHabit: perHabit,
    );
  }

  /// Computes Pearson $r \in [-1, 1]$, returning `null` if `< 3` pairs or zero variance.
  static double? pearsonCorrelation(List<(double, double)> pairs) {
    if (pairs.length < 3) return null;
    final n = pairs.length;
    var sumX = 0.0;
    var sumY = 0.0;
    for (final p in pairs) {
      sumX += p.$1;
      sumY += p.$2;
    }
    final meanX = sumX / n;
    final meanY = sumY / n;

    var num = 0.0;
    var denX = 0.0;
    var denY = 0.0;
    for (final p in pairs) {
      final dx = p.$1 - meanX;
      final dy = p.$2 - meanY;
      num += dx * dy;
      denX += dx * dx;
      denY += dy * dy;
    }
    final denom = math.sqrt(denX * denY);
    if (denom <= 1e-9) return null;
    return (num / denom).clamp(-1.0, 1.0);
  }

  static double? _avg(List<double> values) {
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }
}
