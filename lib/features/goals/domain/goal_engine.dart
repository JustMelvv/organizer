import 'dart:math' as math;

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../habits/domain/habit_engine.dart';
import '../../habits/domain/habit_models.dart';
import '../../tasks/domain/task_models.dart';
import 'goal_models.dart';

/// Evaluated progress & weight contribution for a single [EntityLink] of a [Goal].
class GoalLinkEvaluation {
  final EntityLink link;
  final String targetType;
  final String targetId;
  final double progress; // 0.0..1.0
  final double? expectedProgress;
  final double weight;
  final double normalizedShare; // 0.0..1.0
  final String progressLabel;
  final String? paceDetailLabel;

  const GoalLinkEvaluation({
    required this.link,
    required this.targetType,
    required this.targetId,
    required this.progress,
    required this.expectedProgress,
    required this.weight,
    required this.normalizedShare,
    required this.progressLabel,
    this.paceDetailLabel,
  });

  int get percent => (progress * 100).round().clamp(0, 100);
  int get sharePercent => (normalizedShare * 100).round().clamp(0, 100);
}

/// Computed progress summary for a single [Goal].
class GoalProgressSummary {
  final double progress; // 0.0..1.0
  final double? expectedProgress; // 0.0..1.0 while inside [startDate..targetDate]
  final GoalPaceStatus paceStatus;
  final String paceLabel;
  final LocalDate startDate;
  final LocalDate? targetDate;
  final bool isOverdue;
  final bool isReadyToComplete;
  final int? daysRemaining;
  final int linkedProjectsCount;
  final int linkedTasksCount;
  final int linkedHabitsCount;
  final List<GoalLinkEvaluation> linkEvaluations;
  final String breakdownLabel;
  final bool usedAutoCalculation;

  const GoalProgressSummary({
    required this.progress,
    required this.expectedProgress,
    required this.paceStatus,
    required this.paceLabel,
    required this.startDate,
    required this.targetDate,
    required this.isOverdue,
    required this.isReadyToComplete,
    required this.daysRemaining,
    required this.linkedProjectsCount,
    required this.linkedTasksCount,
    required this.linkedHabitsCount,
    required this.linkEvaluations,
    required this.breakdownLabel,
    required this.usedAutoCalculation,
  });

  int get percent => (progress * 100).round().clamp(0, 100);
  int get totalLinksCount =>
      linkedProjectsCount + linkedTasksCount + linkedHabitsCount;
}

/// Aggregated quantitative metrics displayed inside a Weekly or Monthly review.
class ReviewPeriodMetrics {
  final int tasksCompletedCount;
  final int habitPercent;
  final int habitCompletedDays;
  final int habitDueDays;
  final double? avgSleepHours;
  final double? avgMood;
  final double? avgEnergy;
  final int workoutsCount;
  final int activeGoalsCount;
  final int achievedGoalsCount;

  const ReviewPeriodMetrics({
    required this.tasksCompletedCount,
    required this.habitPercent,
    required this.habitCompletedDays,
    required this.habitDueDays,
    required this.avgSleepHours,
    required this.avgMood,
    required this.avgEnergy,
    required this.workoutsCount,
    required this.activeGoalsCount,
    required this.achievedGoalsCount,
  });
}

