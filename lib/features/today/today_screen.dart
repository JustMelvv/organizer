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

typedef _TodayHabit = ({
  Habit habit,
  HabitEvaluation evaluation,
  HabitLog? log,
});

/// A short daily agenda: tasks, habits (medication first), and processed items.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _completedExpanded = false;
  String? _selectedTaskId;
  Timer? _clockRefreshTimer;

  @override
  void initState() {
    super.initState();
    final isTest =
        Platform.environment.containsKey('FLUTTER_TEST') ||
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

  Future<void> _tapHabit(Habit habit, LocalDate today) async {
    if (PlatformInfo.isMobile) HapticFeedback.lightImpact();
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
    final tasksAsync = ref.watch(allTasksProvider);
    final habitsAsync = ref.watch(habitsProvider);
    if ((tasksAsync.hasError && !tasksAsync.hasValue) ||
        (habitsAsync.hasError && !habitsAsync.hasValue)) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Не удалось загрузить данные дня',
        description: 'Повторите загрузку',
        action: AppButton(
          label: 'Повторить',
          onPressed: () {
            ref.invalidate(allTasksProvider);
            ref.invalidate(habitsProvider);
          },
        ),
      );
    }
    if ((!tasksAsync.hasValue && tasksAsync.isLoading) ||
        (!habitsAsync.hasValue && habitsAsync.isLoading)) {
      return const Center(child: CircularProgressIndicator());
    }

    final allTasks = tasksAsync.asData?.value ?? const <Task>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};
    final tagById = <String, Tag>{for (final tag in tags) tag.id: tag};
    final subtasksByTask = <String, List<Subtask>>{};
    for (final sub
        in ref.watch(allSubtasksProvider).asData?.value ?? const <Subtask>[]) {
      subtasksByTask.putIfAbsent(sub.taskId, () => []).add(sub);
    }
    final tagsByTask = <String, List<Tag>>{};
    for (final link
        in ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[]) {
      final tag = tagById[link.tagId];
      if (tag != null) tagsByTask.putIfAbsent(link.taskId, () => []).add(tag);
    }

    final logsByHabit = ref.watch(habitLogsMapProvider);
    final daily = <_TodayHabit>[];
    final weekly = <_TodayHabit>[];
    final processedHabits = <_TodayHabit>[];
    for (final habit in habitsAsync.asData?.value ?? const <Habit>[]) {
      if (HabitEngine.isMedicationExpired(habit, today)) continue;
      final logs = logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
      final evaluation = HabitEngine.evaluate(
        habit: habit,
        logsByDate: logs,
        today: today,
        defaultAtRiskHour: settings?.habitAtRiskHour ?? 19,
      );
      final item = (habit: habit, evaluation: evaluation, log: logs[today]);
      // A recorded relapse is processed for the day, without counting as success.
      if (evaluation.isCompletedToday ||
          HabitEngine.isDayRelapse(habit, logs[today])) {
        processedHabits.add(item);
        continue;
      }
      final isWeekly =
          HabitType.fromValue(habit.habitType) != HabitType.anti &&
          HabitScheduleType.fromValue(habit.scheduleType) ==
              HabitScheduleType.timesPerWeek;
      if (isWeekly) {
        if (evaluation.weeklyTarget == null ||
            evaluation.doneThisWeek < evaluation.weeklyTarget!) {
          weekly.add(item);
        }
      } else if (evaluation.isDueToday) {
        daily.add(item);
      }
    }

    int compareHabits(_TodayHabit a, _TodayHabit b) {
      final riskCmp = HabitEngine.riskPriority(a.evaluation.riskState)
          .compareTo(HabitEngine.riskPriority(b.evaluation.riskState));
      if (riskCmp != 0) return riskCmp;
      final aMed =
          HabitType.fromValue(a.habit.habitType) == HabitType.medication;
      final bMed =
          HabitType.fromValue(b.habit.habitType) == HabitType.medication;
      if (aMed != bMed) return aMed ? -1 : 1;
      if (aMed) {
        final areaCmp = HabitEngine.compareWithArea(a.habit, b.habit, areaById);
        if (areaCmp != 0) return areaCmp;
      }
      final aTime = HabitEngine.parseReminderTimes(a.habit.reminderTime);
      final bTime = HabitEngine.parseReminderTimes(b.habit.reminderTime);
      final timeCmp = (aTime.firstOrNull ?? '99:99').compareTo(
        bTime.firstOrNull ?? '99:99',
      );
      if (timeCmp != 0) return timeCmp;
      return HabitEngine.compareWithArea(a.habit, b.habit, areaById);
    }

    daily.sort(compareHabits);
    weekly.sort(compareHabits);
    processedHabits.sort(compareHabits);

    int compareTasks(Task a, Task b) {
      final aAtRisk =
          TaskViewPredicates.isOverdue(a, today) ||
          TaskUrgencyHelper.isAutoUrgent(
            a,
            today,
            thresholdDays: autoUrgentDays,
          );
      final bAtRisk =
          TaskViewPredicates.isOverdue(b, today) ||
          TaskUrgencyHelper.isAutoUrgent(
            b,
            today,
            thresholdDays: autoUrgentDays,
          );
      if (aAtRisk != bAtRisk) return aAtRisk ? -1 : 1;
      final timeCmp = (a.scheduledTime ?? '99:99').compareTo(
        b.scheduledTime ?? '99:99',
      );
      if (timeCmp != 0) return timeCmp;
      final aPriority =
          a.isImportant ||
          TaskUrgencyHelper.isEffectiveUrgent(
            a,
            today,
            thresholdDays: autoUrgentDays,
          );
      final bPriority =
          b.isImportant ||
          TaskUrgencyHelper.isEffectiveUrgent(
            b,
            today,
            thresholdDays: autoUrgentDays,
          );
      if (aPriority != bPriority) return aPriority ? -1 : 1;
      return a.sortOrder.compareTo(b.sortOrder);
    }

    final overdue =
        allTasks.where((t) => TaskViewPredicates.isOverdue(t, today)).toList()
          ..sort(compareTasks);
    final due =
        allTasks.where((t) => TaskViewPredicates.isDueToday(t, today)).toList()
          ..sort(compareTasks);
    final completed = allTasks.where((t) {
      if (t.deletedAt != null ||
          t.completedAt == null ||
          !TaskStatus.fromValue(t.status).isClosed) {
        return false;
      }
      return LocalDate.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(t.completedAt!),
          ) ==
          today;
    }).toList();
    final taskRepo = ref.read(taskRepositoryProvider);

    Future<void> rescheduleOverdue() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Перенести ${overdue.length} на сегодня?'),
          content: const Text('Изменится плановая дата. Дедлайны сохранятся.'),
          actions: [
            AppButton(
              label: 'Отмена',
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AppButton(
              label: 'Перенести',
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final previous = {for (final t in overdue) t.id: t.scheduledDate};
      await taskRepo.rescheduleOverdueToToday(overdue, today);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          persist: false,
          content: Text('Перенесено на сегодня: ${overdue.length}'),
          action: SnackBarAction(
            label: 'Отменить',
            onPressed: () => taskRepo.restoreScheduledDates(previous),
          ),
        ),
      );
    }

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sideInspector =
                isDesktop &&
                AppSpacing.canShowSideInspector(constraints.maxWidth);

            Widget taskTile(Task task) {
              final subs = subtasksByTask[task.id] ?? const <Subtask>[];
              return TaskRow(
                task: task,
                today: today,
                project: projectById[task.projectId],
                area: areaById[task.areaId],
                tags: tagsByTask[task.id] ?? const [],
                subtaskDone: subs.where((s) => s.isDone).length,
                subtaskTotal: subs.length,
                autoUrgentDays: autoUrgentDays,
                showUrgency: false,
                hideScheduledDateIf: today,
                selected: sideInspector && _selectedTaskId == task.id,
                onToggleComplete: () =>
                    taskRepo.toggleTaskCompletion(task, today: today),
                onTap: () {
                  if (sideInspector) {
                    setState(() => _selectedTaskId = task.id);
                  } else if (isDesktop || PlatformInfo.isWindows) {
                    ref.read(fullWindowTaskIdProvider.notifier).select(task.id);
                  } else {
                    openTaskDetailObsidian(context, taskId: task.id);
                  }
                },
                onDoubleTap: (isDesktop || PlatformInfo.isWindows)
                    ? () => ref
                          .read(fullWindowTaskIdProvider.notifier)
                          .select(task.id)
                    : null,
                onDelete: () async {
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: 'Удалить «${task.title}»?',
                    message:
                        'Запись будет в корзине 7 дней. Её можно восстановить.',
                  );
                  if (confirmed) await taskRepo.deleteTask(task.id);
                },
              );
            }

            Widget habitTile(_TodayHabit item) => _TodayHabitRow(
              item: item,
              today: today,
              area: areaById[item.habit.areaId],
              onTap: () => _tapHabit(item.habit, today),
              onToggleDose: (index) => ref
                  .read(habitRepositoryProvider)
                  .toggleMedicationDose(item.habit, today, index),
            );

            final tasksSection = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (overdue.isNotEmpty) ...[
                  _TodaySectionHeader(
                    title: 'Просрочено',
                    count: overdue.length,
                    trailing: AppPopupMenuButton<String>(
                      tooltip: 'Просроченные задачи',
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        color: c.textSecondary,
                      ),
                      onSelected: (_) => rescheduleOverdue(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'reschedule',
                          child: Text(
                            'Перенести ${overdue.length} на сегодня…',
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final task in overdue) taskTile(task),
                  const SizedBox(height: 16),
                ],
                _TodaySectionHeader(title: 'Задачи', count: due.length),
                if (due.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'На сегодня задач нет',
                      style: AppTypography.meta(c),
                    ),
                  ),
                for (final task in due) taskTile(task),
              ],
            );
            final habitsSection = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (daily.isNotEmpty)
                  AppSurface(
                    level: AppSurfaceLevel.surface1,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TodaySectionHeader(
                          title: 'Привычки',
                          count: daily.length,
                        ),
                        for (var i = 0; i < daily.length; i++) ...[
                          if (i > 0)
                            Divider(
                              color: c.borderSubtle,
                              height: 1,
                              indent: 8,
                              endIndent: 8,
                            ),
                          habitTile(daily[i]),
                        ],
                      ],
                    ),
                  ),
                if (weekly.isNotEmpty) ...[
                  if (daily.isNotEmpty) const SizedBox(height: 12),
                  AppSurface(
                    level: AppSurfaceLevel.surface1,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TodaySectionHeader(
                          title: 'На неделе',
                          count: weekly.length,
                        ),
                        for (var i = 0; i < weekly.length; i++) ...[
                          if (i > 0)
                            Divider(
                              color: c.borderSubtle,
                              height: 1,
                              indent: 8,
                              endIndent: 8,
                            ),
                          habitTile(weekly[i]),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
            final processedCount = completed.length + processedHabits.length;
            final completedSection = processedCount == 0
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      _TodaySectionHeader(
                        title: 'Выполнено сегодня',
                        count: processedCount,
                        expanded: _completedExpanded,
                        onToggle: () => setState(
                          () => _completedExpanded = !_completedExpanded,
                        ),
                      ),
                      if (_completedExpanded) ...[
                        for (final task in completed) taskTile(task),
                        for (final item in processedHabits) habitTile(item),
                      ],
                    ],
                  );

            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ScreenHeader(title: today.formatFullRussian()),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, available) {
                            final padding = EdgeInsets.all(
                              AppSpacing.pagePadding(isDesktop),
                            );
                            if (available.maxWidth >= 960) {
                              return Padding(
                                padding: padding,
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: ListView(
                                        children: [
                                          tasksSection,
                                          completedSection,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 32),
                                    Expanded(
                                      child: ListView(
                                        children: [
                                          habitsSection,
                                          const SizedBox(height: 24),
                                          _TodayNoteFooterButton(today: today),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return ListView(
                              padding: padding,
                              children: [
                                tasksSection,
                                if (daily.isNotEmpty || weekly.isNotEmpty) ...[
                                  const SizedBox(height: 24),
                                  habitsSection,
                                ],
                                completedSection,
                                const SizedBox(height: 24),
                                _TodayNoteFooterButton(today: today),
                              ],
                            );
                          },
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.pagePadding(isDesktop),
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: c.borderSubtle),
                          ),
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
                  ),
                ),
                if (sideInspector &&
                    _selectedTaskId != null &&
                    allTasks.any((t) => t.id == _selectedTaskId))
                  SizedBox(
                    width: AppSpacing.detailPanelWidth,
                    child: TaskDetailPanel(
                      taskId: _selectedTaskId!,
                      onClose: () => setState(() => _selectedTaskId = null),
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

class _TodaySectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Widget? trailing;
  final bool expanded;
  final VoidCallback? onToggle;

  const _TodaySectionHeader({
    required this.title,
    required this.count,
    this.trailing,
    this.expanded = true,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = Row(
      children: [
        if (onToggle != null) ...[
          Icon(
            expanded
                ? Icons.keyboard_arrow_down_rounded
                : Icons.keyboard_arrow_right_rounded,
            size: 16,
            color: c.textMuted,
          ),
          const SizedBox(width: 4),
        ],
        Flexible(child: Text(title, style: AppTypography.sectionTitle(c))),
        const SizedBox(width: 8),
        Text('$count', style: AppTypography.tabular(AppTypography.meta(c))),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(
        children: [
          Expanded(
            child: onToggle == null
                ? label
                : Semantics(
                    button: true,
                    expanded: expanded,
                    child: InkWell(
                      onTap: onToggle,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: label,
                      ),
                    ),
                  ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _TodayHabitRow extends StatelessWidget {
  final _TodayHabit item;
  final LocalDate today;
  final Area? area;
  final VoidCallback onTap;
  final ValueChanged<int> onToggleDose;

  const _TodayHabitRow({
    required this.item,
    required this.today,
    required this.area,
    required this.onTap,
    required this.onToggleDose,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final habit = item.habit;
    final evaluation = item.evaluation;
    final type = HabitType.fromValue(habit.habitType);
    final done = evaluation.isCompletedToday;
    final relapse = HabitEngine.isDayRelapse(habit, item.log);
    final doses = type == HabitType.medication
        ? HabitEngine.medicationDoseLabels(habit)
        : const <String>[];
    final multipleDoses = doses.length > 1;
    final times = HabitEngine.parseReminderTimes(habit.reminderTime);
    final timeOfDay = HabitTimeOfDay.fromValue(habit.timeOfDay);
    final time = multipleDoses
        ? null
        : (times.firstOrNull ??
              (timeOfDay == HabitTimeOfDay.anytime ? null : timeOfDay.label));
    final markColor = area == null
        ? c.textSecondary
        : c.dotTextColor(area!.colorToken);
    final String? warning = relapse
        ? 'Срыв'
        : done
        ? null
        : evaluation.riskState == HabitRiskState.weekFailed
        ? (evaluation.isAntiWeeklyLimit
              ? 'Лимит превышен'
              : 'Цель недели упущена')
        : evaluation.riskState == HabitRiskState.atRisk
        ? (evaluation.isAntiWeeklyLimit ? 'Лимит исчерпан' : 'Под угрозой')
        : null;
    String fmt(double value) => value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
    final quantity = type == HabitType.quantitative
        ? '${fmt(item.log?.value ?? 0)}/${fmt(habit.targetValue ?? 1)}'
              '${habit.unit?.isNotEmpty == true ? ' ${habit.unit}' : ''}'
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        button: !multipleDoses,
        checked: done,
        label: '${habit.name}${warning != null ? ', $warning' : ''}',
        child: InkWell(
          onTap: multipleDoses ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        relapse
                            ? Icons.cancel_outlined
                            : done
                            ? Icons.check_circle_outline_rounded
                            : type == HabitType.anti
                            ? Icons.block_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: markColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final medNote = type == HabitType.medication
                                ? habit.description?.trim()
                                : null;
                            final hasNote =
                                medNote != null && medNote.isNotEmpty;
                            final nameStyle =
                                AppTypography.bodyDesktop(c).copyWith(
                              color: done || relapse
                                  ? c.textSecondary
                                  : c.textPrimary,
                            );
                            final noteStyle = AppTypography.meta(c).copyWith(
                              color: c.textMuted,
                            );

                            var showInlineNote = false;
                            if (hasNote && box.maxWidth.isFinite) {
                              final scaler = MediaQuery.textScalerOf(context);
                              final nameTp = TextPainter(
                                text: TextSpan(
                                  text: habit.name,
                                  style: nameStyle,
                                ),
                                maxLines: 1,
                                textScaler: scaler,
                                textDirection: TextDirection.ltr,
                              )..layout();
                              final noteTp = TextPainter(
                                text: TextSpan(text: medNote, style: noteStyle),
                                maxLines: 1,
                                textScaler: scaler,
                                textDirection: TextDirection.ltr,
                              )..layout();
                              final iconSpace =
                                  type == HabitType.medication ? 20.0 : 0.0;
                              showInlineNote =
                                  nameTp.width + iconSpace + 8.0 + noteTp.width <=
                                      box.maxWidth;
                            }

                            final nameRow = Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Tooltip(
                                    message: habit.name,
                                    child: Text(
                                      habit.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: nameStyle,
                                    ),
                                  ),
                                ),
                                if (type == HabitType.medication) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.medication_outlined,
                                    size: 14,
                                    color: c.textMuted,
                                  ),
                                ],
                                if (hasNote && showInlineNote) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    medNote,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: noteStyle,
                                  ),
                                ],
                              ],
                            );

                            if (!hasNote || showInlineNote) {
                              return nameRow;
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                nameRow,
                                const SizedBox(height: 1),
                                Text(
                                  medNote,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: noteStyle,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      if (time != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: AppTypography.tabular(AppTypography.meta(c)),
                        ),
                      ],
                      if (quantity != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          quantity,
                          style: AppTypography.tabular(AppTypography.meta(c)),
                        ),
                        if (!done) ...[
                          const SizedBox(width: 8),
                          Text(
                            '+${fmt(habit.stepValue ?? 1)}',
                            style: AppTypography.meta(c),
                          ),
                        ],
                      ] else if (evaluation.weeklyTarget != null &&
                          !evaluation.isAntiWeeklyLimit) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${evaluation.doneThisWeek}/${evaluation.weeklyTarget}',
                          style: AppTypography.tabular(AppTypography.meta(c)),
                        ),
                      ],
                    ],
                  ),
                  if (multipleDoses)
                    Padding(
                      padding: const EdgeInsets.only(left: 26, top: 4),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (var i = 0; i < doses.length; i++)
                            AppChoiceChip(
                              label: doses[i],
                              compact: true,
                              selected: HabitEngine.isMedicationDoseDone(
                                habit,
                                item.log,
                                i,
                              ),
                              onTap: () => onToggleDose(i),
                            ),
                        ],
                      ),
                    ),
                  if (warning != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 26, top: 4),
                      child: Row(
                        children: [
                          Icon(
                            relapse
                                ? Icons.error_outline_rounded
                                : Icons.warning_amber_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(warning, style: AppTypography.meta(c)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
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
    final note = log != null && log.deletedAt == null
        ? log.notesMd?.trim() ?? ''
        : '';
    return AppSurface(
      level: AppSurfaceLevel.surface1,
      padding: const EdgeInsets.all(12),
      onTap: () => openDailyNoteEditor(context, today),
      child: Row(
        children: [
          Icon(Icons.edit_note_rounded, size: 18, color: c.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Заметка на сегодня', style: AppTypography.bodyDesktop(c)),
                if (note.isNotEmpty)
                  Text(
                    note.replaceAll('\n', ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c),
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 16, color: c.textMuted),
        ],
      ),
    );
  }
}
