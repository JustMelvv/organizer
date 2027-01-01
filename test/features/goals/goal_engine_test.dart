import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/goals/domain/goal_engine.dart';
import 'package:personal_os/features/goals/domain/goal_models.dart';

Goal _makeGoal({
  String id = 'g-1',
  String title = 'Цель',
  String horizon = 'quarter',
  String periodKey = '2026-Q4',
  String? startDate,
  String? targetDate,
  String status = 'active',
  String progressMode = 'auto',
  double targetValue = 100.0,
  double currentValue = 0.0,
  String? unit,
}) {
  return Goal(
    id: id,
    title: title,
    descriptionMd: null,
    areaId: null,
    horizon: horizon,
    periodKey: periodKey,
    startDate: startDate,
    targetDate: targetDate,
    status: status,
    progressMode: progressMode,
    targetValue: targetValue,
    currentValue: currentValue,
    unit: unit,
    colorToken: 'indigo',
    sortOrder: 'V',
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

Project _makeProject(String id, String name) => Project(
      id: id,
      areaId: null,
      name: name,
      descriptionMd: null,
      icon: null,
      colorToken: null,
      status: 'active',
      useStatusSections: false,
      visibleStatusesJson: null,
      isMultiwork: false,
      sortOrder: 'V',
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

Task _makeTask(
  String id, {
  String? projectId,
  String status = 'todo',
  int? completedAt,
}) =>
    Task(
      id: id,
      title: id,
      descriptionMd: null,
      areaId: null,
      projectId: projectId,
      sectionId: null,
      status: status,
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: null,
      scheduledTime: null,
      deadline: null,
      recurrenceJson: null,
      reminderOffsetsJson: null,
      sortOrder: 'V',
      completedAt: completedAt,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

Habit _makeHabit(
  String id,
  String anchorDate, {
  String habitType = 'binary',
  String scheduleType = 'daily',
  int? targetPerWeek,
  int? weekdaysMask,
  int? intervalDays,
  double? targetValue,
  String? unit,
}) =>
    Habit(
      id: id,
      name: id,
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
      unit: unit,
      reminderTime: null,
      sortOrder: 'V',
      isArchived: false,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

HabitLog _makeLog(
  String habitId,
  LocalDate date, {
  String status = 'completed',
  double value = 1.0,
}) =>
    HabitLog(
      id: '$habitId:${date.toIsoString()}',
      habitId: habitId,
      dateKey: date.toIsoString(),
      status: status,
      value: value,
      updatedAt: 1000,
      deletedAt: null,
    );

EntityLink _makeLink({
  required String id,
  required String goalId,
  required String targetType,
  required String targetId,
  double weight = 1.0,
}) =>
    EntityLink(
      id: id,
      sourceType: EntityLinkType.goal,
      sourceId: goalId,
      targetType: targetType,
      targetId: targetId,
      relation: switch (targetType) {
        EntityLinkType.project => EntityLinkRelation.goalToProject,
        EntityLinkType.habit => EntityLinkRelation.goalToHabit,
        _ => EntityLinkRelation.goalToTask,
      },
      weight: weight,
      createdAt: 1000,
      deletedAt: null,
    );

void main() {
  final today = LocalDate(2026, 11, 26);

  group('GoalPeriodHelper', () {
    test('formats quarters, ISO weeks, months, and goal date ranges', () {
      expect(GoalPeriodHelper.currentQuarterKey(today), '2026-Q4');
      expect(GoalPeriodHelper.isoWeekKey(today), '2026-W48');
      expect(GoalPeriodHelper.monthKey(today), '2026-11');
      expect(GoalPeriodHelper.formatPeriodKeyRussian('2026-Q4'), '4 кв. 2026');
      expect(
        GoalPeriodHelper.formatPeriodKeyRussian('2026-W48'),
        'Неделя 48 · 2026',
      );
      expect(
        GoalPeriodHelper.formatPeriodKeyRussian('2026-11'),
        'Ноябрь 2026',
      );

      final weekBounds = GoalPeriodHelper.reviewBounds(ReviewType.weekly, today);
      expect(weekBounds.start, LocalDate(2026, 11, 23));
      expect(weekBounds.end, LocalDate(2026, 11, 29));
      expect(weekBounds.periodKey, '2026-W48');

      final monthBounds =
          GoalPeriodHelper.reviewBounds(ReviewType.monthly, today);
      expect(monthBounds.start, LocalDate(2026, 11, 1));
      expect(monthBounds.end, LocalDate(2026, 11, 30));

      final quarterPreset =
          GoalPeriodHelper.presetDates(GoalHorizon.quarter, today);
      expect(quarterPreset.start, today);
      expect(quarterPreset.end, LocalDate(2027, 2, 26));

      final indefinitePreset =
          GoalPeriodHelper.presetDates(GoalHorizon.indefinite, today);
      expect(indefinitePreset.end, isNull);
    });
  });

  group('GoalEngine.evaluateGoal', () {
    test('evaluates daily habit cumulatively over 30-day goal instead of 100% after 1 week', () {
      final start = LocalDate(2026, 11, 1);
      final end = LocalDate(2026, 11, 30); // 30 days
      final evalToday = LocalDate(2026, 11, 7); // 7 days in

      final goal = _makeGoal(
        horizon: 'month',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
      );
      final habit = _makeHabit('h-daily', start.toIsoString());
      final logs = <LocalDate, HabitLog>{
        for (var i = 0; i < 7; i++) start.addDays(i): _makeLog('h-daily', start.addDays(i)),
      };

      final summary = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-h',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-daily',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-daily': logs},
        today: evalToday,
      );

      expect(summary.usedAutoCalculation, isTrue);
      // 7 / 30 = 23.33% -> 23%
      expect(summary.percent, 23);
      expect(summary.breakdownLabel, '7/30 вып.');
      expect(summary.paceStatus, GoalPaceStatus.onTrack);
    });

    test('evaluates timesPerWeek habit over 12-week goal with flexible compensation', () {
      final start = LocalDate(2026, 11, 2); // Monday
      final end = start.addDays(83); // 84 days = 12 weeks -> plan 36
      final evalToday = start.addDays(6); // Sunday of week 1

      final goal = _makeGoal(
        horizon: 'quarter',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
      );
      final habit = _makeHabit(
        'h-weekly',
        start.toIsoString(),
        scheduleType: 'times_per_week',
        targetPerWeek: 3,
      );

      // Case 1: 3/3 in week 1 -> 3/36 = 8%, onTrack
      final logs3 = <LocalDate, HabitLog>{
        start: _makeLog('h-weekly', start),
        start.addDays(2): _makeLog('h-weekly', start.addDays(2)),
        start.addDays(4): _makeLog('h-weekly', start.addDays(4)),
      };
      final sum3 = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-1',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-weekly',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-weekly': logs3},
        today: evalToday,
      );
      expect(sum3.percent, 8);
      expect(sum3.breakdownLabel, '3/36 вып.');
      expect(sum3.paceStatus, GoalPaceStatus.onTrack);

      // Case 2: 5 executions in week 1 -> flexible credit 5/36 = 14%, ahead
      final logs5 = <LocalDate, HabitLog>{
        for (var i = 0; i < 5; i++)
          start.addDays(i): _makeLog('h-weekly', start.addDays(i)),
      };
      final sum5 = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-1',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-weekly',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-weekly': logs5},
        today: evalToday,
      );
      expect(sum5.percent, 14);
      expect(sum5.breakdownLabel, '5/36 вып.');
      expect(sum5.paceStatus, GoalPaceStatus.onTrack); // delta 14% - 8% = 6% < 8%

      // 7 executions in week 1 -> delta 7/36 - 3/36 = 11% -> ahead
      final logs7 = <LocalDate, HabitLog>{
        for (var i = 0; i < 7; i++)
          start.addDays(i): _makeLog('h-weekly', start.addDays(i)),
      };
      final sum7 = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-1',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-weekly',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-weekly': logs7},
        today: evalToday,
      );
      expect(sum7.percent, 19);
      expect(sum7.paceStatus, GoalPaceStatus.ahead);
    });

    test('evaluates quantitative habit by total volume over goal timeframe', () {
      final start = LocalDate(2026, 11, 1);
      final end = LocalDate(2026, 11, 10); // 10 days -> 5 * 10 = 50 км
      final goal = _makeGoal(
        horizon: 'custom',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
      );
      final habit = _makeHabit(
        'h-run',
        start.toIsoString(),
        habitType: 'quantitative',
        scheduleType: 'daily',
        targetValue: 5.0,
        unit: 'км',
      );
      final logs = <LocalDate, HabitLog>{
        start: _makeLog('h-run', start, status: 'completed', value: 12.0),
        start.addDays(1): _makeLog('h-run', start.addDays(1), status: 'completed', value: 8.0),
      };

      final summary = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-run',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-run',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-run': logs},
        today: start.addDays(3),
      );

      expect(summary.percent, 40);
      expect(summary.breakdownLabel, '20/50 км');
    });

    test('evaluates daily and weekly-limit anti-habits over goal timeframe', () {
      final start = LocalDate(2026, 11, 2); // Monday
      final end = start.addDays(13); // 14 days = 2 weeks
      final evalToday = start.addDays(8); // Tuesday of week 2

      final goal = _makeGoal(
        horizon: 'custom',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
      );
      final dailyAnti = _makeHabit(
        'h-anti-d',
        start.toIsoString(),
        habitType: 'anti',
      );
      final weeklyAnti = _makeHabit(
        'h-anti-w',
        start.toIsoString(),
        habitType: 'anti',
        targetPerWeek: 1,
      );

      final dailyLogs = <LocalDate, HabitLog>{
        for (var i = 0; i < 7; i++)
          start.addDays(i): _makeLog('h-anti-d', start.addDays(i)),
      };
      final weeklyLogs = <LocalDate, HabitLog>{
        start: _makeLog('h-anti-w', start), // week 1 clean
        start.addDays(7): _makeLog('h-anti-w', start.addDays(7), status: 'relapse'),
        start.addDays(8): _makeLog('h-anti-w', start.addDays(8), status: 'relapse'), // 2 relapses > 1
      };

      final sumDaily = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-ad',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-anti-d',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[dailyAnti],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-anti-d': dailyLogs},
        today: evalToday,
      );
      expect(sumDaily.percent, 50); // 7 / 14
      expect(sumDaily.breakdownLabel, '7/14 дн');

      final sumWeekly = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-aw',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-anti-w',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[weeklyAnti],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-anti-w': weeklyLogs},
        today: evalToday,
      );
      expect(sumWeekly.percent, 50); // 1 / 2 weeks
      expect(sumWeekly.breakdownLabel, '1/2 нед');
    });

    test('evaluates indefinite goal with habit against goal.targetValue', () {
      final start = LocalDate(2026, 11, 1);
      final goal = _makeGoal(
        horizon: 'indefinite',
        periodKey: 'indefinite',
        startDate: start.toIsoString(),
        targetDate: null,
        targetValue: 50,
        unit: 'трен.',
      );
      final habit = _makeHabit('h-indef', start.toIsoString());
      final logs = <LocalDate, HabitLog>{
        for (var i = 0; i < 10; i++)
          start.addDays(i): _makeLog('h-indef', start.addDays(i)),
      };

      final summary = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-ind',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-indef',
          ),
        ],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-indef': logs},
        today: start.addDays(15),
      );

      expect(summary.targetDate, isNull);
      expect(summary.expectedProgress, isNull);
      expect(summary.paceStatus, GoalPaceStatus.none);
      expect(summary.percent, 20);
      expect(summary.breakdownLabel, '10/50 трен.');
    });

    test('combines weighted links across projects, tasks, and habits', () {
      final start = LocalDate(2026, 11, 1);
      final end = LocalDate(2026, 11, 10);
      final goal = _makeGoal(
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
      );
      final proj = _makeProject('p-1', 'Проект');
      final tasks = <Task>[
        _makeTask('t-1', projectId: 'p-1', status: 'done'),
        _makeTask('t-2', projectId: 'p-1', status: 'done'),
      ];
      final habit = _makeHabit('h-1', start.toIsoString());
      final logs = <LocalDate, HabitLog>{
        start: _makeLog('h-1', start),
        start.addDays(1): _makeLog('h-1', start.addDays(1)), // 2/10 = 0.2
      };

      // Project weight 3.0 (100%) + Habit weight 1.0 (20%) => (3*1.0 + 1*0.2)/4 = 0.8 (80%)
      final summary = GoalEngine.evaluateGoal(
        goal: goal,
        links: <EntityLink>[
          _makeLink(
            id: 'l-p',
            goalId: goal.id,
            targetType: EntityLinkType.project,
            targetId: 'p-1',
            weight: 3.0,
          ),
          _makeLink(
            id: 'l-h',
            goalId: goal.id,
            targetType: EntityLinkType.habit,
            targetId: 'h-1',
            weight: 1.0,
          ),
        ],
        projects: <Project>[proj],
        tasks: tasks,
        habits: <Habit>[habit],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{'h-1': logs},
        today: start.addDays(2),
      );

      expect(summary.usedAutoCalculation, isTrue);
      expect(summary.percent, 80);
      expect(summary.linkEvaluations.length, 2);
      expect(summary.linkEvaluations.first.sharePercent, 75);
      expect(summary.linkEvaluations.last.sharePercent, 25);
    });

    test('flags overdue and ready-to-complete goals without auto-closing status', () {
      final start = LocalDate(2026, 11, 1);
      final end = LocalDate(2026, 11, 10);

      final overdueGoal = _makeGoal(
        id: 'g-over',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
        progressMode: 'manual',
        currentValue: 40,
        targetValue: 100,
      );
      final overdueSummary = GoalEngine.evaluateGoal(
        goal: overdueGoal,
        links: const <EntityLink>[],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: const <Habit>[],
        habitLogsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        today: LocalDate(2026, 11, 15),
      );
      expect(overdueSummary.isOverdue, isTrue);
      expect(overdueSummary.paceStatus, GoalPaceStatus.overdue);
      expect(overdueSummary.paceLabel, 'Просрочена на 5 дн');

      final readyGoal = _makeGoal(
        id: 'g-ready',
        startDate: start.toIsoString(),
        targetDate: end.toIsoString(),
        progressMode: 'manual',
        currentValue: 100,
        targetValue: 100,
      );
      final readySummary = GoalEngine.evaluateGoal(
        goal: readyGoal,
        links: const <EntityLink>[],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: const <Habit>[],
        habitLogsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        today: LocalDate(2026, 11, 5),
      );
      expect(readySummary.isReadyToComplete, isTrue);
      expect(readySummary.isOverdue, isFalse);
      expect(readySummary.percent, 100);
    });

    test('falls back cleanly for legacy goals without startDate and targetDate', () {
      final legacyGoal = _makeGoal(
        horizon: 'quarter',
        periodKey: '2026-Q4',
        startDate: null,
        targetDate: null,
      );
      final summary = GoalEngine.evaluateGoal(
        goal: legacyGoal,
        links: const <EntityLink>[],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: const <Habit>[],
        habitLogsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        today: today,
      );

      expect(summary.startDate, LocalDate(2026, 10, 1));
      expect(summary.targetDate, LocalDate(2026, 12, 31));
    });

    test('uses manual progress when mode is manual and 100% when achieved', () {
      final manualGoal = _makeGoal(
        progressMode: 'manual',
        currentValue: 12,
        targetValue: 24,
        unit: 'книг',
      );
      final manualSummary = GoalEngine.evaluateGoal(
        goal: manualGoal,
        links: const <EntityLink>[],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: const <Habit>[],
        habitLogsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        today: today,
      );
      expect(manualSummary.usedAutoCalculation, isFalse);
      expect(manualSummary.percent, 50);
      expect(manualSummary.breakdownLabel, '12/24 книг');

      final achievedGoal = _makeGoal(status: 'achieved', currentValue: 10);
      final achievedSummary = GoalEngine.evaluateGoal(
        goal: achievedGoal,
        links: const <EntityLink>[],
        projects: const <Project>[],
        tasks: const <Task>[],
        habits: const <Habit>[],
        habitLogsByHabit: const <String, Map<LocalDate, HabitLog>>{},
        today: today,
      );
      expect(achievedSummary.percent, 100);
    });
  });

  group('GoalEngine.computeReviewMetrics', () {
    test('aggregates tasks, habits, health logs, and goals for a review period', () {
      final mon = LocalDate(2026, 11, 23);
      final sun = LocalDate(2026, 11, 29);
      final completedInWeek = DateTime(2026, 11, 25, 14, 0).millisecondsSinceEpoch;
      final completedOutside = DateTime(2026, 11, 10, 14, 0).millisecondsSinceEpoch;

      final metrics = GoalEngine.computeReviewMetrics(
        periodStart: mon,
        periodEnd: sun,
        tasks: <Task>[
          _makeTask('t1', status: 'done', completedAt: completedInWeek),
          _makeTask('t2', status: 'done', completedAt: completedOutside),
        ],
        habits: <Habit>[_makeHabit('h1', mon.toIsoString())],
        habitLogsByHabit: <String, Map<LocalDate, HabitLog>>{
          'h1': <LocalDate, HabitLog>{
            mon: _makeLog('h1', mon),
          },
        },
        healthLogsByDate: <LocalDate, HealthDailyLog>{
          mon: HealthDailyLog(
            dateKey: mon.toIsoString(),
            sleepHours: 8.0,
            sleepQuality: 4,
            mood: 4,
            energy: 5,
            weightKg: 74.0,
            workoutFlag: true,
            workoutType: 'Бег',
            notesMd: null,
            createdAt: 1000,
            updatedAt: 1000,
            deletedAt: null,
          ),
        },
        goals: <Goal>[
          _makeGoal(id: 'g1', status: 'active'),
          _makeGoal(id: 'g2', status: 'achieved'),
        ],
      );

      expect(metrics.tasksCompletedCount, 1);
      expect(metrics.habitCompletedDays, 1);
      expect(metrics.habitDueDays, 7);
      expect(metrics.avgSleepHours, 8.0);
      expect(metrics.avgEnergy, 5.0);
      expect(metrics.workoutsCount, 1);
      expect(metrics.activeGoalsCount, 1);
      expect(metrics.achievedGoalsCount, 1);
    });
  });
}
