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
    BuildContext context,
    WidgetRef ref,
    Habit habit,
    LocalDate date,
    HabitLog? existingLog,
  ) async {
    final repo = ref.read(habitRepositoryProvider);
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.medication &&
        HabitEngine.medicationDoseCount(habit) > 1) {
      await _openDayActionSheet(context, ref, habit, date, existingLog);
      return;
    }
    switch (type) {
      case HabitType.binary:
      case HabitType.medication:
        await repo.toggleBinaryDay(habit, date);
      case HabitType.quantitative:
        await repo.incrementQuantitativeDay(habit, date);
      case HabitType.anti:
        await repo.toggleAntiCleanDay(habit, date);
    }
  }

  Future<void> _openDayActionSheet(
    BuildContext context,
    WidgetRef ref,
    Habit habit,
    LocalDate date,
    HabitLog? existingLog,
  ) async {
    final repo = ref.read(habitRepositoryProvider);
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.medication &&
        HabitEngine.medicationDoseCount(habit) > 1) {
      final doses = HabitEngine.medicationDoseLabels(habit);
      var currentLog = existingLog;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: context.colors.bgSurface2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final dc = sheetCtx.colors;
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      '${habit.name} · ${date.formatShortRussian()}',
                      style: AppTypography.sectionTitle(dc)
                          .copyWith(color: dc.textPrimary),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (var i = 0; i < doses.length; i++)
                          Builder(
                            builder: (_) {
                              final taken = HabitEngine.isMedicationDoseDone(
                                habit,
                                currentLog,
                                i,
                              );
                              return AppChoiceChip(
                                label: doses[i],
                                selected: taken,
                                onTap: () async {
                                  await repo.toggleMedicationDose(
                                    habit,
                                    date,
                                    i,
                                  );
                                  if (!mounted) return;
                                  final fresh = ref.read(habitLogsMapProvider);
                                  setSheetState(
                                    () => currentLog = fresh[habit.id]?[date],
                                  );
                                },
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        AppButton(
                          label: 'Готово',
                          size: AppButtonSize.sm,
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      return;
    }

    if (type == HabitType.anti) {
      final isRelapse = HabitEngine.isDayRelapse(habit, existingLog);
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: context.colors.bgSurface2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (ctx) {
          final dc = ctx.colors;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '${habit.name} · ${date.formatShortRussian()}',
                    style: AppTypography.sectionTitle(dc)
                        .copyWith(color: dc.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      AppButton(
                        label: 'Чистый день',
                        variant: !isRelapse
                            ? AppButtonVariant.primary
                            : AppButtonVariant.secondary,
                        size: AppButtonSize.sm,
                        onPressed: () => Navigator.of(ctx).pop('clean'),
                      ),
                      AppButton(
                        label: 'Отметить случай',
                        variant: isRelapse
                            ? AppButtonVariant.danger
                            : AppButtonVariant.secondary,
                        size: AppButtonSize.sm,
                        onPressed: () => Navigator.of(ctx).pop('relapse'),
                      ),
                      if (existingLog != null && existingLog.deletedAt == null)
                        AppButton(
                          label: 'Очистить',
                          variant: AppButtonVariant.ghost,
                          size: AppButtonSize.sm,
                          onPressed: () => Navigator.of(ctx).pop('clear'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
      if (choice == 'clean') {
        await repo.toggleAntiCleanDay(habit, date);
      } else if (choice == 'relapse') {
        await repo.markAntiRelapse(habit, date);
      } else if (choice == 'clear') {
        await repo.clearDayLog(habit.id, date);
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
                    style: AppTypography.sectionTitle(ctx.colors)
                        .copyWith(color: ctx.colors.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  AppInput(
                    controller: controller,
                    autofocus: true,
                    hintText: 'Введите значение (${habit.unit ?? ''})',
                    onSubmitted: (v) {
                      final parsed = double.tryParse(
                        v.replaceAll(',', '.').trim(),
                      );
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
    final weekStart = ref.watch(selectedWeekStartProvider);
    final weekDays = weekStart.weekDays;
    final isCurrentWeek = weekStart == today.startOfWeek;
    final filterDate = isCurrentWeek ? today : weekDays.first;
    final habitsAsync = ref.watch(habitsProvider);
    final habits = (habitsAsync.asData?.value ?? const <Habit>[])
        .where((h) => !HabitEngine.isMedicationExpired(h, filterDate))
        .toList();
    final logsByHabit = ref.watch(habitLogsMapProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final selectedAreaId = ref.watch(selectedHabitAreaFilterProvider);
    final mode = ref.watch(habitScreenModeProvider);
    final selectedHabitId = ref.watch(selectedHabitIdProvider);
    final atRiskHour =
        ref.watch(appSettingsProvider).asData?.value?.habitAtRiskHour ?? 19;

    final filteredHabits = selectedAreaId == null
        ? habits
        : habits.where((h) => h.areaId == selectedAreaId).toList();

    final weekRangeLabel =
        '${weekDays.first.formatShortRussian()} – ${weekDays.last.formatShortRussian()}';

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showSideInspector = isDesktop &&
                AppSpacing.canShowSideInspector(constraints.maxWidth);

            void openHabitDetails(String habitId) {
              if (showSideInspector) {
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
                    items: <({
                      String? value,
                      String label,
                      Color? dotColor,
                      bool selected,
                    })>[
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

            final weekPagerControl = mode != HabitScreenMode.tracker
                ? null
                : _WeekPagerControl(
                    label: weekRangeLabel,
                    isCurrentWeek: isCurrentWeek,
                    isDesktop: isDesktop,
                    onPrev: () => ref
                        .read(selectedWeekStartProvider.notifier)
                        .previousWeek(),
                    onNext: isCurrentWeek
                        ? null
                        : () => ref
                            .read(selectedWeekStartProvider.notifier)
                            .nextWeek(),
                    onToday: isCurrentWeek
                        ? null
                        : () => ref
                            .read(selectedWeekStartProvider.notifier)
                            .goToCurrentWeek(),
                    onPickDate: () async {
                      final notifier = ref.read(
                        selectedWeekStartProvider.notifier,
                      );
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
                    },
                  );

            final mainColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ScreenHeader(
                  title: 'Привычки',
                  subtitle: mode == HabitScreenMode.tracker
                      ? 'Трекер недели'
                      : 'Аналитика и тепловые карты',
                  trailing: AppButton(
                    label: isCompact ? 'Привычка' : 'Новая привычка',
                    icon: Icons.add_rounded,
                    variant: AppButtonVariant.primary,
                    size: AppButtonSize.sm,
                    onPressed: () => showHabitEditorDialog(context),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.pagePadding(isDesktop),
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgCanvas,
                    border: Border(
                      bottom: BorderSide(color: c.borderSubtle, width: 1),
                    ),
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
                              if (weekPagerControl != null) ...<Widget>[
                                const SizedBox(width: 8),
                                weekPagerControl,
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: habitsAsync.hasError && !habitsAsync.hasValue
                      ? EmptyState(
                          icon: Icons.error_outline_rounded,
                          title: 'Не удалось загрузить привычки',
                          description: 'Попробуйте обновить список.',
                          action: AppButton(
                            label: 'Повторить',
                            onPressed: () => ref.invalidate(habitsProvider),
                          ),
                        )
                      : habitsAsync.isLoading && !habitsAsync.hasValue
                          ? const Center(child: CircularProgressIndicator())
                          : mode == HabitScreenMode.statistics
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
                                  ? (habits.isEmpty
                                      ? EmptyState(
                                          icon: Icons.grid_view_outlined,
                                          title: 'Нет активных привычек',
                                          description:
                                              'Создайте первую привычку, чтобы отслеживать регулярность.',
                                          action: AppButton(
                                            label: 'Создать привычку',
                                            variant: AppButtonVariant.primary,
                                            onPressed: () =>
                                                showHabitEditorDialog(context),
                                          ),
                                        )
                                      : EmptyState(
                                          icon: Icons.filter_list_off_rounded,
                                          title:
                                              'Нет привычек в выбранной сфере',
                                          description:
                                              'Сбросьте фильтр сферы, чтобы увидеть все привычки.',
                                          action: AppButton(
                                            label: 'Показать все',
                                            onPressed: () => ref
                                                .read(
                                                  selectedHabitAreaFilterProvider
                                                      .notifier,
                                                )
                                                .select(null),
                                          ),
                                        ))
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
                                      selectedHabitId: showSideInspector
                                          ? selectedHabitId
                                          : null,
                                      onOpenDetails: openHabitDetails,
                                    )),
                ),
              ],
            );

            return Row(
              children: <Widget>[
                Expanded(child: mainColumn),
                if (showSideInspector &&
                    selectedHabitId != null &&
                    habits.any((h) => h.id == selectedHabitId))
                  SizedBox(
                    width: AppSpacing.detailPanelWidth,
                    child: HabitDetailPanel(
                      habitId: selectedHabitId,
                      onClose: () => ref
                          .read(selectedHabitIdProvider.notifier)
                          .select(null),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static bool _isTodaySectionHabit(Habit habit, HabitEvaluation eval) {
    if (HabitType.fromValue(habit.habitType) == HabitType.anti) {
      return true;
    }
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    if (schedule == HabitScheduleType.timesPerWeek) {
      return false;
    }
    return eval.isDueToday || eval.isCompletedToday;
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
    final evalDate = isCurrentWeek ? today : weekDays.last;
    final evalById = <String, HabitEvaluation>{
      for (final h in filteredHabits)
        h.id: HabitEngine.evaluate(
          habit: h,
          logsByDate: logsByHabit[h.id] ?? const <LocalDate, HabitLog>{},
          today: evalDate,
          defaultAtRiskHour: atRiskHour,
          isPastWeek: !isCurrentWeek,
        ),
    };

    int compareTrackerHabits(Habit a, Habit b) {
      if (isCurrentWeek) {
        final riskCmp = HabitEngine.riskPriority(evalById[a.id]!.riskState)
            .compareTo(HabitEngine.riskPriority(evalById[b.id]!.riskState));
        if (riskCmp != 0) return riskCmp;
      }
      return HabitEngine.compareWithArea(a, b, areaById);
    }

    final medHabits = <Habit>[];
    final todayHabits = <Habit>[];
    final weeklyHabits = <Habit>[];
    if (isCurrentWeek) {
      for (final h in filteredHabits) {
        final eval = evalById[h.id]!;
        final isMed = HabitType.fromValue(h.habitType) == HabitType.medication;
        if (isMed) {
          medHabits.add(h);
        } else if (_isTodaySectionHabit(h, eval)) {
          todayHabits.add(h);
        } else {
          weeklyHabits.add(h);
        }
      }
      medHabits.sort(compareTrackerHabits);
    } else {
      for (final h in filteredHabits) {
        if (HabitType.fromValue(h.habitType) == HabitType.medication) {
          medHabits.add(h);
        } else {
          weeklyHabits.add(h);
        }
      }
      medHabits.sort(compareTrackerHabits);
    }

    Widget buildHabitRow(Habit habit) {
      final habitLogs = logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
      final eval = evalById[habit.id] ??
          HabitEngine.evaluate(
            habit: habit,
            logsByDate: habitLogs,
            today: evalDate,
            defaultAtRiskHour: atRiskHour,
            isPastWeek: !isCurrentWeek,
          );
      return HabitMatrixRow(
        habit: habit,
        evaluation: eval,
        logsByDate: habitLogs,
        weekDays: weekDays,
        today: today,
        isCurrentWeek: isCurrentWeek,
        area: habit.areaId != null ? areaById[habit.areaId] : null,
        selected: selectedHabitId == habit.id,
        onTapDay: (d) => _handleDayTap(context, ref, habit, d, habitLogs[d]),
        onToggleMedicationDose: (d, doseIdx) => ref
            .read(habitRepositoryProvider)
            .toggleMedicationDose(habit, d, doseIdx),
        onLongPressDay: (d) =>
            _openDayActionSheet(context, ref, habit, d, habitLogs[d]),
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
            isCurrentWeek: isCurrentWeek,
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
    required bool isCurrentWeek,
    required int atRiskHour,
    required String? selectedHabitId,
    required ValueChanged<String> onOpenDetails,
  }) {
    final c = context.colors;
    final evalDate = isCurrentWeek ? today : weekDays.last;
    final groupHabits = habits
        .where((h) => HabitTimeOfDay.fromValue(h.timeOfDay) == timeOfDay)
        .toList()
      ..sort((a, b) {
        if (isCurrentWeek) {
          final ra = evalById[a.id]?.riskState;
          final rb = evalById[b.id]?.riskState;
          if (ra != null && rb != null) {
            final riskCmp =
                HabitEngine.riskPriority(ra).compareTo(HabitEngine.riskPriority(rb));
            if (riskCmp != 0) return riskCmp;
          }
        }
        return HabitEngine.compareWithArea(a, b, areaById);
      });
    if (groupHabits.isEmpty) return const <Widget>[];

    return <Widget>[
      if (timeOfDay != HabitTimeOfDay.anytime)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Text(timeOfDay.label, style: AppTypography.sectionTitle(c)),
        ),
      for (final habit in groupHabits)
        Builder(
          builder: (ctx) {
            final habitLogs =
                logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
            final eval = evalById[habit.id] ??
                HabitEngine.evaluate(
                  habit: habit,
                  logsByDate: habitLogs,
                  today: evalDate,
                  defaultAtRiskHour: atRiskHour,
                  isPastWeek: !isCurrentWeek,
                );
            return HabitMatrixRow(
              habit: habit,
              evaluation: eval,
              logsByDate: habitLogs,
              weekDays: weekDays,
              today: today,
              isCurrentWeek: isCurrentWeek,
              area: habit.areaId != null ? areaById[habit.areaId] : null,
              selected: selectedHabitId == habit.id,
              onTapDay: (d) => _handleDayTap(ctx, ref, habit, d, habitLogs[d]),
              onToggleMedicationDose: (d, doseIdx) => ref
                  .read(habitRepositoryProvider)
                  .toggleMedicationDose(habit, d, doseIdx),
              onLongPressDay: (d) =>
                  _openDayActionSheet(ctx, ref, habit, d, habitLogs[d]),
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
            style: AppTypography.meta(c)
                .copyWith(fontSize: 11, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

class _HabitModeSwitcher extends StatelessWidget {
  final HabitScreenMode current;
  final ValueChanged<HabitScreenMode> onSelect;

  const _HabitModeSwitcher({required this.current, required this.onSelect});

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

class _WeekPagerControl extends StatelessWidget {
  final String label;
  final bool isCurrentWeek;
  final bool isDesktop;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onToday;
  final VoidCallback onPickDate;

  const _WeekPagerControl({
    required this.label,
    required this.isCurrentWeek,
    required this.isDesktop,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final height = isDesktop
        ? AppSpacing.controlHeightSm
        : AppSpacing.controlHeightSmMobile;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          height: height,
          decoration: BoxDecoration(
            color: c.controlSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(color: c.borderSubtle, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppIconButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Предыдущая неделя',
                onPressed: onPrev,
                size: height,
                iconSize: 18,
              ),
              Semantics(
                button: true,
                label: 'Выбрать дату недели: $label',
                child: Tooltip(
                  message: 'Выбрать неделю в календаре',
                  child: InkWell(
                    onTap: onPickDate,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color:
                                isCurrentWeek ? c.textSecondary : c.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            label,
                            style: AppTypography.meta(c).copyWith(
                              fontWeight: isCurrentWeek
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                              color: isCurrentWeek
                                  ? c.textSecondary
                                  : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              AppIconButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Следующая неделя',
                onPressed: onNext,
                size: height,
                iconSize: 18,
                iconColor: onNext == null ? c.textMuted : c.textSecondary,
              ),
            ],
          ),
        ),
        if (onToday != null) ...<Widget>[
          const SizedBox(width: 6),
          AppButton(
            label: 'Эта неделя',
            variant: AppButtonVariant.ghost,
            size: AppButtonSize.sm,
            onPressed: onToday,
          ),
        ],
      ],
    );
  }
}
