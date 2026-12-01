import 'dart:math' as math;

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import 'habit_engine.dart';
import 'habit_models.dart';

/// Adherence rate for a rolling time window (e.g. 7 / 30 / 90 days).
class HabitPeriodRate {
  final double rate;
  final int completed;
  final int due;

  const HabitPeriodRate({
    required this.rate,
    required this.completed,
    required this.due,
  });

  int get percent => (rate * 100).round().clamp(0, 100);
}

/// Single week data point for the 12-week trend chart.
class WeeklyTrendPoint {
  final LocalDate weekStart;
  final double rate;
  final int completed;
  final int due;

  const WeeklyTrendPoint({
    required this.weekStart,
    required this.rate,
    required this.completed,
    required this.due,
  });

  int get percent => (rate * 100).round().clamp(0, 100);
}

/// Cell payload for both individual and global GitHub-style Heatmaps.
class HeatmapCellData {
  final LocalDate date;
  final int level; // 0..4
  final double ratio;
  final int completedCount;
  final int totalDueCount;
  final bool isRelapse;
  final double? quantValue;

  const HeatmapCellData({
    required this.date,
    required this.level,
    required this.ratio,
    required this.completedCount,
    required this.totalDueCount,
    this.isRelapse = false,
    this.quantValue,
  });
}

/// Complete analytics summary for one habit.
class HabitStatsSummary {
  final HabitEvaluation evaluation;
  final HabitPeriodRate rate7d;
  final HabitPeriodRate rate30d;
  final HabitPeriodRate rate90d;
  final List<WeeklyTrendPoint> weeklyTrend12;

  const HabitStatsSummary({
    required this.evaluation,
    required this.rate7d,
    required this.rate30d,
    required this.rate90d,
    required this.weeklyTrend12,
  });
}

/// Area-level 30-day stability summary.
class AreaStabilityStat {
  final Area? area;
  final double rate30d;
  final int habitCount;

  const AreaStabilityStat({
    required this.area,
    required this.rate30d,
    required this.habitCount,
  });

  int get percent => (rate30d * 100).round().clamp(0, 100);
}

class HabitRegularityRank {
  final Habit habit;
  final HabitStatsSummary stats;

  const HabitRegularityRank({
    required this.habit,
    required this.stats,
  });
}

/// Global habit analytics across all active habits.
class GlobalHabitsAnalytics {
  final HabitPeriodRate rate7d;
  final HabitPeriodRate rate30d;
  final HabitPeriodRate rate90d;
  final int perfectDays90;
  final int perfectWeeks12;
  final List<WeeklyTrendPoint> weeklyTrend12;
  final List<AreaStabilityStat> byArea;
  final List<HabitRegularityRank> ranking;

  const GlobalHabitsAnalytics({
    required this.rate7d,
    required this.rate30d,
    required this.rate90d,
    required this.perfectDays90,
    required this.perfectWeeks12,
    required this.weeklyTrend12,
    required this.byArea,
    required this.ranking,
  });
}

/// Pure analytics calculator for habit adherence, heatmaps, and 12-week trends.
abstract final class HabitAnalyticsEngine {
  static HabitPeriodRate computePeriodRate({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    required int days,
  }) {
    final startWindow = today.subtractDays(days - 1);
    return _computeRangeRate(
      habit: habit,
      logsByDate: logsByDate,
      rangeStart: startWindow,
      rangeEnd: today,
    );
  }

  static HabitPeriodRate _computeRangeRate({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate rangeStart,
    required LocalDate rangeEnd,
  }) {
    final anchor = LocalDate.tryParse(habit.anchorDate) ?? rangeEnd;
    final effectiveStart = anchor > rangeStart ? anchor : rangeStart;
    if (effectiveStart > rangeEnd) {
      return const HabitPeriodRate(rate: 0.0, completed: 0, due: 0);
    }

    final type = HabitType.fromValue(habit.habitType);
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);