/// Pure domain engine for Goal progress & Review period aggregation.
abstract final class GoalEngine {
  static GoalProgressSummary evaluateGoal({
    required Goal goal,
    required List<EntityLink> links,
    required List<Project> projects,
    required List<Task> tasks,
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> habitLogsByHabit,
    required LocalDate today,
  }) {
    final bounds = GoalPeriodHelper.resolveGoalBounds(
      startDate: goal.startDate,
      targetDate: goal.targetDate,
      horizon: goal.horizon,
      periodKey: goal.periodKey,
      createdAt: goal.createdAt,
      fallbackToday: today,
    );
    final startDate = bounds.start;
    final targetDate = bounds.end;

    final activeProjectById = <String, Project>{
      for (final p in projects)
        if (p.deletedAt == null) p.id: p,
    };
    final activeTaskById = <String, Task>{
      for (final t in tasks)
        if (t.deletedAt == null) t.id: t,
    };
    final activeHabitById = <String, Habit>{
      for (final h in habits)
        if (h.deletedAt == null) h.id: h,
    };

    final goalLinks = links.where(
      (l) =>
          l.deletedAt == null &&
          l.sourceType == EntityLinkType.goal &&
          l.sourceId == goal.id,
    );

    final linkedProjectIds = <String>{};
    final linkedTaskIds = <String>{};
    final linkedHabitIds = <String>{};
    final validLinks = <EntityLink>[];

    for (final l in goalLinks) {
      if (l.targetType == EntityLinkType.project &&
          activeProjectById.containsKey(l.targetId)) {
        if (linkedProjectIds.add(l.targetId)) {
          validLinks.add(l);
        }
      } else if (l.targetType == EntityLinkType.task &&
          activeTaskById.containsKey(l.targetId)) {
        if (linkedTaskIds.add(l.targetId)) {
          validLinks.add(l);
        }
      } else if (l.targetType == EntityLinkType.habit &&
          activeHabitById.containsKey(l.targetId)) {
        if (linkedHabitIds.add(l.targetId)) {
          validLinks.add(l);
        }
      }
    }

    final linearExpected = _computeLinearExpected(
      startDate: startDate,
      targetDate: targetDate,
      today: today,
    );

    final rawEvaluations = <({
      EntityLink link,
      double progress,
      double? expected,
      double weight,
      String progressLabel,
      String? paceDetailLabel,
    })>[];

    var totalProjectAndDirectTasks = 0;
    var doneProjectAndDirectTasks = 0;

    for (final link in validLinks) {
      final weight = link.weight > 0 ? link.weight : 1.0;
      if (link.targetType == EntityLinkType.project) {
        final projTasks = <Task>[
          for (final t in activeTaskById.values)
            if (t.projectId == link.targetId) t,
        ];
        final doneCount = projTasks
            .where((t) => TaskStatus.fromValue(t.status) == TaskStatus.done)
            .length;
        totalProjectAndDirectTasks += projTasks.length;
        doneProjectAndDirectTasks += doneCount;
        final ratio = projTasks.isEmpty
            ? 0.0
            : (doneCount / projTasks.length).clamp(0.0, 1.0);
        rawEvaluations.add((
          link: link,
          progress: ratio,
          expected: linearExpected,
          weight: weight,
          progressLabel: '$doneCount/${projTasks.length} задач',
          paceDetailLabel: null,
        ));
      } else if (link.targetType == EntityLinkType.task) {
        final task = activeTaskById[link.targetId]!;
        final isDone = TaskStatus.fromValue(task.status) == TaskStatus.done;
        totalProjectAndDirectTasks += 1;
        if (isDone) doneProjectAndDirectTasks += 1;
        rawEvaluations.add((
          link: link,
          progress: isDone ? 1.0 : 0.0,
          expected: linearExpected,
          weight: weight,
          progressLabel: isDone ? 'Выполнена' : TaskStatus.fromValue(task.status).label,
          paceDetailLabel: null,
        ));
      } else if (link.targetType == EntityLinkType.habit) {
        final habit = activeHabitById[link.targetId]!;
        final habitEval = evaluateHabitForGoal(
          habit: habit,
          logsByDate: habitLogsByHabit[habit.id] ?? const <LocalDate, HabitLog>{},
          goalStart: startDate,
          goalEnd: targetDate,
          goalTargetValue: goal.targetValue,
          goalUnit: goal.unit,
          today: today,
        );
        rawEvaluations.add((
          link: link,
          progress: habitEval.progress,
          expected: habitEval.expected,
          weight: weight,
          progressLabel: habitEval.progressLabel,
          paceDetailLabel: habitEval.paceDetailLabel,
        ));
      }
    }

    final totalWeight = rawEvaluations.fold<double>(
      0.0,
      (sum, item) => sum + item.weight,
    );

    final linkEvaluations = <GoalLinkEvaluation>[
      for (final item in rawEvaluations)
        GoalLinkEvaluation(
          link: item.link,
          targetType: item.link.targetType,
          targetId: item.link.targetId,
          progress: item.progress,
          expectedProgress: item.expected,
          weight: item.weight,
          normalizedShare:
              totalWeight <= 0 ? 0.0 : (item.weight / totalWeight).clamp(0.0, 1.0),
          progressLabel: item.progressLabel,
          paceDetailLabel: item.paceDetailLabel,
        ),
    ];

    final status = GoalStatus.fromValue(goal.status);
    final mode = GoalProgressMode.fromValue(goal.progressMode);
    final daysRemaining = targetDate?.differenceInDays(today);

    if (status == GoalStatus.achieved) {
      return GoalProgressSummary(
        progress: 1.0,
        expectedProgress: null,
        paceStatus: GoalPaceStatus.none,
        paceLabel: '',
        startDate: startDate,
        targetDate: targetDate,
        isOverdue: false,
        isReadyToComplete: false,
        daysRemaining: daysRemaining,
        linkedProjectsCount: linkedProjectIds.length,
        linkedTasksCount: linkedTaskIds.length,
        linkedHabitsCount: linkedHabitIds.length,
        linkEvaluations: linkEvaluations,
        breakdownLabel: 'Цель достигнута',
        usedAutoCalculation: false,
      );
    }

    final double progress;
    final double? expectedProgress;
    final String breakdownLabel;
    final bool usedAutoCalculation;

    if (mode == GoalProgressMode.auto && linkEvaluations.isNotEmpty) {
      usedAutoCalculation = true;
      var weightedProgress = 0.0;
      var weightedExpected = 0.0;
      var hasActiveExpected = targetDate != null &&
          today >= startDate &&
          today <= targetDate;

      for (final ev in linkEvaluations) {
        weightedProgress += ev.progress * ev.normalizedShare;
        if (hasActiveExpected) {
          weightedExpected +=
              (ev.expectedProgress ?? linearExpected ?? 0.0) * ev.normalizedShare;
        }
      }
      progress = weightedProgress.clamp(0.0, 1.0);
      expectedProgress =
          hasActiveExpected ? weightedExpected.clamp(0.0, 1.0) : null;

      if (linkEvaluations.length == 1) {
        breakdownLabel = linkEvaluations.first.progressLabel;
      } else {
        final parts = <String>[];
        if (linkedProjectIds.isNotEmpty || linkedTaskIds.isNotEmpty) {
          if (totalProjectAndDirectTasks > 0) {
            parts.add('задачи $doneProjectAndDirectTasks/$totalProjectAndDirectTasks');
          } else if (linkedProjectIds.isNotEmpty) {
            parts.add('проектов ${linkedProjectIds.length}');
          }
        }
        final habitEvals = linkEvaluations
            .where((e) => e.targetType == EntityLinkType.habit)
            .toList();
        if (habitEvals.length == 1) {
          parts.add('привычка ${habitEvals.first.progressLabel}');
        } else if (habitEvals.length > 1) {
          final avgH = habitEvals.fold<double>(
                0.0,
                (s, e) => s + e.progress,
              ) /
              habitEvals.length;
          parts.add('привычки ${(avgH * 100).round()}%');
        }
        breakdownLabel = parts.join(' · ');
      }
    } else {
      usedAutoCalculation = false;
      final target = goal.targetValue <= 0 ? 100.0 : goal.targetValue;
      progress = (goal.currentValue / target).clamp(0.0, 1.0);
      expectedProgress = (targetDate != null &&
              today >= startDate &&
              today <= targetDate)
          ? linearExpected
          : null;

      final unitSuffix =
          goal.unit != null && goal.unit!.trim().isNotEmpty ? ' ${goal.unit!.trim()}' : '';
      final curFmt = _fmtNum(goal.currentValue);
      final tgtFmt = _fmtNum(target);
      breakdownLabel = '$curFmt/$tgtFmt$unitSuffix';
    }

    final isReadyToComplete =
        status == GoalStatus.active && progress >= 1.0;
    final isOverdue = status == GoalStatus.active &&
        targetDate != null &&
        today > targetDate &&
        progress < 1.0;

    final ({GoalPaceStatus status, String label}) pace;
    if (status != GoalStatus.active || targetDate == null) {
      pace = (status: GoalPaceStatus.none, label: '');
    } else if (isReadyToComplete) {
      pace = (
        status: today < targetDate ? GoalPaceStatus.ahead : GoalPaceStatus.onTrack,
        label: 'Выполнена на 100%',
      );
    } else if (isOverdue) {
      pace = (
        status: GoalPaceStatus.overdue,
        label: 'Просрочена на ${-daysRemaining!} дн',
      );
    } else if (today < startDate) {
      pace = (
        status: GoalPaceStatus.notStarted,
        label: 'Старт ${startDate.formatShortRussian()}',
      );
    } else {
      final exp = expectedProgress ?? linearExpected ?? 0.0;
      final delta = progress - exp;
      if (delta >= 0.08) {
        pace = (status: GoalPaceStatus.ahead, label: GoalPaceStatus.ahead.label);
      } else if (delta <= -0.08) {
        pace = (status: GoalPaceStatus.behind, label: GoalPaceStatus.behind.label);
      } else {
        pace = (status: GoalPaceStatus.onTrack, label: GoalPaceStatus.onTrack.label);
      }
    }

    return GoalProgressSummary(
      progress: progress,
      expectedProgress: expectedProgress,
      paceStatus: pace.status,
      paceLabel: pace.label,
      startDate: startDate,
      targetDate: targetDate,
      isOverdue: isOverdue,
      isReadyToComplete: isReadyToComplete,
      daysRemaining: daysRemaining,
      linkedProjectsCount: linkedProjectIds.length,
      linkedTasksCount: linkedTaskIds.length,
      linkedHabitsCount: linkedHabitIds.length,
      linkEvaluations: linkEvaluations,
      breakdownLabel: breakdownLabel,
      usedAutoCalculation: usedAutoCalculation,
    );
  }

