import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/sync/sync_providers.dart';
import '../../../tasks/presentation/tasks_providers.dart';
import '../../../tasks/presentation/widgets/project_area_dialogs.dart';
import '../../domain/habit_analytics.dart';
import '../../domain/habit_engine.dart';
import '../../domain/habit_models.dart';
import '../habits_providers.dart';
import '../widgets/habit_editor_sheet.dart';
import 'habit_heatmap_widget.dart';
import 'habit_trend_chart.dart';
import 'weekly_habit_heatmap.dart';

/// Opens [HabitDetailPanel] inside a bottom sheet on narrow viewports (< 840px).
Future<void> showHabitDetailBottomSheet(
  BuildContext context, {
  required String habitId,
}) {
  final c = context.colors;
  var popped = false;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: c.bgSurface1,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => HabitDetailPanel(
        habitId: habitId,
        scrollController: controller,
        onClose: () {
          if (popped) return;
          popped = true;
          safePopModalRoute<void>(ctx);
        },
      ),
    ),
  );
}

/// Habit details & analytics panel: streaks, 7/30/90d adherence, individual Heatmap,
/// 12-week trend chart, plus Edit and Archive actions.
class HabitDetailPanel extends ConsumerStatefulWidget {
  final String habitId;
  final VoidCallback onClose;
  final ScrollController? scrollController;

  const HabitDetailPanel({
    super.key,
    required this.habitId,
    required this.onClose,
    this.scrollController,
  });

  @override
  ConsumerState<HabitDetailPanel> createState() => _HabitDetailPanelState();
}

class _HabitDetailPanelState extends ConsumerState<HabitDetailPanel> {
  bool _autoClosed = false;
  bool _trendExpanded = false;