    if (type == HabitType.anti && (habit.targetPerWeek ?? 0) > 0) {
      final allowed = habit.targetPerWeek!.clamp(1, 6);
      final firstWeek = effectiveStart.startOfWeek;
      final lastWeek = rangeEnd.startOfWeek;
      var totalCompleted = 0;
      var totalDue = 0;

      for (var w = firstWeek; w <= lastWeek; w = w.addWeeks(1)) {
        var relapses = 0;
        for (final d in w.weekDays) {
          if (HabitEngine.isDayRelapse(habit, logsByDate[d])) {
            relapses++;
          }
        }
        totalDue++;
        if (relapses <= allowed) {
          totalCompleted++;
        }
      }

      final rate =
          totalDue == 0 ? 0.0 : (totalCompleted / totalDue).clamp(0.0, 1.0);
      return HabitPeriodRate(
        rate: rate,
        completed: totalCompleted,
        due: totalDue,
      );
    }

    if (schedule == HabitScheduleType.timesPerWeek && type != HabitType.anti) {
      final target = (habit.targetPerWeek ?? 3).clamp(1, 6);
      final firstWeek = effectiveStart.startOfWeek;
      final lastWeek = rangeEnd.startOfWeek;
      var totalCompleted = 0;
      var totalDue = 0;

      for (var w = firstWeek; w <= lastWeek; w = w.addWeeks(1)) {
        final weekFloor = effectiveStart > w ? effectiveStart : w;
        final weekCeil = w.endOfWeek < rangeEnd ? w.endOfWeek : rangeEnd;
        var done = 0;
        for (var d = weekFloor; d <= weekCeil; d = d.addDays(1)) {
          if (HabitEngine.isDayCompleted(habit, logsByDate[d])) {
            done++;
          }
        }
        final daysInSpan = weekCeil.differenceInDays(weekFloor) + 1;
        final effectiveTarget = done >= target
            ? target
            : math.min(target, daysInSpan);
        totalDue += effectiveTarget;
        totalCompleted += math.min(done, effectiveTarget);
      }

      final rate = totalDue == 0 ? 0.0 : (totalCompleted / totalDue).clamp(0.0, 1.0);
      return HabitPeriodRate(
        rate: rate,
        completed: totalCompleted,
        due: totalDue,
      );
    }

    var due = 0;
    var completed = 0;
    for (var d = effectiveStart; d <= rangeEnd; d = d.addDays(1)) {
      final isDue = HabitEngine.isDueOn(
        habit: habit,
        date: d,
        logsByDate: logsByDate,
      );
      if (!isDue) continue;
      due++;
      if (HabitEngine.isDayCompleted(habit, logsByDate[d])) {
        completed++;
      }
    }