  /// Evaluates a single [Habit] cumulatively for a goal's `[goalStart .. goalEnd]`
  /// timeframe (or up to [goalTargetValue] when `goalEnd == null`).
  static ({
    double progress,
    double? expected,
    String progressLabel,
    String? paceDetailLabel,
  }) evaluateHabitForGoal({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate goalStart,
    required LocalDate? goalEnd,
    required double goalTargetValue,
    required String? goalUnit,
    required LocalDate today,
  }) {
    final type = HabitType.fromValue(habit.habitType);
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);

    if (goalEnd == null) {
      // Indefinite goal: accumulate from goalStart up to today against goalTargetValue.
      final target = goalTargetValue > 0 ? goalTargetValue : 100.0;
      final habitUnit = habit.unit?.trim() ?? '';
      final fallbackUnit = goalUnit?.trim() ?? '';
      final resolvedUnit =
          (type == HabitType.quantitative && habitUnit.isNotEmpty)
              ? habitUnit
              : fallbackUnit;
      final unitSuffix = resolvedUnit.isNotEmpty ? ' $resolvedUnit' : '';

      if (type == HabitType.quantitative && (habit.targetValue ?? 0) > 0) {
        var actualTotal = 0.0;
        for (final entry in logsByDate.entries) {
          final d = entry.key;
          final log = entry.value;
          if (d >= goalStart &&
              d <= today &&
              log.deletedAt == null &&
              log.value > 0) {
            actualTotal += log.value;
          }
        }
        return (
          progress: (actualTotal / target).clamp(0.0, 1.0),
          expected: null,
          progressLabel: '${_fmtNum(actualTotal)}/${_fmtNum(target)}$unitSuffix',
          paceDetailLabel: null,
        );
      }

      if (type == HabitType.anti && (habit.targetPerWeek ?? 0) > 0) {
        final allowed = habit.targetPerWeek!.clamp(1, 6);
        var cleanWeeks = 0;
        if (today >= goalStart) {
          final firstWeek = goalStart.startOfWeek;
          final lastWeek = today.startOfWeek;
          for (var w = firstWeek; w <= lastWeek; w = w.addWeeks(1)) {
            var relapses = 0;
            var hasLog = false;
            for (final d in w.weekDays) {
              if (d < goalStart || d > today) continue;
              final log = logsByDate[d];
              if (log != null && log.deletedAt == null) hasLog = true;
              if (HabitEngine.isDayRelapse(habit, log)) relapses++;
            }
            final ended = w.endOfWeek < today;
            if ((ended && relapses <= allowed) ||
                (!ended && hasLog && relapses <= allowed)) {
              cleanWeeks++;
            }
          }
        }
        return (
          progress: (cleanWeeks / target).clamp(0.0, 1.0),
          expected: null,
          progressLabel: '$cleanWeeks/${_fmtNum(target)} нед',
          paceDetailLabel: null,
        );
      }

      var actualCount = 0;
      if (today >= goalStart) {
        for (var d = goalStart; d <= today; d = d.addDays(1)) {
          if (HabitEngine.isDayCompleted(habit, logsByDate[d])) {
            actualCount++;
          }
        }
      }
      final suffix = unitSuffix.isEmpty ? ' вып.' : unitSuffix;
      return (
        progress: (actualCount / target).clamp(0.0, 1.0),
        expected: null,
        progressLabel: '$actualCount/${_fmtNum(target)}$suffix',
        paceDetailLabel: null,
      );
    }

