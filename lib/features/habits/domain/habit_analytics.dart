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
  final double? actual;
  final double? target;
  final String? unit;
  final bool isPartial;
  final bool isUnavailable;
  final bool isFuture;

  const HeatmapCellData({
    required this.date,
    required this.level,
    required this.ratio,
    required this.completedCount,
    required this.totalDueCount,
    this.isRelapse = false,
    this.quantValue,
    this.actual,
    this.target,
    this.unit,
    this.isPartial = false,
    this.isUnavailable = false,
    this.isFuture = false,
  });
}

/// Cell payload for a single Monday–Sunday week in [WeeklyHabitHeatmap].
class WeeklyHeatmapCell {
  final LocalDate start; // Monday
  final LocalDate end; // Sunday
  final int done;
  final int target;
  final int level; // 0..4
  final bool isCurrent;
  final bool isUnavailable;

  const WeeklyHeatmapCell({
    required this.start,
    required this.end,
    required this.done,
    required this.target,
    required this.level,
    this.isCurrent = false,
    this.isUnavailable = false,
  });

  int get percent => HabitAnalyticsEngine.displayProgressPercent(
        actual: done.toDouble(),
        target: target.toDouble(),
      );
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

  /// Quantizes a `[0.0, 1.0]` aggregate completion ratio into the 5 GitHub heatmap levels (`0..4`).
  static int quantizeLevel(double ratio) {
    if (ratio <= 0.0) return 0;
    if (ratio <= 0.25) return 1;
    if (ratio <= 0.50) return 2;
    if (ratio <= 0.75) return 3;
    return 4;
  }

  /// Individual completion level (`0..4`) for a known positive [target].
  ///
  /// Never promotes partial progress (76–99%) to level 4; level 4 is reserved
  /// strictly for `actual >= target`.
  static int quantizeIndividualLevel(double actual, double target) {
    if (target <= 0 || actual <= 0) return 0;
    if (actual >= target) return 4;
    final r = (actual / target).clamp(0.0, 1.0);
    return (4 * r).round().clamp(1, 3);
  }

  /// Display percent for individual progress: `0` for zero, `1..99` for partial,
  /// `100` for full (`actual >= target`).
  static int displayProgressPercent({
    required double actual,
    required double target,
  }) {
    if (target <= 0 || actual <= 0) return 0;
    if (actual >= target) return 100;
    return ((actual / target) * 100).round().clamp(1, 99);
  }

