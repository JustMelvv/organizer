import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../domain/habit_analytics.dart';
import 'habit_heatmap_widget.dart';
import 'habit_trend_chart.dart';

/// Global Habits Analytics view ("Статистика"): overall Heatmap, 7/30/90d summary,
/// 12-week adherence trend, Area breakdown, and habit regularity ranking.
class HabitsStatisticsView extends StatelessWidget {
  final List<Habit> habits;
  final Map<String, Map<LocalDate, HabitLog>> logsByHabit;
  final List<Area> areas;
  final LocalDate today;
  final int defaultAtRiskHour;
  final bool isDesktop;
  final ValueChanged<String> onSelectHabit;

  const HabitsStatisticsView({
    super.key,
    required this.habits,
    required this.logsByHabit,
    required this.areas,
    required this.today,
    required this.defaultAtRiskHour,
    required this.isDesktop,
    required this.onSelectHabit,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (habits.isEmpty) {
      return const EmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'Нет данных для статистики',
        description:
            'Создайте первую привычку в режиме «Трекер» и отмечайте выполнение.',
      );
    }

    final analytics = HabitAnalyticsEngine.computeGlobalAnalytics(
      habits: habits,
      logsByHabit: logsByHabit,
      areas: areas,
      today: today,
      defaultAtRiskHour: defaultAtRiskHour,
    );

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(isDesktop),
        vertical: AppSpacing.lg,
      ),
      children: <Widget>[
        // Primary hierarchy: Heatmap first, then summary KPI cards & trend
        HabitHeatmapWidget(
          title: 'Активность по дням',
          initialMonths: isDesktop ? 12 : 6,
          cellsBuilder: (weeks) => HabitAnalyticsEngine.buildGlobalHeatmap(
            habits: habits,
            logsByHabit: logsByHabit,
            today: today,
            weeks: weeks,
          ),
          monthCellsBuilder: (month) {
            final weeks =
                month.endOfMonth.endOfWeek.differenceInDays(month.startOfWeek) ~/ 7 + 1;
            return HabitAnalyticsEngine.buildGlobalHeatmap(
              habits: habits,
              logsByHabit: logsByHabit,
              today: month.endOfMonth.endOfWeek,
              weeks: weeks,
            );
          },
        ),
        const SizedBox(height: 16),
        // Summary metric cards in balanced rectangular grid
        LayoutBuilder(
          builder: (context, constraints) {
            final width =
                constraints.maxWidth /
                MediaQuery.textScalerOf(context).scale(1);
            final cols = width >= 820
                ? 5
                : width >= 500
                ? 3
                : width >= 306
                ? 2
                : 1;
            return BalancedCardGrid(
              columns: cols,
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _GlobalStatCard(
                  label: 'За 7 дней',
                  value: '${analytics.rate7d.percent}%',
                  sub:
                      '${analytics.rate7d.completed}/${analytics.rate7d.due}',
                  accent: c.accentPrimary,
                ),
                _GlobalStatCard(
                  label: 'За 30 дней',
                  value: '${analytics.rate30d.percent}%',
                  sub:
                      '${analytics.rate30d.completed}/${analytics.rate30d.due}',
                  accent: c.semanticSuccess,
                ),
                _GlobalStatCard(
                  label: 'За 90 дней',
                  value: '${analytics.rate90d.percent}%',
                  sub:
                      '${analytics.rate90d.completed}/${analytics.rate90d.due}',
                ),
                _GlobalStatCard(
                  label: 'Идеальные дни',
                  value: '${analytics.perfectDays90}',
                  sub: 'За 90 дней',
                ),
                _GlobalStatCard(
                  label: 'Идеальные недели',
                  value: '${analytics.perfectWeeks12}',
                  sub: 'За 12 недель',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        HabitTrendChart(
          points: analytics.weeklyTrend12,
          title: 'Динамика за 12 недель',
          accentColor: c.semanticSuccess,
        ),
        const SizedBox(height: 16),
        if (analytics.byArea.isNotEmpty) ...<Widget>[
          AppSurface(
            level: AppSurfaceLevel.surface2,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Стабильность по сферам жизни (30 дней)',
                  style: AppTypography.sectionTitle(c).copyWith(
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                for (final stat in analytics.byArea) ...<Widget>[
                  _AreaStabilityRow(stat: stat),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        AppSurface(
          level: AppSurfaceLevel.surface2,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Рейтинг регулярности привычек',
                style: AppTypography.sectionTitle(c).copyWith(
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (analytics.ranking.isNotEmpty) const _HabitRankingHeader(),
              for (final item in analytics.ranking)
                _HabitRankingRow(
                  item: item,
                  area: item.habit.areaId != null
                      ? areas.where((a) => a.id == item.habit.areaId).firstOrNull
                      : null,
                  onTap: () => onSelectHabit(item.habit.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlobalStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color? accent;

  const _GlobalStatCard({
    required this.label,
    required this.value,
    required this.sub,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return AppMetricCard(
      label: label,
      value: value,
      sub: sub,
      valueColor: accent,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}

class _AreaStabilityRow extends StatelessWidget {
  final AreaStabilityStat stat;

  const _AreaStabilityRow({required this.stat});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final barColor = stat.area != null
        ? c.dotColor(stat.area!.colorToken)
        : c.textSecondary;

    return Row(
      children: <Widget>[
        ColorDot(color: barColor, size: 7),
        const SizedBox(width: 8),
        SizedBox(
          width: 130,
          child: Text(
            stat.area?.name ?? 'Без сферы',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyDesktop(c).copyWith(fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: c.bgSurface3,
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: stat.rate30d.clamp(0.02, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: Text(
            '${stat.percent}%',
            textAlign: TextAlign.right,
            style: AppTypography.meta(c).copyWith(color: c.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _HabitRankingHeader extends StatelessWidget {
  const _HabitRankingHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final headerStyle = AppTypography.meta(c).copyWith(
      fontSize: 11,
      color: c.textMuted,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 17),
          Expanded(child: Text('Привычка', style: headerStyle)),
          const SizedBox(width: _HabitRankingRow._colGap),
          SizedBox(
            width: _HabitRankingRow._streakColWidth,
            child: Text('Серия', textAlign: TextAlign.right, style: headerStyle),
          ),
          const SizedBox(width: _HabitRankingRow._colGap),
          SizedBox(
            width: _HabitRankingRow._pct7ColWidth,
            child: Text('7 дн', textAlign: TextAlign.right, style: headerStyle),
          ),
          const SizedBox(width: _HabitRankingRow._colGap),
          SizedBox(
            width: _HabitRankingRow._pct30ColWidth,
            child: Text('30 дн', textAlign: TextAlign.right, style: headerStyle),
          ),
        ],
      ),
    );
  }
}

class _HabitRankingRow extends StatelessWidget {
  static const double _streakColWidth = 76.0;
  static const double _pct7ColWidth = 58.0;
  static const double _pct30ColWidth = 52.0;
  static const double _colGap = 10.0;

  final HabitRegularityRank item;
  final Area? area;
  final VoidCallback onTap;

  const _HabitRankingRow({
    required this.item,
    required this.onTap,
    this.area,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = area != null ? c.dotColor(area!.colorToken) : null;
    final pct30 = item.stats.rate30d.percent;
    final pct7 = item.stats.rate7d.percent;
    final streak = item.stats.evaluation.streakLabel;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 17,
              child: color != null
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: ColorDot(color: color, size: 7),
                    )
                  : null,
            ),
            Expanded(
              child: Text(
                item.habit.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyDesktop(c),
              ),
            ),
            const SizedBox(width: _colGap),
            SizedBox(
              width: _streakColWidth,
              child: Align(
                alignment: Alignment.centerRight,
                child: StreakBadge(label: streak, subtle: true),
              ),
            ),
            const SizedBox(width: _colGap),
            SizedBox(
              width: _pct7ColWidth,
              child: Text(
                '$pct7%',
                textAlign: TextAlign.right,
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ),
            const SizedBox(width: _colGap),
            SizedBox(
              width: _pct30ColWidth,
              child: Text(
                '$pct30%',
                textAlign: TextAlign.right,
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(
                    color: pct30 >= 75
                        ? c.semanticSuccess
                        : (pct30 >= 40 ? c.textPrimary : c.semanticWarning),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