    // Time-bound goal: [goalStart .. goalEnd]
    final LocalDate? effectiveEnd = today < goalStart
        ? null
        : (today > goalEnd ? goalEnd : today);
    final isInRange = today >= goalStart && today <= goalEnd;

    if (type == HabitType.anti && (habit.targetPerWeek ?? 0) > 0) {
      final allowed = habit.targetPerWeek!.clamp(1, 6);
      final firstWeek = goalStart.startOfWeek;
      final lastWeek = goalEnd.startOfWeek;
      var totalWeeks = 0;
      var completedWeeks = 0;
      var elapsedWeeks = 0;

      for (var w = firstWeek; w <= lastWeek; w = w.addWeeks(1)) {
        totalWeeks++;
        if (effectiveEnd != null && w <= effectiveEnd) {
          elapsedWeeks++;
          var relapses = 0;
          var hasLog = false;
          for (final d in w.weekDays) {
            if (d < goalStart || d > effectiveEnd) continue;
            final log = logsByDate[d];
            if (log != null && log.deletedAt == null) hasLog = true;
            if (HabitEngine.isDayRelapse(habit, log)) relapses++;
          }
          final isWeekEnded =
              w.endOfWeek < today || (today >= goalEnd && w == lastWeek);
          if ((isWeekEnded && relapses <= allowed) ||
              (!isWeekEnded && hasLog && relapses <= allowed)) {
            completedWeeks++;
          }
        }
      }

      final progress =
          totalWeeks == 0 ? 0.0 : (completedWeeks / totalWeeks).clamp(0.0, 1.0);
      final expected = (effectiveEnd == null || totalWeeks == 0)
          ? null
          : (elapsedWeeks / totalWeeks).clamp(0.0, 1.0);
      return (
        progress: progress,
        expected: expected,
        progressLabel: '$completedWeeks/$totalWeeks нед',
        paceDetailLabel: isInRange ? 'план на сегодня: $elapsedWeeks нед' : null,
      );
    }

