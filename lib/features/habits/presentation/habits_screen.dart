import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  Timer? _dateRefreshTimer;
  LocalDate _lastSeenToday = LocalDate.today();

  @override
  void initState() {
    super.initState();
    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      _dateRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (!mounted) return;
        final nowToday = LocalDate.today();
        if (nowToday != _lastSeenToday) {
          _lastSeenToday = nowToday;
          ref.read(selectedWeekStartProvider.notifier).refreshForToday();
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _dateRefreshTimer?.cancel();
    super.dispose();
  }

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

    final areaFilterButton = areas.isEmpty
        ? null
        : AppFilterMenuButton<String?>(
            label: selectedAreaId == null
                ? 'Все сферы'
                : (areaById[selectedAreaId]?.name ?? 'Сфера'),
            dotColor: selectedAreaId != null
                ? c.dotColor(areaById[selectedAreaId]?.colorToken)
                : null,
            active: selectedAreaId != null,
            tooltip: 'Фильтр по сфере',
            items: <({String? value, String label, Color? dotColor, bool selected})>[
              (
                value: null,
                label: 'Все сферы',
                dotColor: null,
                selected: selectedAreaId == null,
              ),
              for (final area in areas)
                (
                  value: area.id,
                  label: area.name,
                  dotColor: c.dotColor(area.colorToken),
                  selected: selectedAreaId == area.id,
                ),
            ],
            onSelected: (areaId) => ref
                .read(selectedHabitAreaFilterProvider.notifier)
                .select(areaId),
          );

    final weekMenuButton = mode != HabitScreenMode.tracker
        ? null
        : PopupMenuButton<String>(
            color: c.cardSurface,
            tooltip: 'Выбор недели ($weekRangeLabel)',
            onSelected: (action) async {
              final notifier = ref.read(selectedWeekStartProvider.notifier);
              switch (action) {
                case 'current':
                  notifier.goToCurrentWeek();
                case 'prev':
                  notifier.previousWeek();
                case 'next':
                  notifier.nextWeek();
                case 'pick':
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime(
                      weekStart.year,
                      weekStart.month,
                      weekStart.day,
                    ),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(today.year, today.month, today.day),
                  );
                  if (picked != null && context.mounted) {
                    notifier.selectWeek(
                      LocalDate.fromDateTime(picked).startOfWeek,
                    );
                  }
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'current',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Эта неделя', style: AppTypography.bodyDesktop(c)),
                    if (isCurrentWeek) ...<Widget>[
                      const SizedBox(width: 8),
                      Icon(Icons.check_rounded, size: 16, color: c.accentPrimary),
                    ],
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'prev',
                child: Text(
                  'Предыдущая неделя',
                  style: AppTypography.bodyDesktop(c),
                ),
              ),
              if (!isCurrentWeek)
                PopupMenuItem<String>(
                  value: 'next',
                  child: Text(
                    'Следующая неделя',
                    style: AppTypography.bodyDesktop(c),
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'pick',
                child: Text(
                  'Выбрать дату...',
                  style: AppTypography.bodyDesktop(c),
                ),
              ),
            ],
            child: Semantics(
              button: true,
              label: 'Выбор недели',
              child: Container(
                width: isDesktop
                    ? AppSpacing.controlHeightSm
                    : AppSpacing.controlHeightSmMobile,
                height: isDesktop
                    ? AppSpacing.controlHeightSm
                    : AppSpacing.controlHeightSmMobile,
                decoration: BoxDecoration(
                  color: !isCurrentWeek ? c.selectedSurface : c.controlSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(
                    color: !isCurrentWeek ? c.accentPrimary : c.borderSubtle,
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: !isCurrentWeek ? c.accentPrimary : c.textSecondary,
                ),
              ),
            ),
          );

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
        // Single compact row: Трекер/Статистика + Сфера + календарь недели
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding(isDesktop),
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border:
                Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: HorizontalWheelScrollView(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _HabitModeSwitcher(
                        current: mode,
                        onSelect: (m) => ref
                            .read(habitScreenModeProvider.notifier)
                            .setMode(m),
                      ),
                      if (areaFilterButton != null) ...<Widget>[
                        const SizedBox(width: 8),
                        areaFilterButton,
                      ],
                    ],
                  ),
                ),
              ),
              if (weekMenuButton != null) ...<Widget>[
                const SizedBox(width: 8),
                weekMenuButton,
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
                      areaById: areaById,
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
    if (HabitType.fromValue(habit.habitType) == HabitType.anti) {
      return true;
    }
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    if (schedule == HabitScheduleType.timesPerWeek) {
      return false;
    }
    return eval.isDueToday;
  }

  Widget _buildTrackerList({
    required BuildContext context,
    required WidgetRef ref,
    required List<Habit> filteredHabits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required Map<String, Area> areaById,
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

    final medHabits = <Habit>[];
    final todayHabits = <Habit>[];
    final weeklyHabits = <Habit>[];
    final bottomHabits = <Habit>[];
    if (isCurrentWeek) {
      for (final h in filteredHabits) {
        final eval = evalById[h.id]!;
        final isMed = HabitType.fromValue(h.habitType) == HabitType.medication;
        if (_isCompletedForCurrentWeek(h, eval)) {
          bottomHabits.add(h);
        } else if (isMed) {
          medHabits.add(h);
        } else if (_isTodaySectionHabit(h, eval)) {
          todayHabits.add(h);
        } else {
          weeklyHabits.add(h);
        }
      }
      medHabits.sort((a, b) => HabitEngine.compareWithArea(a, b, areaById));
      bottomHabits.sort((a, b) => HabitEngine.compareWithArea(a, b, areaById));
    } else {
      for (final h in filteredHabits) {
        if (HabitType.fromValue(h.habitType) == HabitType.medication) {
          medHabits.add(h);
        } else {
          weeklyHabits.add(h);
        }
      }
      medHabits.sort((a, b) => HabitEngine.compareWithArea(a, b, areaById));
    }

    Widget buildHabitRow(Habit habit) {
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
        onToggleMedicationDose: (d, doseIdx) => ref
            .read(habitRepositoryProvider)
            .toggleMedicationDose(habit, d, doseIdx),
        onLongPressDay: (d) =>
            _handleDayLongPress(context, ref, habit, d, habitLogs[d]),
        onEdit: () => onOpenDetails(habit.id),
      );
    }

    List<Widget> buildGroupedHabits(List<Habit> source) {
      if (source.isEmpty) return const <Widget>[];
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
        if (medHabits.isNotEmpty) ...<Widget>[
          _TrackerSectionHeader(
            title: 'Лекарства',
            count: medHabits.length,
            accentColor: c.accentPrimary,
          ),
          const SizedBox(height: 4),
          for (final habit in medHabits) buildHabitRow(habit),
          if (todayHabits.isNotEmpty || weeklyHabits.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Divider(color: c.borderSubtle, height: 1),
            const SizedBox(height: 12),
          ],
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
                    onToggleMedicationDose: (d, doseIdx) => ref
                        .read(habitRepositoryProvider)
                        .toggleMedicationDose(habit, d, doseIdx),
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
      ..sort((a, b) => HabitEngine.compareWithArea(a, b, areaById));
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
              onToggleMedicationDose: (d, doseIdx) => ref
                  .read(habitRepositoryProvider)
                  .toggleMedicationDose(habit, d, doseIdx),
              onLongPressDay: (d) =>
                  _handleDayLongPress(ctx, ref, habit, d, habitLogs[d]),
              onEdit: () => onOpenDetails(habit.id),
            );
          },
        ),
      const SizedBox(height: 6),
    ];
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

class _HabitModeSwitcher extends StatelessWidget {
  final HabitScreenMode current;
  final ValueChanged<HabitScreenMode> onSelect;

  const _HabitModeSwitcher({
    required this.current,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return AppSegmentedControl<HabitScreenMode>(
      items: <({HabitScreenMode value, String label})>[
        for (final m in HabitScreenMode.values) (value: m, label: m.label),
      ],
      selected: current,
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
