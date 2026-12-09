import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/date/local_date.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/sync/sync_providers.dart';
import '../../platform/platform_info.dart';
import '../habits/domain/habit_engine.dart';
import '../habits/domain/habit_models.dart';
import '../habits/presentation/habits_providers.dart';
import '../health/presentation/health_providers.dart';
import '../health/presentation/widgets/daily_note_editor_screen.dart';
import '../tasks/domain/task_models.dart';
import '../tasks/presentation/tasks_providers.dart';
import '../tasks/presentation/widgets/project_area_dialogs.dart';
import '../tasks/presentation/widgets/task_detail_panel.dart';
import '../tasks/presentation/widgets/task_row.dart';

/// Unified daily cockpit screen ("Сегодня", PLAN.md §7.2).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _medicationsExpanded = true;
  bool _habitsExpanded = true;
  bool _completedHabitsExpanded = false;
  bool _overdueExpanded = true;
  bool _completedTodayExpanded = false;
  String? _selectedTodayTaskId;
  Timer? _clockRefreshTimer;

  @override
  void initState() {
    super.initState();
    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      _clockRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clockRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _tapHabitChip(Habit habit, LocalDate today) async {
    if (PlatformInfo.isMobile) {
      HapticFeedback.lightImpact();
    }
    final repo = ref.read(habitRepositoryProvider);
    switch (HabitType.fromValue(habit.habitType)) {
      case HabitType.binary:
      case HabitType.medication:
        await repo.toggleBinaryDay(habit, today);
      case HabitType.quantitative:
        await repo.incrementQuantitativeDay(habit, today);
      case HabitType.anti:
        await repo.toggleAntiCleanDay(habit, today);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = LocalDate.today();
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;

    final settings = ref.watch(appSettingsProvider).asData?.value;
    final autoUrgentDays = settings?.autoUrgentDays ?? 2;
    final atRiskHour = settings?.habitAtRiskHour ?? 19;

    final allTasksAsync = ref.watch(allTasksProvider);
    final habitsAsync = ref.watch(habitsProvider);
    if ((allTasksAsync.hasError && !allTasksAsync.hasValue) ||
        (habitsAsync.hasError && !habitsAsync.hasValue)) {
      return ColoredBox(
        color: c.bgCanvas,
        child: EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Не удалось загрузить данные дня',
          description: 'Проверьте базу данных и повторите.',
          action: AppButton(
            label: 'Повторить',
            onPressed: () {
              ref.invalidate(allTasksProvider);
              ref.invalidate(habitsProvider);
            },
          ),
        ),
      );
    }

    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final allTasks = allTasksAsync.asData?.value ?? const <Task>[];
    final allSubtasks =
        ref.watch(allSubtasksProvider).asData?.value ?? const <Subtask>[];
    final allTaskTags =
        ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[];

    final habits = (habitsAsync.asData?.value ?? const <Habit>[])
        .where((h) => !HabitEngine.isMedicationExpired(h, today))
        .toList();
    final logsByHabit = ref.watch(habitLogsMapProvider);

    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};
    final tagById = <String, Tag>{for (final t in tags) t.id: t};
    final subtasksByTask = <String, List<Subtask>>{};
    for (final s in allSubtasks) {
      subtasksByTask.putIfAbsent(s.taskId, () => <Subtask>[]).add(s);
    }
    final tagsByTask = <String, List<Tag>>{};
    for (final tt in allTaskTags) {
      final tag = tagById[tt.tagId];
      if (tag != null) {
        tagsByTask.putIfAbsent(tt.taskId, () => <Tag>[]).add(tag);
      }
    }

    // Evaluate habits due today, separating daily/scheduled habits from weekly goals.
    final dailyHabitItems =
        <({Habit habit, HabitEvaluation eval, Map<LocalDate, HabitLog> logs})>[];
    final weeklyHabitItems =
        <({Habit habit, HabitEvaluation eval, Map<LocalDate, HabitLog> logs})>[];

    bool isWeeklyHabit(Habit h, HabitEvaluation eval) {
      if (HabitType.fromValue(h.habitType) == HabitType.anti) {
        return false;
      }
      return HabitScheduleType.fromValue(h.scheduleType) ==
              HabitScheduleType.timesPerWeek ||
          eval.weeklyTarget != null;
    }

    int riskRank(HabitRiskState s) => switch (s) {
          HabitRiskState.atRisk => 0,
          HabitRiskState.weekFailed => 1,
          HabitRiskState.onTrack => 2,
          HabitRiskState.completedToday => 3,
        };

    int compareByImportance(
      ({Habit habit, HabitEvaluation eval, Map<LocalDate, HabitLog> logs}) a,
      ({Habit habit, HabitEvaluation eval, Map<LocalDate, HabitLog> logs}) b,
    ) {
      if (a.eval.isCompletedToday != b.eval.isCompletedToday) {
        return a.eval.isCompletedToday ? 1 : -1;
      }
      final areaCmp = HabitEngine.compareWithArea(a.habit, b.habit, areaById);
      if (areaCmp != 0) return areaCmp;
      final riskCmp =
          riskRank(a.eval.riskState).compareTo(riskRank(b.eval.riskState));
      if (riskCmp != 0) return riskCmp;
      final freqCmp = HabitEngine.compareByFrequency(a.habit, b.habit);
      if (freqCmp != 0) return freqCmp;
      final streakCmp = b.eval.currentStreak.compareTo(a.eval.currentStreak);
      if (streakCmp != 0) return streakCmp;
      final todCmp = HabitTimeOfDay.fromValue(a.habit.timeOfDay)
          .index
          .compareTo(HabitTimeOfDay.fromValue(b.habit.timeOfDay).index);
      if (todCmp != 0) return todCmp;
      return a.habit.name.compareTo(b.habit.name);
    }

    for (final h in habits) {
      final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
      final eval = HabitEngine.evaluate(
        habit: h,
        logsByDate: logs,
        today: today,
        defaultAtRiskHour: atRiskHour,
      );
      if (isWeeklyHabit(h, eval)) {
        // Hide weekly habits on Today once completed today or weekly target met.
        final targetMet = eval.weeklyTarget != null &&
            !eval.isAntiWeeklyLimit &&
            eval.doneThisWeek >= eval.weeklyTarget!;
        if (!eval.isCompletedToday && !targetMet) {
          weeklyHabitItems.add((habit: h, eval: eval, logs: logs));
        }
      } else if (eval.isDueToday || eval.isCompletedToday) {
        dailyHabitItems.add((habit: h, eval: eval, logs: logs));
      }
    }

    dailyHabitItems.sort(compareByImportance);
    weeklyHabitItems.sort(compareByImportance);

    final medicationItems = dailyHabitItems
        .where(
          (i) => HabitType.fromValue(i.habit.habitType) == HabitType.medication,
        )
        .toList();
    final otherDailyHabitItems = dailyHabitItems
        .where(
          (i) => HabitType.fromValue(i.habit.habitType) != HabitType.medication,
        )
        .toList();

    final medsDone =
        medicationItems.where((i) => i.eval.isCompletedToday).length;
    final otherHabitsDone =
        otherDailyHabitItems.where((i) => i.eval.isCompletedToday).length;
    final habitsDone = medsDone + otherHabitsDone;

    // Tasks for Today & Overdue
    final overdueTasks = allTasks
        .where((t) => TaskViewPredicates.isOverdue(t, today))
        .toList();
    final dueTodayTasks = allTasks
        .where((t) => TaskViewPredicates.isDueToday(t, today))
        .toList();
    final completedTodayTaskList = allTasks.where((t) {
      if (t.deletedAt != null || t.completedAt == null) return false;
      if (!TaskStatus.fromValue(t.status).isClosed) return false;
      final completedDate = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(t.completedAt!),
      );
      return completedDate == today;
    }).toList()
      ..sort(
        (a, b) => (b.completedAt ?? 0).compareTo(a.completedAt ?? 0),
      );
    final completedTodayTasks = completedTodayTaskList.length;
    final totalTodayTasks = dueTodayTasks.length + completedTodayTasks;

    final timedTodayTasks = <Task>[];
    final focusTodayTasks = <Task>[];
    final regularTodayTasks = <Task>[];
    for (final t in dueTodayTasks) {
      final hasTime = t.scheduledTime != null && t.scheduledTime!.isNotEmpty;
      if (t.isEvent || hasTime) {
        timedTodayTasks.add(t);
      } else if (t.isImportant ||
          TaskUrgencyHelper.isEffectiveUrgent(
            t,
            today,
            thresholdDays: autoUrgentDays,
          )) {
        focusTodayTasks.add(t);
      } else {
        regularTodayTasks.add(t);
      }
    }
    timedTodayTasks.sort((a, b) {
      final ta = a.scheduledTime ?? '99:99';
      final tb = b.scheduledTime ?? '99:99';
      final tCmp = ta.compareTo(tb);
      if (tCmp != 0) return tCmp;
      return a.sortOrder.compareTo(b.sortOrder);
    });
    focusTodayTasks.sort((a, b) {
      final aBoth = a.isImportant &&
          TaskUrgencyHelper.isEffectiveUrgent(
            a,
            today,
            thresholdDays: autoUrgentDays,
          );
      final bBoth = b.isImportant &&
          TaskUrgencyHelper.isEffectiveUrgent(
            b,
            today,
            thresholdDays: autoUrgentDays,
          );
      if (aBoth != bBoth) return aBoth ? -1 : 1;
      final da = a.deadline ?? '9999-12-31';
      final db = b.deadline ?? '9999-12-31';
      final dCmp = da.compareTo(db);
      if (dCmp != 0) return dCmp;
      return a.sortOrder.compareTo(b.sortOrder);
    });
    regularTodayTasks.sort((a, b) {
      final aInProg = TaskStatus.fromValue(a.status) == TaskStatus.inProgress;
      final bInProg = TaskStatus.fromValue(b.status) == TaskStatus.inProgress;
      if (aInProg != bInProg) return aInProg ? -1 : 1;
      return a.sortOrder.compareTo(b.sortOrder);
    });

    final taskRepo = ref.read(taskRepositoryProvider);

    Widget buildTaskTile(Task t, {required bool showSideInspector}) {
      final subs = subtasksByTask[t.id] ?? const <Subtask>[];
      return TaskRow(
        task: t,
        project: t.projectId != null ? projectById[t.projectId] : null,
        area: t.areaId != null ? areaById[t.areaId] : null,
        tags: tagsByTask[t.id] ?? const <Tag>[],
        subtaskDone: subs.where((s) => s.isDone).length,
        subtaskTotal: subs.length,
        autoUrgentDays: autoUrgentDays,
        today: today,
        hideScheduledDateIf: today,
        selected: showSideInspector && _selectedTodayTaskId == t.id,
        onToggleComplete: () => taskRepo.toggleTaskCompletion(t, today: today),
        onTap: () {
          if (showSideInspector) {
            setState(() => _selectedTodayTaskId = t.id);
          } else {
            openTaskDetailObsidian(context, taskId: t.id);
          }
        },
        onDoubleTap: showSideInspector
            ? () {
                setState(() => _selectedTodayTaskId = t.id);
                ref.read(fullWindowTaskIdProvider.notifier).select(t.id);
              }
            : null,
        onDelete: () async {
          final confirmed = await showConfirmDeleteDialog(
            context,
            title: t.isEvent
                ? 'Удалить событие «${t.title}»?'
                : 'Удалить задачу «${t.title}»?',
            message: 'Это действие нельзя отменить.',
          );
          if (!confirmed || !mounted) return;
          if (_selectedTodayTaskId == t.id) {
            setState(() => _selectedTodayTaskId = null);
          }
          await taskRepo.deleteTask(t.id);
        },
      );
    }

    IconData timeOfDayIcon(HabitTimeOfDay tod) => switch (tod) {
          HabitTimeOfDay.morning => Icons.wb_sunny_outlined,
          HabitTimeOfDay.afternoon => Icons.light_mode_outlined,
          HabitTimeOfDay.evening => Icons.nights_stay_outlined,
          HabitTimeOfDay.anytime => Icons.all_inclusive_rounded,
        };

    Widget buildMedicationsSection({required bool compactPanel}) {
      if (medicationItems.isEmpty) return const SizedBox.shrink();
      var takenDoses = 0;
      var totalDoses = 0;
      for (final item in medicationItems) {
        final doseCount = HabitEngine.medicationDoseCount(item.habit);
        if (doseCount <= 1) {
          totalDoses += 1;
          if (item.eval.isCompletedToday) takenDoses += 1;
        } else {
          totalDoses += doseCount;
          takenDoses += HabitEngine.medicationDosesDoneCount(
            item.habit,
            item.logs[today],
          );
        }
      }
      final activeMeds =
          medicationItems.where((i) => !i.eval.isCompletedToday).toList();
      final doneMeds =
          medicationItems.where((i) => i.eval.isCompletedToday).toList();
      final orderedMeds = [...activeMeds, ...doneMeds];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CollapsibleSectionHeader(
            title: 'Лекарства',
            countLabel: '$takenDoses/$totalDoses',
            accentColor: totalDoses > 0 && takenDoses == totalDoses
                ? c.semanticSuccess
                : c.textSecondary,
            expanded: _medicationsExpanded,
            onToggle: () =>
                setState(() => _medicationsExpanded = !_medicationsExpanded),
          ),
          if (_medicationsExpanded) ...<Widget>[
            const SizedBox(height: 8),
            for (var idx = 0; idx < orderedMeds.length; idx++) ...<Widget>[
              if (idx > 0) const SizedBox(height: 6),
              Opacity(
                opacity: orderedMeds[idx].eval.isCompletedToday ? 0.78 : 1.0,
                child: _TodayHabitTile(
                  habit: orderedMeds[idx].habit,
                  eval: orderedMeds[idx].eval,
                  todayLog: orderedMeds[idx].logs[today],
                  today: today,
                  area: orderedMeds[idx].habit.areaId != null
                      ? areaById[orderedMeds[idx].habit.areaId]
                      : null,
                  compactPanel: compactPanel,
                  onTap: () => _tapHabitChip(orderedMeds[idx].habit, today),
                  onToggleDose: (doseIdx) => ref
                      .read(habitRepositoryProvider)
                      .toggleMedicationDose(
                        orderedMeds[idx].habit,
                        today,
                        doseIdx,
                      ),
                ),
              ),
            ],
          ],
        ],
      );
    }

    Widget buildHabitsSections({required bool compactPanel}) {
      final totalDaily = otherDailyHabitItems.length;
      final progress = totalDaily == 0 ? 0.0 : otherHabitsDone / totalDaily;
      final activeDaily =
          otherDailyHabitItems.where((i) => !i.eval.isCompletedToday).toList();
      final doneDaily =
          otherDailyHabitItems.where((i) => i.eval.isCompletedToday).toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CollapsibleSectionHeader(
            title: 'Привычки на сегодня',
            countLabel: '$otherHabitsDone/$totalDaily',
            accentColor: totalDaily > 0 && otherHabitsDone == totalDaily
                ? c.semanticSuccess
                : null,
            expanded: _habitsExpanded,
            onToggle: () => setState(() => _habitsExpanded = !_habitsExpanded),
          ),
          if (_habitsExpanded) ...<Widget>[
            if (totalDaily > 0) ...<Widget>[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ColoredBox(color: c.bgSurface3),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: ColoredBox(
                          color: otherHabitsDone == totalDaily
                              ? c.semanticSuccess
                              : c.accentPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (otherDailyHabitItems.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'На сегодня регулярных привычек нет.',
                  style: AppTypography.meta(c),
                ),
              )
            else ...<Widget>[
              Builder(
                builder: (_) {
                  final nonEmptyTimeGroups = HabitTimeOfDay.values
                      .where(
                        (tod) => activeDaily.any(
                          (i) =>
                              HabitTimeOfDay.fromValue(i.habit.timeOfDay) ==
                              tod,
                        ),
                      )
                      .toList();
                  final showTimeSubgroups = activeDaily.length > 3 &&
                      nonEmptyTimeGroups.length >= 2;
                  if (!showTimeSubgroups) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var idx = 0;
                            idx < activeDaily.length;
                            idx++) ...<Widget>[
                          if (idx > 0) const SizedBox(height: 6),
                          _TodayHabitTile(
                            habit: activeDaily[idx].habit,
                            eval: activeDaily[idx].eval,
                            todayLog: activeDaily[idx].logs[today],
                            today: today,
                            area: activeDaily[idx].habit.areaId != null
                                ? areaById[activeDaily[idx].habit.areaId]
                                : null,
                            compactPanel: compactPanel,
                            onTap: () =>
                                _tapHabitChip(activeDaily[idx].habit, today),
                            onToggleDose: (doseIdx) => ref
                                .read(habitRepositoryProvider)
                                .toggleMedicationDose(
                                  activeDaily[idx].habit,
                                  today,
                                  doseIdx,
                                ),
                          ),
                        ],
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final tod in nonEmptyTimeGroups)
                        Builder(
                          builder: (_) {
                            final group = activeDaily
                                .where(
                                  (i) =>
                                      HabitTimeOfDay.fromValue(
                                        i.habit.timeOfDay,
                                      ) ==
                                      tod,
                                )
                                .toList();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _TodaySubgroupLabel(
                                    title: tod.label,
                                    count: group.length,
                                    icon: timeOfDayIcon(tod),
                                  ),
                                  for (var idx = 0;
                                      idx < group.length;
                                      idx++) ...<Widget>[
                                    if (idx > 0) const SizedBox(height: 6),
                                    _TodayHabitTile(
                                      habit: group[idx].habit,
                                      eval: group[idx].eval,
                                      todayLog: group[idx].logs[today],
                                      today: today,
                                      area: group[idx].habit.areaId != null
                                          ? areaById[group[idx].habit.areaId]
                                          : null,
                                      compactPanel: compactPanel,
                                      onTap: () =>
                                          _tapHabitChip(group[idx].habit, today),
                                      onToggleDose: (doseIdx) => ref
                                          .read(habitRepositoryProvider)
                                          .toggleMedicationDose(
                                            group[idx].habit,
                                            today,
                                            doseIdx,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  );
                },
              ),
              if (doneDaily.isNotEmpty) ...<Widget>[
                if (activeDaily.isNotEmpty) const SizedBox(height: 8),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(
                    () => _completedHabitsExpanded = !_completedHabitsExpanded,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          _completedHabitsExpanded
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_right_rounded,
                          size: 15,
                          color: c.semanticSuccess,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Выполнено',
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.semanticSuccess,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${doneDaily.length}',
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 10.5,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_completedHabitsExpanded)
                  Opacity(
                    opacity: 0.78,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var idx = 0;
                            idx < doneDaily.length;
                            idx++) ...<Widget>[
                          if (idx > 0) const SizedBox(height: 6),
                          _TodayHabitTile(
                            habit: doneDaily[idx].habit,
                            eval: doneDaily[idx].eval,
                            todayLog: doneDaily[idx].logs[today],
                            today: today,
                            area: doneDaily[idx].habit.areaId != null
                                ? areaById[doneDaily[idx].habit.areaId]
                                : null,
                            compactPanel: compactPanel,
                            onTap: () =>
                                _tapHabitChip(doneDaily[idx].habit, today),
                            onToggleDose: (doseIdx) => ref
                                .read(habitRepositoryProvider)
                                .toggleMedicationDose(
                                  doneDaily[idx].habit,
                                  today,
                                  doseIdx,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ],
          ],
          if (weeklyHabitItems.isNotEmpty) ...<Widget>[
            SizedBox(height: compactPanel ? 12 : 16),
            Divider(color: c.borderSubtle, height: 1),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Text(
                  'Недельные цели',
                  style: AppTypography.meta(c).copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${weeklyHabitItems.length}',
                  style: AppTypography.meta(c),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var idx = 0;
                    idx < weeklyHabitItems.length;
                    idx++) ...<Widget>[
                  if (idx > 0) const SizedBox(height: 6),
                  _TodayHabitTile(
                    habit: weeklyHabitItems[idx].habit,
                    eval: weeklyHabitItems[idx].eval,
                    todayLog: weeklyHabitItems[idx].logs[today],
                    today: today,
                    area: weeklyHabitItems[idx].habit.areaId != null
                        ? areaById[weeklyHabitItems[idx].habit.areaId]
                        : null,
                    compactPanel: compactPanel,
                    onTap: () =>
                        _tapHabitChip(weeklyHabitItems[idx].habit, today),
                  ),
                ],
              ],
            ),
          ],
        ],
      );
    }

    Widget buildTasksSections({required bool showSideInspector}) {
      Future<void> confirmAndRescheduleOverdue() async {
        final count = overdueTasks.length;
        if (count == 0) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) {
            final dc = ctx.colors;
            return AlertDialog(
              backgroundColor: dc.bgSurface2,
              title: Text(
                'Перенести $count на сегодня?',
                style: AppTypography.sectionTitle(dc).copyWith(fontSize: 16),
              ),
              content: Text(
                'Будет обновлена плановая дата у $count просроченных задач. '
                'Дедлайны останутся без изменений.',
                style: AppTypography.bodyDesktop(dc),
              ),
              actions: <Widget>[
                AppButton(
                  label: 'Отмена',
                  variant: AppButtonVariant.ghost,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
                AppButton(
                  label: 'Перенести',
                  variant: AppButtonVariant.primary,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            );
          },
        );
        if (confirmed != true || !mounted) return;
        final prevDates = <String, String?>{
          for (final t in overdueTasks) t.id: t.scheduledDate,
        };
        await taskRepo.rescheduleOverdueToToday(overdueTasks, today);
        if (!mounted) return;
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(
          SnackBar(
            content: Text('Перенесено на сегодня: $count'),
            action: SnackBarAction(
              label: 'Отменить',
              onPressed: () {
                taskRepo.restoreScheduledDates(prevDates);
              },
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (overdueTasks.isNotEmpty) ...<Widget>[
            _CollapsibleSectionHeader(
              title: 'Просрочено',
              countLabel: '${overdueTasks.length}',
              accentColor: c.semanticDanger,
              expanded: _overdueExpanded,
              onToggle: () =>
                  setState(() => _overdueExpanded = !_overdueExpanded),
              trailing: AppButton(
                label: 'Перенести ${overdueTasks.length} на сегодня…',
                variant: AppButtonVariant.ghost,
                size: AppButtonSize.sm,
                onPressed: confirmAndRescheduleOverdue,
              ),
            ),
            if (_overdueExpanded) ...<Widget>[
              const SizedBox(height: 6),
              for (final t in overdueTasks)
                buildTaskTile(t, showSideInspector: showSideInspector),
            ],
            const SizedBox(height: 18),
          ],
          _CollapsibleSectionHeader(
            title: 'Задачи на сегодня',
            countLabel: '${dueTodayTasks.length}',
            expanded: true,
            onToggle: null,
          ),
          const SizedBox(height: 8),
          if (dueTodayTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                overdueTasks.isEmpty &&
                        dailyHabitItems.isEmpty &&
                        weeklyHabitItems.isEmpty
                    ? 'На сегодня задач и привычек нет. Добавьте задачу ниже.'
                    : 'На сегодня активных задач больше нет.',
                style: AppTypography.meta(c),
              ),
            )
          else if (dueTodayTasks.length > 3 &&
              [
                    timedTodayTasks.isNotEmpty,
                    focusTodayTasks.isNotEmpty,
                    regularTodayTasks.isNotEmpty,
                  ].where((e) => e).length >=
                  2) ...<Widget>[
            if (timedTodayTasks.isNotEmpty) ...<Widget>[
              _TodaySubgroupLabel(
                title: 'События и по времени',
                count: timedTodayTasks.length,
                icon: Icons.schedule_rounded,
                accentColor: c.textSecondary,
              ),
              for (final t in timedTodayTasks)
                buildTaskTile(t, showSideInspector: showSideInspector),
              if (focusTodayTasks.isNotEmpty || regularTodayTasks.isNotEmpty)
                const SizedBox(height: 10),
            ],
            if (focusTodayTasks.isNotEmpty) ...<Widget>[
              _TodaySubgroupLabel(
                title: 'В фокусе',
                count: focusTodayTasks.length,
                icon: Icons.flag_rounded,
                accentColor: c.semanticImportant,
              ),
              for (final t in focusTodayTasks)
                buildTaskTile(t, showSideInspector: showSideInspector),
              if (regularTodayTasks.isNotEmpty) const SizedBox(height: 10),
            ],
            if (regularTodayTasks.isNotEmpty) ...<Widget>[
              _TodaySubgroupLabel(
                title: 'План на сегодня',
                count: regularTodayTasks.length,
                icon: Icons.checklist_rounded,
              ),
              for (final t in regularTodayTasks)
                buildTaskTile(t, showSideInspector: showSideInspector),
            ],
          ] else ...<Widget>[
            for (final t in [
              ...timedTodayTasks,
              ...focusTodayTasks,
              ...regularTodayTasks,
            ])
              buildTaskTile(t, showSideInspector: showSideInspector),
          ],
          if (completedTodayTaskList.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _CollapsibleSectionHeader(
              title: 'Выполнено сегодня',
              countLabel: '${completedTodayTaskList.length}',
              expanded: _completedTodayExpanded,
              onToggle: () => setState(
                () => _completedTodayExpanded = !_completedTodayExpanded,
              ),
            ),
            if (_completedTodayExpanded) ...<Widget>[
              const SizedBox(height: 6),
              for (final t in completedTodayTaskList)
                buildTaskTile(t, showSideInspector: showSideInspector),
            ],
          ],
        ],
      );
    }

    Widget buildMainColumn({required bool showSideInspector}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScreenHeader(
          title: today.formatFullRussian(),
          subtitle:
              'Привычки $habitsDone/${dailyHabitItems.length} · Задачи $completedTodayTasks/$totalTodayTasks',
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pagePaddingDesktop,
                    AppSpacing.lg,
                    AppSpacing.pagePaddingDesktop,
                    AppSpacing.lg,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(
                        flex: 2,
                        child: ListView(
                          padding: const EdgeInsets.only(right: 12),
                          children: <Widget>[
                            buildTasksSections(
                              showSideInspector: showSideInspector,
                            ),
                          ],
                        ),
                      ),
                      VerticalDivider(
                        width: 24,
                        thickness: 1,
                        color: c.borderSubtle,
                      ),
                      Expanded(
                        flex: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.only(left: 4),
                                children: <Widget>[
                                  if (medicationItems.isNotEmpty) ...<Widget>[
                                    buildMedicationsSection(
                                      compactPanel: true,
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  buildHabitsSections(compactPanel: true),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            _TodayNoteFooterButton(today: today),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.pagePadding(isDesktop),
                  vertical: AppSpacing.lg,
                ),
                children: <Widget>[
                  buildTasksSections(showSideInspector: showSideInspector),
                  if (medicationItems.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 18),
                    buildMedicationsSection(compactPanel: false),
                  ],
                  if (otherDailyHabitItems.isNotEmpty ||
                      weeklyHabitItems.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 18),
                    buildHabitsSections(compactPanel: false),
                  ],
                  const SizedBox(height: 16),
                  _TodayNoteFooterButton(today: today),
                ],
              );
            },
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border: Border(
              top: BorderSide(color: c.borderSubtle, width: 1),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pagePadding(isDesktop),
            AppSpacing.md,
            AppSpacing.pagePadding(isDesktop),
            isDesktop ? AppSpacing.lg : AppSpacing.md,
          ),
          child: SafeArea(
            top: false,
            child: QuickCaptureInput(
              hintText: '+ Новая задача',
              submitLabel: 'Добавить',
              submitVariant: AppButtonVariant.secondary,
              defaultScheduledDate: today,
            ),
          ),
        ),
      ],
    );

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showSideInspector =
                isDesktop && AppSpacing.canShowSideInspector(constraints.maxWidth);
            return Row(
              children: <Widget>[
                Expanded(
                  child: buildMainColumn(showSideInspector: showSideInspector),
                ),
                if (showSideInspector &&
                    _selectedTodayTaskId != null &&
                    allTasks.any((t) => t.id == _selectedTodayTaskId))
                  SizedBox(
                    width: AppSpacing.detailPanelWidth,
                    child: TaskDetailPanel(
                      taskId: _selectedTodayTaskId!,
                      onClose: () => setState(() => _selectedTodayTaskId = null),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TodaySubgroupLabel extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color? accentColor;

  const _TodaySubgroupLabel({
    required this.title,
    required this.count,
    required this.icon,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = accentColor ?? c.textMuted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 13, color: tint),
          const SizedBox(width: 6),
          Text(
            title,
            style: AppTypography.meta(c).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: accentColor ?? c.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.meta(c).copyWith(
              fontSize: 10.5,
              color: c.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _CollapsibleSectionHeader extends StatelessWidget {
  final String title;
  final String countLabel;
  final bool expanded;
  final VoidCallback? onToggle;
  final Widget? trailing;
  final Color? accentColor;

  const _CollapsibleSectionHeader({
    required this.title,
    required this.countLabel,
    required this.expanded,
    required this.onToggle,
    this.trailing,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (onToggle != null) ...<Widget>[
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 16,
                  color: c.textMuted,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                title,
                style: AppTypography.sectionTitle(c).copyWith(
                  color: accentColor ?? c.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                countLabel,
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _TodayHabitTile extends StatefulWidget {
  final Habit habit;
  final HabitEvaluation eval;
  final HabitLog? todayLog;
  final LocalDate today;
  final Area? area;
  final bool compactPanel;
  final VoidCallback onTap;
  final ValueChanged<int>? onToggleDose;

  const _TodayHabitTile({
    required this.habit,
    required this.eval,
    required this.todayLog,
    required this.today,
    required this.area,
    required this.compactPanel,
    required this.onTap,
    this.onToggleDose,
  });

  @override
  State<_TodayHabitTile> createState() => _TodayHabitTileState();
}

class _TodayHabitTileState extends State<_TodayHabitTile> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final habit = widget.habit;
    final eval = widget.eval;
    final todayLog = widget.todayLog;
    final today = widget.today;
    final area = widget.area;
    final isDone = eval.isCompletedToday;
    final isAtRisk = eval.riskState == HabitRiskState.atRisk;
    final isWeekFailed = eval.riskState == HabitRiskState.weekFailed && !isDone;
    final type = HabitType.fromValue(habit.habitType);
    final isAntiLimitAtRisk =
        type == HabitType.anti && eval.isAntiWeeklyLimit && isAtRisk;
    final hasArea = area != null;
    final habitColor =
        hasArea ? c.dotColor(area.colorToken) : c.accentPrimary;
    final habitInk =
        hasArea ? c.dotTextColor(area.colorToken) : c.textPrimary;

    final Color border = _focused
        ? c.accentPrimary
        : (isDone
            ? habitColor.withValues(alpha: 0.48)
            : (isWeekFailed
                ? c.semanticDanger.withValues(alpha: 0.55)
                : ((isAtRisk && !isAntiLimitAtRisk)
                    ? c.semanticWarning.withValues(alpha: 0.55)
                    : (_hovered ? c.borderStrong : c.borderSubtle))));
    final Color bg = isDone
        ? habitColor.withValues(alpha: 0.08)
        : (isWeekFailed
            ? c.semanticDanger.withValues(alpha: 0.07)
            : ((isAtRisk && !isAntiLimitAtRisk)
                ? c.semanticWarning.withValues(alpha: 0.07)
                : (_hovered
                    ? c.hoverFill
                    : (widget.compactPanel ? c.cardSurface : c.cardSurface))));

    String fmt(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

    String? quantLabel;
    String? quantStep;
    double? quantFraction;
    if (type == HabitType.quantitative) {
      final val = (todayLog != null && todayLog.deletedAt == null)
          ? todayLog.value
          : 0.0;
      final target =
          (habit.targetValue ?? 1.0) <= 0 ? 1.0 : (habit.targetValue ?? 1.0);
      final step = habit.stepValue ?? 1.0;
      final unit =
          habit.unit != null && habit.unit!.isNotEmpty ? ' ${habit.unit}' : '';
      quantLabel = '${fmt(val)}/${fmt(target)}$unit';
      if (!isDone) {
        quantStep = '+${fmt(step)}';
      }
      quantFraction = (val / target).clamp(0.0, 1.0);
    }

    String? medLabel;
    if (type == HabitType.medication) {
      final medInfo = HabitEngine.medicationCourseInfo(habit, today);
      if (medInfo != null) {
        if (medInfo.notStarted) {
          medLabel = 'с ${medInfo.start.formatShortRussian()}';
        } else if (medInfo.totalDays != null) {
          medLabel = 'День ${medInfo.dayIndex}/${medInfo.totalDays}';
        } else {
          medLabel = 'Бессрочно';
        }
      }
    }

    final medDoses = type == HabitType.medication
        ? HabitEngine.medicationDoseLabels(habit)
        : const <String>[];
    final reminderLabel = medDoses.length > 1
        ? null
        : ((habit.reminderTime != null && habit.reminderTime!.isNotEmpty)
            ? habit.reminderTime!
            : null);
    final hasMetaRow =
        area != null || medLabel != null || reminderLabel != null;

    final IconData leadingIcon;
    final Color leadingColor;
    if (isDone) {
      leadingIcon = Icons.check_circle_rounded;
      leadingColor = habitColor;
    } else if (type == HabitType.medication) {
      leadingIcon = Icons.medication_outlined;
      leadingColor = isWeekFailed
          ? c.semanticDanger
          : (isAtRisk
              ? c.semanticWarning
              : (hasArea ? habitColor : c.textSecondary));
    } else if (type == HabitType.anti) {
      leadingIcon = Icons.block_rounded;
      leadingColor = isWeekFailed ? c.semanticDanger : c.textSecondary;
    } else {
      leadingIcon = Icons.radio_button_unchecked_rounded;
      leadingColor = isWeekFailed
          ? c.semanticDanger
          : (isAtRisk
              ? c.semanticWarning
              : (hasArea ? habitColor : c.textSecondary));
    }

    final hasMultipleDoses = medDoses.length > 1;
    final cardTap = hasMultipleDoses ? null : widget.onTap;

    return Semantics(
      button: !hasMultipleDoses,
      checked: isDone,
      label: habit.name,
      child: FocusableActionDetector(
        mouseCursor:
            hasMultipleDoses ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onShowHoverHighlight: (v) {
          if (_hovered != v) setState(() => _hovered = v);
        },
        onShowFocusHighlight: (v) {
          if (_focused != v) setState(() => _focused = v);
        },
        shortcuts: hasMultipleDoses
            ? const <ShortcutActivator, Intent>{}
            : const <ShortcutActivator, Intent>{
                SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
              },
        actions: hasMultipleDoses
            ? const <Type, Action<Intent>>{}
            : <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    widget.onTap();
                    return null;
                  },
                ),
              },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: cardTap,
          child: AnimatedContainer(
            duration: AppSpacing.anim(context),
            curve: AppSpacing.animCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              border: Border.all(
                color: border,
                width: _focused ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(leadingIcon, size: 17, color: leadingColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        habit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: isDone ? c.textSecondary : c.textPrimary,
                          decoration: isDone ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (hasMetaRow) ...<Widget>[
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            if (area != null) ...<Widget>[
                              ColorDot(token: area.colorToken, size: 5),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  area.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: c.textMuted,
                                  ),
                                ),
                              ),
                            ],
                            if (medLabel != null) ...<Widget>[
                              if (area != null) const SizedBox(width: 8),
                              Text(
                                medLabel,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 11,
                                  color: habitInk,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            if (reminderLabel != null) ...<Widget>[
                              if (area != null || medLabel != null)
                                const SizedBox(width: 8),
                              Icon(
                                Icons.notifications_none_rounded,
                                size: 11,
                                color: c.textMuted,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                reminderLabel,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 11,
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      if (quantFraction != null) ...<Widget>[
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: SizedBox(
                            height: 3,
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                ColoredBox(color: c.bgSurface3),
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: quantFraction,
                                  child: ColoredBox(
                                    color: isDone
                                        ? c.semanticSuccess
                                        : habitColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (medDoses.length > 1) ...<Widget>[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            for (var i = 0; i < medDoses.length; i++)
                              Builder(
                                builder: (_) {
                                  final taken = HabitEngine.isMedicationDoseDone(
                                    habit,
                                    todayLog,
                                    i,
                                  );
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: widget.onToggleDose != null
                                        ? () {
                                            if (PlatformInfo.isMobile) {
                                              HapticFeedback.lightImpact();
                                            }
                                            widget.onToggleDose!(i);
                                          }
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: taken
                                            ? habitColor.withValues(
                                                alpha: c.isLight ? 0.10 : 0.16,
                                              )
                                            : c.controlSurface,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: taken
                                              ? habitColor.withValues(
                                                  alpha: 0.65,
                                                )
                                              : c.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            taken
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .radio_button_unchecked_rounded,
                                            size: 12,
                                            color: taken
                                                ? habitColor
                                                : c.textSecondary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            medDoses[i],
                                            style: AppTypography.tabular(
                                              AppTypography.meta(c).copyWith(
                                                fontSize: 11,
                                                color: taken
                                                    ? c.textPrimary
                                                    : c.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (quantLabel != null) ...<Widget>[
                  Text(
                    quantLabel,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(
                        fontSize: 11.5,
                        color: isDone ? c.semanticSuccess : c.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (quantStep != null) ...<Widget>[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: habitColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        quantStep,
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: habitInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ] else if (eval.isAntiWeeklyLimit &&
                    eval.weeklyTarget != null) ...<Widget>[
                  Text(
                    'можно ${eval.relapsesThisWeek}/${eval.weeklyTarget}',
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(
                        fontSize: 11,
                        color: isWeekFailed
                            ? c.semanticDanger
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ] else if (eval.weeklyTarget != null) ...<Widget>[
                  if (eval.weeklyTarget! <= 7) ...<Widget>[
                    for (var i = 0; i < eval.weeklyTarget!; i++) ...[
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < eval.doneThisWeek
                              ? habitColor
                              : c.bgSurface3,
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.subtleBadgeSurface,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${eval.doneThisWeek}/${eval.weeklyTarget}',
                      style: AppTypography.tabular(
                        AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ] else if (eval.currentStreak > 0) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.subtleBadgeSurface,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 11,
                          color: isDone ? c.semanticSuccess : c.textMuted,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${eval.currentStreak}',
                          style: AppTypography.tabular(
                            AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if ((isAtRisk || isWeekFailed) && !isDone) ...<Widget>[
                  const SizedBox(width: 6),
                  Icon(
                    isWeekFailed
                        ? Icons.error_outline_rounded
                        : Icons.warning_amber_rounded,
                    size: isAntiLimitAtRisk ? 19 : 15,
                    color: isWeekFailed ? c.semanticDanger : c.semanticWarning,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayNoteFooterButton extends ConsumerWidget {
  final LocalDate today;

  const _TodayNoteFooterButton({required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final log = ref.watch(healthLogsMapProvider)[today];
    final noteText = (log != null && log.deletedAt == null)
        ? (log.notesMd?.trim() ?? '')
        : '';
    final hasNote = noteText.isNotEmpty;

    return AppSurface(
      level: AppSurfaceLevel.surface1,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => openDailyNoteEditor(context, today),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.edit_note_rounded,
            size: 18,
            color: hasNote ? c.textPrimary : c.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Заметка на сегодня',
                  style: AppTypography.bodyDesktop(c).copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (hasNote)
                  Text(
                    noteText.replaceAll('\n', ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      fontSize: 11.5,
                      color: c.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            hasNote ? 'Открыть' : 'Написать',
            style: AppTypography.meta(c).copyWith(color: c.textSecondary),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }
}