  /// Formats a numeric value using Russian decimal comma, trimming trailing zeros.
  static String formatRussianNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    var s = value.toStringAsFixed(2);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    return s.replaceAll('.', ',');
  }

  /// Formats Russian declension for weekly positive goal subtitle.
  static String formatTimesPerWeekLabel(int target) {
    final n = target.clamp(1, 6);
    final word = (n >= 2 && n <= 4) ? 'раза' : 'раз';
    return '$n $word в неделю';
  }

  /// Single shared formatter for individual and global heatmap readouts, tooltips,
  /// mobile readout bars, and semantics.
  static String describeHeatmapCell(
    HeatmapCellData cell, {
    required bool isIndividual,
    String? fallbackUnit,
    LocalDate? referenceToday,
  }) {
    final dateStr = cell.date.formatDayMonthRussian();
    final isFuture =
        cell.isFuture || (referenceToday != null && cell.date > referenceToday);
    if (isFuture) {
      return '$dateStr · Будущий день';
    }
    if (cell.isRelapse) {
      return '$dateStr · Срыв';
    }
    if (cell.isUnavailable) {
      return '$dateStr · Нет данных';
    }
    if (isIndividual) {
      final rawActual = cell.actual ?? cell.quantValue;
      final rawTarget = cell.target;
      final unitStr = (cell.unit ?? fallbackUnit)?.trim();
      final unitSuffix =
          unitStr != null && unitStr.isNotEmpty ? ' $unitStr' : '';

      if (rawActual != null && rawTarget != null && rawTarget > 0) {
        final pct = displayProgressPercent(
          actual: rawActual,
          target: rawTarget,
        );
        final aStr = formatRussianNumber(rawActual);
        final tStr = formatRussianNumber(rawTarget);
        if (rawActual <= 0 && cell.completedCount == 0 && !cell.isPartial) {
          return '$dateStr · Нет отметки';
        }
        return '$dateStr · $aStr/$tStr$unitSuffix ($pct%)';
      }
      if (rawActual != null && rawActual > 0 && (rawTarget == null || rawTarget <= 0)) {
        final aStr = formatRussianNumber(rawActual);
        if (cell.completedCount > 0) {
          return '$dateStr · $aStr$unitSuffix · Выполнено';
        }
        return '$dateStr · $aStr$unitSuffix · цель не задана';
      }
      if (cell.completedCount > 0) return '$dateStr · Выполнено';
      return '$dateStr · Нет отметки';
    }
    if (cell.totalDueCount == 0) return '$dateStr · Нет привычек';
    final pct = (cell.ratio * 100).round().clamp(0, 100);
    return '$dateStr · ${cell.completedCount}/${cell.totalDueCount} ($pct%)';
  }

  /// Formats a weekly date range (`12–18 мая`, `28 апр – 4 мая`, or with years).
  static String formatWeekRangeRussian(LocalDate start, LocalDate end) {
    const shortMonths = <String>[
      'янв',
      'фев',
      'мар',
      'апр',
      'мая',
      'июн',
      'июл',
      'авг',
      'сен',
      'окт',
      'ноя',
      'дек',
    ];
    if (start.year != end.year) {
      return '${start.day} ${shortMonths[start.month - 1]} ${start.year} – '
          '${end.day} ${shortMonths[end.month - 1]} ${end.year}';
    }
    if (start.month != end.month) {
      return '${start.day} ${shortMonths[start.month - 1]} – '
          '${end.day} ${shortMonths[end.month - 1]}';
    }
    return '${start.day}–${end.day} ${shortMonths[end.month - 1]}';
  }

  /// Single shared formatter for [WeeklyHeatmapCell] tooltip, readout, and semantics.
  static String describeWeeklyCell(
    WeeklyHeatmapCell cell, {
    bool includeCurrentSuffix = false,
  }) {
    final range = formatWeekRangeRussian(cell.start, cell.end);
    final base = cell.isUnavailable
        ? '$range · Нет данных'
        : '$range · ${cell.done}/${cell.target} (${cell.percent}%)';
    if (includeCurrentSuffix && cell.isCurrent) {
      return '$base · Текущая неделя';
    }
    return base;
  }

  /// Generates a column-major Monday-aligned grid (`weeks * 7` days ending in [today]'s week).
  ///
  /// Pass [referenceToday] when [today] is a requested calendar grid end (e.g.
  /// `month.endOfMonth.endOfWeek`) so real future days remain marked as future.
  static List<HeatmapCellData> buildHabitHeatmap({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    required int weeks,
    LocalDate? referenceToday,
  }) {
    final actualToday = referenceToday ?? today;
    final endWeekStart = today.startOfWeek;
    final startDate = endWeekStart.addWeeks(-(weeks - 1));
    final type = HabitType.fromValue(habit.habitType);
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    final anchor = HabitEngine.medicationStartDate(habit) ??
        LocalDate.tryParse(habit.anchorDate);
    final medEnd = HabitEngine.medicationEndDate(habit);
    final unitTrimmed = habit.unit?.trim();
    final unit =
        unitTrimmed != null && unitTrimmed.isNotEmpty ? unitTrimmed : null;
    final cells = <HeatmapCellData>[];

    final totalDays = weeks * 7;
    for (var i = 0; i < totalDays; i++) {
      final d = startDate.addDays(i);
      if (d > actualToday) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
            unit: unit,
            isUnavailable: true,
            isFuture: true,
          ),
        );
        continue;
      }

      final rawLog = logsByDate[d];
      final log = (rawLog != null && rawLog.deletedAt == null) ? rawLog : null;
      final completed = HabitEngine.isDayCompleted(habit, log);
      final relapse = HabitEngine.isDayRelapse(habit, log);
      final isDue = HabitEngine.isDueOn(
        habit: habit,
        date: d,
        logsByDate: logsByDate,
      );
      final isPreStart = anchor != null && d < anchor;
      final isPostCourse = medEnd != null && d > medEnd;
      final isUnscheduledOffDay =
          (schedule == HabitScheduleType.specificWeekdays ||
                  schedule == HabitScheduleType.everyNDays) &&
              type != HabitType.anti &&
              !isDue;

      if (relapse) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: isDue ? 1 : 0,
            isRelapse: true,
            unit: unit,
          ),
        );
        continue;
      }

      final hasAnyActivity = completed ||
          (log != null &&
              ((type == HabitType.quantitative && log.value > 0) ||
                  (type == HabitType.medication &&
                      HabitEngine.medicationDosesDoneCount(habit, log) > 0)));

      if ((isPreStart || isPostCourse || isUnscheduledOffDay) && !hasAnyActivity) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
            unit: unit,
            isUnavailable: true,
          ),
        );
        continue;
      }

      var ratio = 0.0;
      var level = 0;
      double? quantVal;
      double? actual;
      double? target;
      var isPartial = false;

      if (type == HabitType.medication) {
        final doseCount = HabitEngine.medicationDoseCount(habit);
        if (doseCount > 1) {
          final doneDoses = HabitEngine.medicationDosesDoneCount(habit, log);
          actual = doneDoses.toDouble();
          target = doseCount.toDouble();
          ratio = doneDoses <= 0
              ? 0.0
              : (doneDoses / doseCount).clamp(0.0, 1.0);
          level = quantizeIndividualLevel(actual, target);
          isPartial = doneDoses > 0 && doneDoses < doseCount;
        } else {
          ratio = completed ? 1.0 : 0.0;
          level = completed ? 4 : 0;
        }
      } else if (type == HabitType.quantitative) {
        final targetVal = (habit.targetValue != null && habit.targetValue! > 0)
            ? habit.targetValue
            : null;
        final rawVal = (log != null && log.value > 0) ? log.value : null;

        if (targetVal != null) {
          target = targetVal;
          if (rawVal != null) {
            actual = rawVal;
            quantVal = rawVal;
            if (completed || rawVal >= targetVal) {
              ratio = 1.0;
              level = 4;
              isPartial = false;
            } else {
              ratio = (rawVal / targetVal).clamp(0.0, 1.0);
              level = quantizeIndividualLevel(rawVal, targetVal);
              isPartial = rawVal > 0 && rawVal < targetVal;
            }
          } else if (completed) {
            actual = targetVal;
            quantVal = targetVal;
            ratio = 1.0;
            level = 4;
          } else {
            actual = 0.0;
            ratio = 0.0;
            level = 0;
          }
        } else {
          // Missing or invalid target: never divide by zero.
          if (rawVal != null) {
            actual = rawVal;
            quantVal = rawVal;
            if (completed) {
              ratio = 1.0;
              level = 4;
            } else {
              ratio = 0.0;
              level = 1;
              isPartial = true;
            }
          } else if (completed) {
            ratio = 1.0;
            level = 4;
          }
        }
      } else {
        ratio = completed ? 1.0 : 0.0;
        level = completed ? 4 : 0;
      }

      cells.add(
        HeatmapCellData(
          date: d,
          level: level,
          ratio: ratio,
          completedCount: completed ? 1 : 0,
          totalDueCount: isDue ? 1 : 0,
          quantValue: quantVal,
          actual: actual,
          target: target,
          unit: unit,
          isPartial: isPartial,
        ),
      );
    }
    return cells;
  }

  /// Generates chronological weekly cells (Monday–Sunday) for positive `timesPerWeek`
  /// habits ending with [today]'s week.
  static List<WeeklyHeatmapCell> buildWeeklyHabitHeatmap({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    required int weeks,
  }) {
    final currentWeekStart = today.startOfWeek;
    final target = (habit.targetPerWeek ?? 3).clamp(1, 6);
    final anchor = HabitEngine.medicationStartDate(habit) ??
        LocalDate.tryParse(habit.anchorDate);
    final medEnd = HabitEngine.medicationEndDate(habit);
    final cells = <WeeklyHeatmapCell>[];

    for (var i = weeks - 1; i >= 0; i--) {
      final wStart = currentWeekStart.addWeeks(-i);
      final wEnd = wStart.endOfWeek;
      final isCurrent = wStart == currentWeekStart;

      final weekBeforeAnchor = anchor != null && wEnd < anchor;
      final weekAfterCourse = medEnd != null && wStart > medEnd;

      var done = 0;
      final limit = wEnd < today ? wEnd : today;
      for (var d = wStart; d <= limit; d = d.addDays(1)) {
        if (anchor != null && d < anchor) continue;
        if (medEnd != null && d > medEnd) continue;
        final log = logsByDate[d];
        if (log == null || log.deletedAt != null) continue;
        if (HabitEngine.isDayCompleted(habit, log)) {
          done++;
        }
      }

      final isUnavailable = (weekBeforeAnchor || weekAfterCourse) && done == 0;
      final level = isUnavailable
          ? 0
          : quantizeIndividualLevel(done.toDouble(), target.toDouble());

      cells.add(
        WeeklyHeatmapCell(
          start: wStart,
          end: wEnd,
          done: done,
          target: target,
          level: level,
          isCurrent: isCurrent,
          isUnavailable: isUnavailable,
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
    LocalDate? referenceToday,
  }) {
    final actualToday = referenceToday ?? today;
    final endWeekStart = today.startOfWeek;
    final startDate = endWeekStart.addWeeks(-(weeks - 1));
    final totalDays = weeks * 7;
    final cells = <HeatmapCellData>[];

    for (var i = 0; i < totalDays; i++) {
      final d = startDate.addDays(i);
      if (d > actualToday) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
            isUnavailable: true,
            isFuture: true,
          ),
        );
        continue;
      }
      if (habits.isEmpty) {
        cells.add(
          HeatmapCellData(
            date: d,
            level: 0,
            ratio: 0.0,
            completedCount: 0,
            totalDueCount: 0,
            isUnavailable: true,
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
