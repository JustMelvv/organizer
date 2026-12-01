import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/habit_engine.dart';
import '../domain/habit_models.dart';
import 'analytics/habit_detail_panel.dart';
import 'analytics/habits_statistics_view.dart';
import 'habits_providers.dart';
import 'widgets/habit_editor_sheet.dart';
import 'widgets/habit_matrix_row.dart';

/// Habits 7-day Monday–Sunday matrix tracker screen ("Привычки").
class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  bool _completedSectionExpanded = true;

  Future<void> _handleDayTap(
    WidgetRef ref,
    Habit habit,
    LocalDate date,
  ) async {
    final repo = ref.read(habitRepositoryProvider);
    switch (HabitType.fromValue(habit.habitType)) {
      case HabitType.binary:
      case HabitType.medication:
        await repo.toggleBinaryDay(habit, date);
      case HabitType.quantitative:
        await repo.incrementQuantitativeDay(habit, date);
      case HabitType.anti:
        await repo.toggleAntiCleanDay(habit, date);
    }
  }

  Future<void> _handleDayLongPress(
    BuildContext context,
    WidgetRef ref,
    Habit habit,
    LocalDate date,
    HabitLog? existingLog,
  ) async {
    final repo = ref.read(habitRepositoryProvider);
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.anti) {
      final isRelapse = HabitEngine.isDayRelapse(habit, existingLog);
      if (isRelapse) {
        await repo.clearDayLog(habit.id, date);
      } else {
        await repo.markAntiRelapse(habit, date);
      }
      return;
    }

    if (type == HabitType.quantitative) {
      final controller = TextEditingController(
        text: existingLog != null && existingLog.deletedAt == null
            ? existingLog.value.toString()
            : '',
      );
      final submitted = await showDialog<double>(
        context: context,
        builder: (ctx) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '${habit.name} (${date.formatShortRussian()})',
                    style: AppTypography.sectionTitle(ctx.colors).copyWith(
                      color: ctx.colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppInput(
                    controller: controller,
                    autofocus: true,
                    hintText: 'Введите значение (${habit.unit ?? ''})',
                    onSubmitted: (v) {
                      final parsed =
                          double.tryParse(v.replaceAll(',', '.').trim());
                      Navigator.of(ctx).pop(parsed);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      AppButton(
                        label: 'Сбросить',
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.sm,
                        onPressed: () => Navigator.of(ctx).pop(0.0),
                      ),
                      const SizedBox(width: 6),
                      AppButton(
                        label: 'Сохранить',
                        variant: AppButtonVariant.primary,
                        size: AppButtonSize.sm,
                        onPressed: () {
                          final parsed = double.tryParse(
                            controller.text.replaceAll(',', '.').trim(),
                          );
                          Navigator.of(ctx).pop(parsed);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      controller.dispose();
      if (submitted != null) {
        await repo.setQuantitativeValue(habit, date, submitted);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    final today = LocalDate.today();
    final habits = (ref.watch(habitsProvider).asData?.value ?? const <Habit>[])
        .where((h) => !HabitEngine.isMedicationExpired(h, today))
        .toList();
    final logsByHabit = ref.watch(habitLogsMapProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final selectedAreaId = ref.watch(selectedHabitAreaFilterProvider);
    final mode = ref.watch(habitScreenModeProvider);
    final habitGroupBy = ref.watch(uiPrefsProvider.select((s) => s.habitGroupBy));
    final selectedHabitId = ref.watch(selectedHabitIdProvider);
    final weekStart = ref.watch(selectedWeekStartProvider);
    final weekDays = weekStart.weekDays;
    final atRiskHour =
        ref.watch(appSettingsProvider).asData?.value?.habitAtRiskHour ?? 19;

    final filteredHabits = selectedAreaId == null
        ? habits
        : habits.where((h) => h.areaId == selectedAreaId).toList();

    final isCurrentWeek = weekStart == today.startOfWeek;
    final weekRangeLabel =
        '${weekDays.first.formatShortRussian()} – ${weekDays.last.formatShortRussian()}';

    void openHabitDetails(String habitId) {
      if (isDesktop) {
        ref.read(selectedHabitIdProvider.notifier).select(habitId);
      } else {
        showHabitDetailBottomSheet(context, habitId: habitId);
      }
    }

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScreenHeader(
          title: 'Привычки',
          subtitle: mode == HabitScreenMode.tracker
              ? 'Трекер недели · $weekRangeLabel'
              : 'Аналитика и тепловые карты',
          trailing: AppButton(
            label: isCompact ? 'Привычка' : 'Новая привычка',
            icon: Icons.add_rounded,
            variant: AppButtonVariant.primary,
            size: AppButtonSize.sm,
            onPressed: () => showHabitEditorDialog(context),
          ),
        ),
        // Mode switcher, week switcher & Area filter bar
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding(isDesktop),
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border:
                Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: isDesktop
              ? HorizontalWheelScrollView(
                  child: Row(
                    children: <Widget>[
                      _HabitModeSwitcher(
                        current: mode,
                        onSelect: (m) => ref
                            .read(habitScreenModeProvider.notifier)
                            .setMode(m),
                      ),
                      if (mode == HabitScreenMode.tracker) ...<Widget>[
                        const SizedBox(width: 12),
                        AppIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Предыдущая неделя',
                          onPressed: () => ref
                              .read(selectedWeekStartProvider.notifier)
                              .previousWeek(),
                        ),
                        const SizedBox(width: 6),
                        AppButton(
                          label: isCurrentWeek ? 'Эта неделя' : weekRangeLabel,
                          size: AppButtonSize.sm,
                          variant: isCurrentWeek
                              ? AppButtonVariant.secondary
                              : AppButtonVariant.ghost,
                          onPressed: () => ref
                              .read(selectedWeekStartProvider.notifier)
                              .goToCurrentWeek(),
                        ),
                        const SizedBox(width: 6),
                        AppIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Следующая неделя',
                          onPressed: isCurrentWeek
                              ? null
                              : () => ref
                                  .read(selectedWeekStartProvider.notifier)
                                  .nextWeek(),
                        ),
                        const SizedBox(width: 10),
                        _HabitGroupSwitcher(
                          groupBy: habitGroupBy,
                          onSelect: (g) => ref
                              .read(uiPrefsProvider.notifier)
                              .setHabitGroupBy(g),
                        ),
                      ],
                      if (areas.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 12),
                        _AreaFilterPill(
                          label: 'Все сферы',
                          selected: selectedAreaId == null,
                          onTap: () => ref
                              .read(selectedHabitAreaFilterProvider.notifier)
                              .select(null),
                        ),
                        for (final area in areas) ...<Widget>[
                          const SizedBox(width: 6),
                          _AreaFilterPill(
                            label: area.name,
                            colorToken: area.colorToken,
                            selected: selectedAreaId == area.id,
                            onTap: () => ref
                                .read(
                                  selectedHabitAreaFilterProvider.notifier,
                                )
                                .select(area.id),
                          ),
                        ],
                      ],
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _HabitModeSwitcher(
                      current: mode,
                      expanded: true,
                      onSelect: (m) => ref
                          .read(habitScreenModeProvider.notifier)
                          .setMode(m),
                    ),
                    if (mode == HabitScreenMode.tracker) ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          AppIconButton(
                            icon: Icons.chevron_left_rounded,
                            tooltip: 'Предыдущая неделя',
                            onPressed: () => ref
                                .read(selectedWeekStartProvider.notifier)
                                .previousWeek(),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AppButton(
                              label: isCurrentWeek
                                  ? 'Эта неделя'
                                  : weekRangeLabel,
                              size: AppButtonSize.sm,
                              expanded: true,
                              variant: isCurrentWeek
                                  ? AppButtonVariant.secondary
                                  : AppButtonVariant.ghost,
                              onPressed: () => ref
                                  .read(selectedWeekStartProvider.notifier)
                                  .goToCurrentWeek(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppIconButton(
                            icon: Icons.chevron_right_rounded,
                            tooltip: 'Следующая неделя',
                            onPressed: isCurrentWeek
                                ? null
                                : () => ref
                                    .read(selectedWeekStartProvider.notifier)
                                    .nextWeek(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _HabitGroupSwitcher(
                        groupBy: habitGroupBy,
                        expanded: true,
                        onSelect: (g) => ref
                            .read(uiPrefsProvider.notifier)
                            .setHabitGroupBy(g),
                      ),
                    ],
                    if (areas.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      HorizontalWheelScrollView(
                        child: Row(
                          children: <Widget>[
                            _AreaFilterPill(
                              label: 'Все сферы',
                              selected: selectedAreaId == null,
                              onTap: () => ref
                                  .read(
                                    selectedHabitAreaFilterProvider.notifier,
                                  )
                                  .select(null),
                            ),
                            for (final area in areas) ...<Widget>[
                              const SizedBox(width: 6),
                              _AreaFilterPill(
                                label: area.name,
                                colorToken: area.colorToken,
                                selected: selectedAreaId == area.id,
                                onTap: () => ref
                                    .read(
                                      selectedHabitAreaFilterProvider.notifier,
                                    )
                                    .select(area.id),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        Expanded(
          child: mode == HabitScreenMode.statistics
              ? HabitsStatisticsView(
                  habits: filteredHabits,
                  logsByHabit: logsByHabit,
                  areas: areas,
                  today: today,
                  defaultAtRiskHour: atRiskHour,
                  isDesktop: isDesktop,
                  onSelectHabit: openHabitDetails,
                )
              : (filteredHabits.isEmpty
                  ? EmptyState(
                      icon: Icons.grid_view_outlined,
                      title: 'Нет активных привычек',
                      description:
                          'Создайте первую привычку, чтобы отслеживать регулярность.',
                      action: AppButton(
                        label: 'Создать привычку',
                        variant: AppButtonVariant.primary,
                        onPressed: () => showHabitEditorDialog(context),
                      ),
                    )
                  : _buildTrackerList(
                      context: context,
                      ref: ref,
                      filteredHabits: filteredHabits,
                      logsByHabit: logsByHabit,
                      areas: areas,
                      areaById: areaById,
                      habitGroupBy: habitGroupBy,
                      weekDays: weekDays,
                      today: today,
                      atRiskHour: atRiskHour,
                      isCurrentWeek: isCurrentWeek,
                      isDesktop: isDesktop,
                      isCompact: isCompact,
                      selectedHabitId: isDesktop ? selectedHabitId : null,
                      onOpenDetails: openHabitDetails,
                    )),
        ),
      ],
    );

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: <Widget>[
            Expanded(child: mainColumn),
            if (isDesktop &&
                selectedHabitId != null &&
                habits.any((h) => h.id == selectedHabitId))
              SizedBox(
                width: 400,
                child: HabitDetailPanel(
                  habitId: selectedHabitId,
                  onClose: () =>
                      ref.read(selectedHabitIdProvider.notifier).select(null),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static bool _isCompletedForCurrentWeek(
    Habit habit,
    HabitEvaluation eval,
  ) {
    if (eval.isCompletedToday) return true;
    if (eval.weeklyTarget != null &&
        !eval.isAntiWeeklyLimit &&
        eval.doneThisWeek >= eval.weeklyTarget!) {
      return true;
    }
    return false;
  }

  static bool _isTodaySectionHabit(Habit habit, HabitEvaluation eval) {
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    if (schedule == HabitScheduleType.timesPerWeek || eval.isAntiWeeklyLimit) {
      return false;
    }
    return eval.isDueToday;
  }

  Widget _buildTrackerList({
    required BuildContext context,
    required WidgetRef ref,
    required List<Habit> filteredHabits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required List<Area> areas,
    required Map<String, Area> areaById,
    required String habitGroupBy,
    required List<LocalDate> weekDays,
    required LocalDate today,
    required int atRiskHour,
    required bool isCurrentWeek,
    required bool isDesktop,
    required bool isCompact,
    required String? selectedHabitId,
    required ValueChanged<String> onOpenDetails,
  }) {
    final c = context.colors;
    final evalById = <String, HabitEvaluation>{
      for (final h in filteredHabits)
        h.id: HabitEngine.evaluate(
          habit: h,
          logsByDate: logsByHabit[h.id] ?? const <LocalDate, HabitLog>{},
          today: today,
          defaultAtRiskHour: atRiskHour,
        ),
    };

    final todayHabits = <Habit>[];
    final weeklyHabits = <Habit>[];
    final bottomHabits = <Habit>[];
    if (isCurrentWeek) {
      for (final h in filteredHabits) {
        final eval = evalById[h.id]!;
        if (_isCompletedForCurrentWeek(h, eval)) {
          bottomHabits.add(h);
        } else if (_isTodaySectionHabit(h, eval)) {
          todayHabits.add(h);
        } else {
          weeklyHabits.add(h);
        }
      }
      bottomHabits.sort(HabitEngine.compareByFrequency);
    } else {
      weeklyHabits.addAll(filteredHabits);
    }

    List<Widget> buildGroupedHabits(List<Habit> source) {
      if (source.isEmpty) return const <Widget>[];
      if (habitGroupBy == 'area') {
        return _buildAreaGroups(
          context: context,
          ref: ref,
          habits: source,
          areas: areas,
          areaById: areaById,
          evalById: evalById,
          logsByHabit: logsByHabit,
          weekDays: weekDays,
          today: today,
          atRiskHour: atRiskHour,
          selectedHabitId: selectedHabitId,
          onOpenDetails: onOpenDetails,
        );
      }
      return <Widget>[
        for (final tod in HabitTimeOfDay.values)
          ..._buildTimeGroup(
            context: context,
            ref: ref,
            timeOfDay: tod,
            habits: source,
            evalById: evalById,
            logsByHabit: logsByHabit,
            areaById: areaById,
            weekDays: weekDays,
            today: today,
            atRiskHour: atRiskHour,
            selectedHabitId: selectedHabitId,
            onOpenDetails: onOpenDetails,
          ),
      ];
    }

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(isDesktop),
        vertical: AppSpacing.lg,
      ),
      children: <Widget>[
        if (!isCompact) ...<Widget>[
          _MatrixWeekHeaderRow(
            weekDays: weekDays,
            today: today,
            isCompact: isCompact,
          ),
          const SizedBox(height: 8),
        ],
        if (isCurrentWeek) ...<Widget>[
          if (todayHabits.isNotEmpty) ...<Widget>[
            _TrackerSectionHeader(
              title: 'На сегодня',
              count: todayHabits.length,
              accentColor: c.accentPrimary,
            ),
            ...buildGroupedHabits(todayHabits),
          ],
          if (weeklyHabits.isNotEmpty) ...<Widget>[
            if (todayHabits.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Divider(color: c.borderSubtle, height: 1),
              const SizedBox(height: 12),
            ],
            _TrackerSectionHeader(
              title: 'На неделе',
              count: weeklyHabits.length,
            ),
            ...buildGroupedHabits(weeklyHabits),
          ],
        ] else
          ...buildGroupedHabits(weeklyHabits),
        if (isCurrentWeek && bottomHabits.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            onTap: () => setState(
              () => _completedSectionExpanded = !_completedSectionExpanded,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: <Widget>[
                  Icon(
                    _completedSectionExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 18,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Выполненные',
                    style: AppTypography.sectionTitle(c).copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${bottomHabits.length}',
                    style: AppTypography.meta(c),
                  ),
                ],
              ),
            ),
          ),
          if (_completedSectionExpanded) ...<Widget>[
            const SizedBox(height: 4),
            for (final habit in bottomHabits)
              Builder(
                builder: (ctx) {
                  final habitLogs =
                      logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
                  return HabitMatrixRow(
                    habit: habit,
                    evaluation: evalById[habit.id]!,
                    logsByDate: habitLogs,
                    weekDays: weekDays,
                    today: today,
                    area:
                        habit.areaId != null ? areaById[habit.areaId] : null,
                    selected: selectedHabitId == habit.id,
                    onTapDay: (d) => _handleDayTap(ref, habit, d),
                    onLongPressDay: (d) =>
                        _handleDayLongPress(ctx, ref, habit, d, habitLogs[d]),
                    onEdit: () => onOpenDetails(habit.id),
                  );
                },
              ),
          ],
        ],
      ],
    );
  }

  List<Widget> _buildTimeGroup({
    required BuildContext context,
    required WidgetRef ref,
    required HabitTimeOfDay timeOfDay,
    required List<Habit> habits,
    required Map<String, HabitEvaluation> evalById,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required Map<String, Area> areaById,
    required List<LocalDate> weekDays,
    required LocalDate today,
    required int atRiskHour,
    required String? selectedHabitId,
    required ValueChanged<String> onOpenDetails,
  }) {
    final c = context.colors;
    final groupHabits = habits
        .where((h) => HabitTimeOfDay.fromValue(h.timeOfDay) == timeOfDay)
        .toList()
      ..sort(HabitEngine.compareByFrequency);
    if (groupHabits.isEmpty) return const <Widget>[];

    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
        child: Text(
          timeOfDay.label,
          style: AppTypography.sectionTitle(c),
        ),
      ),
      for (final habit in groupHabits)
        Builder(
          builder: (ctx) {
            final habitLogs = logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
            final eval = evalById[habit.id] ??
                HabitEngine.evaluate(
                  habit: habit,
                  logsByDate: habitLogs,
                  today: today,
                  defaultAtRiskHour: atRiskHour,
                );
            return HabitMatrixRow(
              habit: habit,
              evaluation: eval,
              logsByDate: habitLogs,
              weekDays: weekDays,
              today: today,
              area: habit.areaId != null ? areaById[habit.areaId] : null,
              selected: selectedHabitId == habit.id,
              onTapDay: (d) => _handleDayTap(ref, habit, d),
              onLongPressDay: (d) =>
                  _handleDayLongPress(ctx, ref, habit, d, habitLogs[d]),
              onEdit: () => onOpenDetails(habit.id),
            );
          },
        ),
      const SizedBox(height: 6),
    ];
  }

  List<Widget> _buildAreaGroups({
    required BuildContext context,
    required WidgetRef ref,
    required List<Habit> habits,
    required List<Area> areas,
    required Map<String, Area> areaById,
    required Map<String, HabitEvaluation> evalById,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required List<LocalDate> weekDays,
    required LocalDate today,
    required int atRiskHour,
    required String? selectedHabitId,
    required ValueChanged<String> onOpenDetails,
  }) {
    final c = context.colors;
    final grouped = <String?, List<Habit>>{};
    for (final h in habits) {
      final key = (h.areaId != null && areaById.containsKey(h.areaId))
          ? h.areaId
          : null;
      grouped.putIfAbsent(key, () => <Habit>[]).add(h);
    }
    final orderedKeys = <String?>[
      for (final a in areas)
        if (grouped.containsKey(a.id)) a.id,
      if (grouped.containsKey(null)) null,
    ];

    final widgets = <Widget>[];
    for (final key in orderedKeys) {
      final area = key != null ? areaById[key] : null;
      final groupHabits = grouped[key]!..sort(HabitEngine.compareByFrequency);
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Row(
            children: <Widget>[
              if (area != null) ...<Widget>[
                ColorDot(token: area.colorToken, size: 7),
                const SizedBox(width: 7),
              ],
              Text(
                area?.name ?? 'Без сферы',
                style: AppTypography.sectionTitle(c),
              ),
              const SizedBox(width: 6),
              Text(
                '${groupHabits.length}',
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
      );
      for (final habit in groupHabits) {
        widgets.add(
          Builder(
            builder: (ctx) {
              final habitLogs =
                  logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
              final eval = evalById[habit.id] ??
                  HabitEngine.evaluate(
                    habit: habit,
                    logsByDate: habitLogs,
                    today: today,
                    defaultAtRiskHour: atRiskHour,
                  );
              return HabitMatrixRow(
                habit: habit,
                evaluation: eval,
                logsByDate: habitLogs,
                weekDays: weekDays,
                today: today,
                area: area,
                selected: selectedHabitId == habit.id,
                onTapDay: (d) => _handleDayTap(ref, habit, d),
                onLongPressDay: (d) =>
                    _handleDayLongPress(ctx, ref, habit, d, habitLogs[d]),
                onEdit: () => onOpenDetails(habit.id),
              );
            },
          ),
        );
      }
      widgets.add(const SizedBox(height: 6));
    }
    return widgets;
  }
}

class _TrackerSectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color? accentColor;

  const _TrackerSectionHeader({
    required this.title,
    required this.count,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: Row(
        children: <Widget>[
          Text(
            title.toUpperCase(),
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: accentColor ?? c.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              color: c.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitGroupSwitcher extends StatelessWidget {
  final String groupBy;
  final ValueChanged<String> onSelect;
  final bool expanded;

  const _HabitGroupSwitcher({
    required this.groupBy,
    required this.onSelect,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppSegmentedControl<String>(
      items: const <({String value, String label})>[
        (value: 'timeOfDay', label: 'По времени'),
        (value: 'area', label: 'По сферам'),
      ],
      selected: groupBy,
      expanded: expanded,
      onChanged: onSelect,
    );
  }
}

class _HabitModeSwitcher extends StatelessWidget {
  final HabitScreenMode current;
  final ValueChanged<HabitScreenMode> onSelect;
  final bool expanded;

  const _HabitModeSwitcher({
    required this.current,
    required this.onSelect,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppSegmentedControl<HabitScreenMode>(
      items: <({HabitScreenMode value, String label})>[
        for (final m in HabitScreenMode.values) (value: m, label: m.label),
      ],
      selected: current,
      expanded: expanded,
      onChanged: onSelect,
    );
  }
}

class _MatrixWeekHeaderRow extends StatelessWidget {
  final List<LocalDate> weekDays;
  final LocalDate today;
  final bool isCompact;

  const _MatrixWeekHeaderRow({
    required this.weekDays,
    required this.today,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cellSize = isCompact ? 24.0 : 28.0;
    final cellGap = isCompact ? 4.0 : 6.0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 14),
      child: Row(
        children: <Widget>[
          const Expanded(child: SizedBox.shrink()),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (var i = 0; i < weekDays.length; i++) ...<Widget>[
                if (i > 0) SizedBox(width: cellGap),
                SizedBox(
                  width: cellSize,
                  child: Column(
                    children: <Widget>[
                      Text(
                        LocalDate.shortWeekdayNames[i],
                        textAlign: TextAlign.center,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: weekDays[i] == today
                              ? c.accentPrimary
                              : c.textMuted,
                        ),
                      ),
                      Text(
                        '${weekDays[i].day}',
                        textAlign: TextAlign.center,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 10.5,
                          color: weekDays[i] == today
                              ? c.textPrimary
                              : c.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AreaFilterPill extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool selected;
  final VoidCallback onTap;

  const _AreaFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
  });

  @override
  Widget build(BuildContext context) {
    return AppChoiceChip(
      label: label,
      dotToken: colorToken,
      selected: selected,
      onTap: onTap,
    );
  }
}