    if (type == HabitType.anti) {
      final totalDays = math.max(1, goalEnd.differenceInDays(goalStart) + 1);
      final elapsedDays =
          effectiveEnd == null ? 0 : effectiveEnd.differenceInDays(goalStart) + 1;
      var cleanDays = 0;
      if (effectiveEnd != null) {
        for (var d = goalStart; d <= effectiveEnd; d = d.addDays(1)) {
          if (HabitEngine.isDayCompleted(habit, logsByDate[d])) {
            cleanDays++;
          }
        }
      }
      final progress = (cleanDays / totalDays).clamp(0.0, 1.0);
      final expected =
          effectiveEnd == null ? null : (elapsedDays / totalDays).clamp(0.0, 1.0);
      return (
        progress: progress,
        expected: expected,
        progressLabel: '$cleanDays/$totalDays дн',
        paceDetailLabel: isInRange ? 'план на сегодня: $elapsedDays дн' : null,
      );
    }

    // Standard binary / quantitative habit over [goalStart .. goalEnd]
    final totalDays = math.max(1, goalEnd.differenceInDays(goalStart) + 1);
    final elapsedDays =
        effectiveEnd == null ? 0 : effectiveEnd.differenceInDays(goalStart) + 1;

    final int totalPlanned;
    final double expectedCount;