  @override
  void didUpdateWidget(covariant HabitDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.habitId != widget.habitId) {
      _autoClosed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final habit = habits.where((h) => h.id == widget.habitId).firstOrNull;

    if (habit == null) {
      if (!_autoClosed) {
        _autoClosed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onClose();
        });
      }
      return const SizedBox.shrink();
    }

    final logsByHabit = ref.watch(habitLogsMapProvider);
    final logs = logsByHabit[habit.id] ?? const <LocalDate, HabitLog>{};
    final today = LocalDate.today();
    final atRiskHour =
        ref.watch(appSettingsProvider).asData?.value?.habitAtRiskHour ?? 19;

    final summary = HabitAnalyticsEngine.summarizeHabit(
      habit: habit,
      logsByDate: logs,
      today: today,
      defaultAtRiskHour: atRiskHour,
    );

    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final area = habit.areaId != null
        ? areas.where((a) => a.id == habit.areaId).firstOrNull
        : null;
    final habitColor =
        area != null ? c.dotColor(area.colorToken) : c.accentPrimary;
    final hasArea = area != null;
    final type = HabitType.fromValue(habit.habitType);
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    final tod = HabitTimeOfDay.fromValue(habit.timeOfDay);
    final medCourse = HabitEngine.medicationCourseInfo(habit, today);
    final String subtitleBase;
    if (type == HabitType.medication && medCourse != null) {
      final coursePart = medCourse.totalDays != null
          ? '${medCourse.start.formatShortRussian()} – ${medCourse.end!.formatShortRussian()} (${medCourse.totalDays} дн.)'
          : '';
      subtitleBase = [type.label, if (coursePart.isNotEmpty) coursePart].join(' · ');
    } else if (type == HabitType.anti && (habit.targetPerWeek ?? 0) > 0) {
      subtitleBase = '${type.label} · до ${habit.targetPerWeek}/нед';
    } else {
      subtitleBase = '${type.label} · ${schedule.label}';
    }
    final subtitleText = tod == HabitTimeOfDay.anytime
        ? subtitleBase : '$subtitleBase · ${tod.label}';

    return Container(
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(left: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
            child: Row(
              children: <Widget>[
                if (hasArea) ...<Widget>[
                  ColorDot(color: habitColor, size: 9),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        habit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        subtitleText,
                        style: AppTypography.meta(c).copyWith(fontSize: 11),
                      ),
                      if (habit.description?.trim().isNotEmpty ?? false)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            habit.description!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: c.textSecondary,
                  ),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Divider(color: c.borderSubtle, height: 1),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                // Metric cards grid
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricTile(
                        label: 'Текущая серия',
                        value: summary.evaluation.streakLabel,
                        accent: habitColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'Рекордная серия',
                        value:
                            '${summary.evaluation.bestStreak} ${summary.evaluation.streakUnitLabel}',
                        accent: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricTile(
                        label: '7 дней',
                        value: '${summary.rate7d.percent}%',
                        sub: '${summary.rate7d.completed}/${summary.rate7d.due}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: '30 дней',
                        value: '${summary.rate30d.percent}%',
                        sub:
                            '${summary.rate30d.completed}/${summary.rate30d.due}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: '90 дней',
                        value: '${summary.rate90d.percent}%',
                        sub:
                            '${summary.rate90d.completed}/${summary.rate90d.due}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (schedule == HabitScheduleType.timesPerWeek &&
                    type != HabitType.anti)
                  WeeklyHabitHeatmap(
                    title: 'Тепловая карта',
                    targetPerWeek: (habit.targetPerWeek ?? 3).clamp(1, 6),
                    initialMonths: 6,
                    cellsBuilder: (weeks) =>
                        HabitAnalyticsEngine.buildWeeklyHabitHeatmap(
                      habit: habit,
                      logsByDate: logs,
                      today: today,
                      weeks: weeks,
                    ),
                  )
                else
                  HabitHeatmapWidget(
                    title: 'Тепловая карта',
                    initialMonths: 6,
                    isIndividual: true,
                    quantUnit: habit.unit,
                    referenceToday: today,
                    cellsBuilder: (weeks) =>
                        HabitAnalyticsEngine.buildHabitHeatmap(
                      habit: habit,
                      logsByDate: logs,
                      today: today,
                      referenceToday: today,
                      weeks: weeks,
                    ),
                    monthCellsBuilder: (month) {
                      final weeks = month.endOfMonth.endOfWeek
                              .differenceInDays(month.startOfWeek) ~/
                          7 +
                          1;
                      return HabitAnalyticsEngine.buildHabitHeatmap(
                        habit: habit,
                        logsByDate: logs,
                        today: month.endOfMonth.endOfWeek,
                        referenceToday: today,
                        weeks: weeks,
                      );
                    },
                  ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  onTap: () => setState(() => _trendExpanded = !_trendExpanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Тренд за 12 недель',
                            style: AppTypography.meta(c).copyWith(
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                        Icon(
                          _trendExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: c.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_trendExpanded) ...<Widget>[
                  const SizedBox(height: 6),
                  HabitTrendChart(
                    points: summary.weeklyTrend12,
                    accentColor: habitColor,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppButton(
                        label: 'Редактировать',
                        expanded: true,
                        onPressed: () =>
                            showHabitEditorDialog(context, existing: habit),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: 'В архив',
                      variant: AppButtonVariant.secondary,
                      onPressed: () async {
                        final confirmed = await showConfirmDeleteDialog(
                          context,
                          title: 'Архивировать привычку «${habit.name}»?',
                          message:
                              'Привычка будет скрыта из активного трекера, но её история сохранится.',
                          confirmLabel: 'В архив',
                        );
                        if (!confirmed || !mounted) return;
                        await ref
                            .read(habitRepositoryProvider)
                            .archiveHabit(habit.id);
                        if (mounted) widget.onClose();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? accent;

  const _MetricTile({
    required this.label,
    required this.value,
    this.sub,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: c.bgSurface2,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              color: c.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (accent != null && accent != c.textPrimary) ...<Widget>[
                StreakFlameIcon(size: 15, color: accent),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  value,
                  style: AppTypography.tabular(
                    TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: accent ?? c.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              sub!,
              style: AppTypography.meta(c).copyWith(
                fontSize: 11,
                color: c.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