    final rate = due == 0 ? 0.0 : (completed / due).clamp(0.0, 1.0);
    return HabitPeriodRate(rate: rate, completed: completed, due: due);
  }

  static HabitStatsSummary summarizeHabit({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    int defaultAtRiskHour = 19,
  }) {
    final evaluation = HabitEngine.evaluate(
      habit: habit,
      logsByDate: logsByDate,
      today: today,
      defaultAtRiskHour: defaultAtRiskHour,
    );

    final rate7d = computePeriodRate(
      habit: habit,
      logsByDate: logsByDate,
      today: today,
      days: 7,
    );
    final rate30d = computePeriodRate(
      habit: habit,
      logsByDate: logsByDate,
      today: today,
      days: 30,
    );
    final rate90d = computePeriodRate(
      habit: habit,
      logsByDate: logsByDate,
      today: today,
      days: 90,
    );

    final currentWeekStart = today.startOfWeek;
    final weeklyTrend = <WeeklyTrendPoint>[];
    for (var i = 11; i >= 0; i--) {
      final wStart = currentWeekStart.addWeeks(-i);
      final wEnd = i == 0 ? today : wStart.endOfWeek;
      final r = _computeRangeRate(
        habit: habit,
        logsByDate: logsByDate,
        rangeStart: wStart,
        rangeEnd: wEnd,
      );
      weeklyTrend.add(
        WeeklyTrendPoint(
          weekStart: wStart,
          rate: r.rate,
          completed: r.completed,
          due: r.due,
        ),
      );
    }

    return HabitStatsSummary(
      evaluation: evaluation,
      rate7d: rate7d,
      rate30d: rate30d,
      rate90d: rate90d,
      weeklyTrend12: weeklyTrend,
    );
  }

  /// Quantizes a `[0.0, 1.0]` completion ratio into the 5 GitHub heatmap levels (`0..4`).
  static int quantizeLevel(double ratio) {
    if (ratio <= 0.0) return 0;
    if (ratio <= 0.25) return 1;
    if (ratio <= 0.50) return 2;
    if (ratio <= 0.75) return 3;
    return 4;
  }

  /// Generates a column-major Monday-aligned grid (`weeks * 7` days ending in [today]'s week).
  static List<HeatmapCellData> buildHabitHeatmap({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    required int weeks,
  }) {
    final endWeekStart = today.startOfWeek;
    final startDate = endWeekStart.addWeeks(-(weeks - 1));
    final type = HabitType.fromValue(habit.habitType);
    final cells = <HeatmapCellData>[];

    final totalDays = weeks * 7;
    for (var i = 0; i < totalDays; i++) {
      final d = startDate.addDays(i);
      if (d > today) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
          ),
        );
        continue;
      }

      final log = logsByDate[d];
      final completed = HabitEngine.isDayCompleted(habit, log);
      final relapse = HabitEngine.isDayRelapse(habit, log);

      double ratio = 0.0;
      double? quantVal;
      if (completed) {
        ratio = 1.0;
        if (type == HabitType.quantitative) {
          quantVal = log?.value ?? habit.targetValue;
        }
      } else if (!relapse &&
          type == HabitType.quantitative &&
          log != null &&
          log.deletedAt == null &&
          log.value > 0 &&
          (habit.targetValue ?? 0) > 0) {
        quantVal = log.value;
        ratio = (log.value / habit.targetValue!).clamp(0.05, 0.99);
      }

      cells.add(
        HeatmapCellData(
          date: d,
          level: relapse ? 0 : quantizeLevel(ratio),
          ratio: ratio,
          completedCount: completed ? 1 : 0,
          totalDueCount: HabitEngine.isDueOn(
            habit: habit,
            date: d,
            logsByDate: logsByDate,
          )
              ? 1
              : 0,
          isRelapse: relapse,
          quantValue: quantVal,
        ),
      );
    }
    return cells;
  }

  static List<HeatmapCellData> buildGlobalHeatmap({
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required LocalDate today,
    required int weeks,
  }) {
    final endWeekStart = today.startOfWeek;
    final startDate = endWeekStart.addWeeks(-(weeks - 1));
    final totalDays = weeks * 7;
    final cells = <HeatmapCellData>[];

    for (var i = 0; i < totalDays; i++) {
      final d = startDate.addDays(i);
      if (d > today || habits.isEmpty) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
          ),
        );
        continue;
      }

      var due = 0;
      var completed = 0;
      for (final h in habits) {
        final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
        final isDone = HabitEngine.isDayCompleted(h, logs[d]);
        final isDue = HabitEngine.isDueOn(
          habit: h,
          date: d,
          logsByDate: logs,
        );
        if (isDue || isDone) {
          due++;
          if (isDone) completed++;
        }
      }

      final ratio = due == 0 ? 0.0 : (completed / due).clamp(0.0, 1.0);
      cells.add(
        HeatmapCellData(
          date: d,
          level: quantizeLevel(ratio),
          ratio: ratio,
          completedCount: completed,
          totalDueCount: due,
        ),
      );
    }
    return cells;
  }

  static GlobalHabitsAnalytics computeGlobalAnalytics({
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required List<Area> areas,
    required LocalDate today,
    int defaultAtRiskHour = 19,
  }) {
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final summaries = <HabitRegularityRank>[];

    var c7 = 0;
    var d7 = 0;
    var c30 = 0;
    var d30 = 0;
    var c90 = 0;
    var d90 = 0;

    for (final h in habits) {
      final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
      final s = summarizeHabit(
        habit: h,
        logsByDate: logs,
        today: today,
        defaultAtRiskHour: defaultAtRiskHour,
      );
      summaries.add(HabitRegularityRank(habit: h, stats: s));
      c7 += s.rate7d.completed;
      d7 += s.rate7d.due;
      c30 += s.rate30d.completed;
      d30 += s.rate30d.due;
      c90 += s.rate90d.completed;
      d90 += s.rate90d.due;
    }

    HabitPeriodRate aggregate(int c, int d) => HabitPeriodRate(
          rate: d == 0 ? 0.0 : (c / d).clamp(0.0, 1.0),
          completed: c,
          due: d,
        );

    // Perfect days in the last 90 days
    var perfectDays90 = 0;
    if (habits.isNotEmpty) {
      final start90 = today.subtractDays(89);
      for (var d = start90; d <= today; d = d.addDays(1)) {
        var dayDue = 0;
        var dayDone = 0;
        for (final h in habits) {
          final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
          if (HabitEngine.isDueOn(habit: h, date: d, logsByDate: logs)) {
            dayDue++;
            if (HabitEngine.isDayCompleted(h, logs[d])) dayDone++;
          }
        }
        if (dayDue > 0 && dayDone == dayDue) {
          perfectDays90++;
        }
      }
    }

    // 12-week global trend + perfect weeks count
    final currentWeekStart = today.startOfWeek;
    final weeklyTrend = <WeeklyTrendPoint>[];
    var perfectWeeks12 = 0;
    for (var i = 0; i < 12; i++) {
      final wStart = currentWeekStart.addWeeks(i - 11);
      var wComp = 0;
      var wDue = 0;
      for (final rank in summaries) {
        final pt = rank.stats.weeklyTrend12[i];
        wComp += pt.completed;
        wDue += pt.due;
      }
      final rate = wDue == 0 ? 0.0 : (wComp / wDue).clamp(0.0, 1.0);
      if (wDue > 0 && wComp == wDue) {
        perfectWeeks12++;
      }
      weeklyTrend.add(
        WeeklyTrendPoint(
          weekStart: wStart,
          rate: rate,
          completed: wComp,
          due: wDue,
        ),
      );
    }

    // Area breakdown (30d)
    final areaGroups = <String?, List<HabitRegularityRank>>{};
    for (final item in summaries) {
      areaGroups.putIfAbsent(item.habit.areaId, () => <HabitRegularityRank>[]).add(item);
    }
    final byArea = <AreaStabilityStat>[];
    for (final entry in areaGroups.entries) {
      var ac = 0;
      var ad = 0;
      for (final item in entry.value) {
        ac += item.stats.rate30d.completed;
        ad += item.stats.rate30d.due;
      }
      byArea.add(
        AreaStabilityStat(
          area: entry.key != null ? areaById[entry.key] : null,
          rate30d: ad == 0 ? 0.0 : (ac / ad).clamp(0.0, 1.0),
          habitCount: entry.value.length,
        ),
      );
    }
    byArea.sort((a, b) => b.rate30d.compareTo(a.rate30d));

    // Sort ranking strongest -> weakest (using 30d rate, tie-broken by streak)
    summaries.sort((a, b) {
      final cmp = b.stats.rate30d.rate.compareTo(a.stats.rate30d.rate);
      if (cmp != 0) return cmp;
      return b.stats.evaluation.currentStreak
          .compareTo(a.stats.evaluation.currentStreak);
    });

    return GlobalHabitsAnalytics(
      rate7d: aggregate(c7, d7),
      rate30d: aggregate(c30, d30),
      rate90d: aggregate(c90, d90),
      perfectDays90: perfectDays90,
      perfectWeeks12: perfectWeeks12,
      weeklyTrend12: weeklyTrend,
      byArea: byArea,
      ranking: summaries,
    );
  }
}