    switch (schedule) {
      case HabitScheduleType.daily:
        totalPlanned = totalDays;
        expectedCount = elapsedDays.toDouble();
      case HabitScheduleType.specificWeekdays:
        final mask = (habit.weekdaysMask ?? 0) & 0x7F;
        if (mask == 0) {
          totalPlanned = totalDays;
          expectedCount = elapsedDays.toDouble();
        } else {
          var plannedTotal = 0;
          var plannedElapsed = 0;
          for (var d = goalStart; d <= goalEnd; d = d.addDays(1)) {
            if ((mask & (1 << (d.weekday - 1))) != 0) {
              plannedTotal++;
              if (effectiveEnd != null && d <= effectiveEnd) {
                plannedElapsed++;
              }
            }
          }
          totalPlanned = math.max(1, plannedTotal);
          expectedCount = plannedElapsed.toDouble();
        }
      case HabitScheduleType.everyNDays:
        final interval = math.max(2, habit.intervalDays ?? 2);
        totalPlanned = math.max(1, ((totalDays - 1) ~/ interval) + 1);
        expectedCount = elapsedDays <= 0
            ? 0.0
            : (((elapsedDays - 1) ~/ interval) + 1).toDouble();
      case HabitScheduleType.timesPerWeek:
        final target = (habit.targetPerWeek ?? 3).clamp(1, 6);
        totalPlanned = math.max(1, ((totalDays * target) / 7.0).round());
        expectedCount =
            elapsedDays <= 0 ? 0.0 : (elapsedDays / totalDays) * totalPlanned;
    }

    final expected = effectiveEnd == null
        ? null
        : (expectedCount / totalPlanned).clamp(0.0, 1.0);

    if (type == HabitType.quantitative && (habit.targetValue ?? 0) > 0) {
      final targetTotal = habit.targetValue! * totalPlanned;
      var actualTotal = 0.0;
      for (final entry in logsByDate.entries) {
        final d = entry.key;
        final log = entry.value;
        if (d >= goalStart &&
            d <= goalEnd &&
            log.deletedAt == null &&
            log.value > 0) {
          actualTotal += log.value;
        }
      }
      final unitSuffix = habit.unit != null && habit.unit!.trim().isNotEmpty
          ? ' ${habit.unit!.trim()}'
          : '';
      return (
        progress: targetTotal <= 0
            ? 0.0
            : (actualTotal / targetTotal).clamp(0.0, 1.0),
        expected: expected,
        progressLabel:
            '${_fmtNum(actualTotal)}/${_fmtNum(targetTotal)}$unitSuffix',
        paceDetailLabel: isInRange
            ? 'план на сегодня: ${_fmtNum(habit.targetValue! * expectedCount)}$unitSuffix'
            : null,
      );
    }

    // Flexible cumulative completion count (overperformance compensates missed days/weeks)
    var actualCount = 0;
    for (var d = goalStart; d <= goalEnd; d = d.addDays(1)) {
      if (HabitEngine.isDayCompleted(habit, logsByDate[d])) {
        actualCount++;
      }
    }

    return (
      progress: (actualCount / totalPlanned).clamp(0.0, 1.0),
      expected: expected,
      progressLabel: '$actualCount/$totalPlanned вып.',
      paceDetailLabel:
          isInRange ? 'план на сегодня: ${_fmtNum(expectedCount)}' : null,
    );
  }

  static double? _computeLinearExpected({
    required LocalDate startDate,
    required LocalDate? targetDate,
    required LocalDate today,
  }) {
    if (targetDate == null) return null;
    if (today < startDate) return 0.0;
    if (today >= targetDate) return 1.0;
    final totalDays = targetDate.differenceInDays(startDate) + 1;
    if (totalDays <= 0) return 1.0;
    final elapsedDays = today.differenceInDays(startDate) + 1;
    return (elapsedDays / totalDays).clamp(0.0, 1.0);
  }

  static ReviewPeriodMetrics computeReviewMetrics({
    required LocalDate periodStart,
    required LocalDate periodEnd,
    required List<Task> tasks,
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> habitLogsByHabit,
    required Map<LocalDate, HealthDailyLog> healthLogsByDate,
    required List<Goal> goals,
  }) {
    var tasksCompletedCount = 0;
    for (final t in tasks) {
      if (t.deletedAt != null || t.completedAt == null) continue;
      if (TaskStatus.fromValue(t.status) != TaskStatus.done) continue;
      final completedDate = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(t.completedAt!),
      );
      if (completedDate >= periodStart && completedDate <= periodEnd) {
        tasksCompletedCount++;
      }
    }

    var habitCompleted = 0;
    var habitDue = 0;
    for (var d = periodStart; d <= periodEnd; d = d.addDays(1)) {
      for (final h in habits) {
        if (h.deletedAt != null || h.isArchived) continue;
        final logs = habitLogsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
        final isDone = HabitEngine.isDayCompleted(h, logs[d]);
        final isDue = HabitEngine.isDueOn(habit: h, date: d, logsByDate: logs);
        if (isDue || isDone) {
          habitDue++;
          if (isDone) habitCompleted++;
        }
      }
    }
    final habitPercent =
        habitDue == 0 ? 0 : ((habitCompleted / habitDue) * 100).round().clamp(0, 100);

    double sleepSum = 0;
    var sleepCount = 0;
    double moodSum = 0;
    var moodCount = 0;
    double energySum = 0;
    var energyCount = 0;
    var workoutsCount = 0;

    for (var d = periodStart; d <= periodEnd; d = d.addDays(1)) {
      final hl = healthLogsByDate[d];
      if (hl == null || hl.deletedAt != null) continue;
      if (hl.sleepHours != null) {
        sleepSum += hl.sleepHours!;
        sleepCount++;
      }
      if (hl.mood != null) {
        moodSum += hl.mood!;
        moodCount++;
      }
      if (hl.energy != null) {
        energySum += hl.energy!;
        energyCount++;
      }
      if (hl.workoutFlag) {
        workoutsCount++;
      }
    }

    var activeGoals = 0;
    var achievedGoals = 0;
    for (final g in goals) {
      if (g.deletedAt != null) continue;
      final st = GoalStatus.fromValue(g.status);
      if (st == GoalStatus.active) activeGoals++;
      if (st == GoalStatus.achieved) achievedGoals++;
    }

    return ReviewPeriodMetrics(
      tasksCompletedCount: tasksCompletedCount,
      habitPercent: habitPercent,
      habitCompletedDays: habitCompleted,
      habitDueDays: habitDue,
      avgSleepHours: sleepCount > 0 ? sleepSum / sleepCount : null,
      avgMood: moodCount > 0 ? moodSum / moodCount : null,
      avgEnergy: energyCount > 0 ? energySum / energyCount : null,
      workoutsCount: workoutsCount,
      activeGoalsCount: activeGoals,
      achievedGoalsCount: achievedGoals,
    );
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
