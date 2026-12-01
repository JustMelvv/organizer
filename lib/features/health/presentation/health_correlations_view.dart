import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../habits/presentation/habits_providers.dart';
import '../domain/health_analytics.dart';
import 'health_providers.dart';
import 'widgets/health_correlation_chart.dart';

/// Health analytics & Habit-to-Health correlations view.
class HealthCorrelationsView extends ConsumerWidget {
  const HealthCorrelationsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final today = LocalDate.today();

    final rangeDays = ref.watch(healthRangeDaysProvider);
    final metricKind = ref.watch(selectedCorrelationMetricProvider);
    final healthLogs = ref.watch(healthLogsMapProvider);
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final habitLogs = ref.watch(habitLogsMapProvider);

    final summary = HealthAnalyticsEngine.summarizePeriod(
      logsByDate: healthLogs,
      today: today,
      days: rangeDays,
    );
    final report = HealthAnalyticsEngine.buildCorrelationReport(
      healthLogsByDate: healthLogs,
      habits: habits,
      habitLogsByHabit: habitLogs,
      today: today,
      days: rangeDays,
    );

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(isDesktop),
        vertical: AppSpacing.lg,
      ),
      children: <Widget>[
        // Window & metric selectors
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final days in const <int>[14, 30, 90]) ...<Widget>[
                  _SegmentPill(
                    label: '$days дн',
                    selected: rangeDays == days,
                    onTap: () =>
                        ref.read(healthRangeDaysProvider.notifier).select(days),
                  ),
                  if (days != 90) const SizedBox(width: 6),
                ],
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final kind in HealthMetricKind.values)
                  _SegmentPill(
                    label: kind.label,
                    selected: metricKind == kind,
                    onTap: () => ref
                        .read(selectedCorrelationMetricProvider.notifier)
                        .select(kind),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        // KPI cards
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 680 ? 4 : 2;
            final w = (constraints.maxWidth - (cols - 1) * 10) / cols;
            final delta = summary.weightDeltaKg;
            final deltaLabel = delta == null
                ? 'записей: ${summary.loggedDays}'
                : (delta == 0
                    ? 'без изменений'
                    : '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} кг за $rangeDays дн');

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _KpiCard(
                  width: w,
                  label: 'Средний сон',
                  value: summary.avgSleepHours != null
                      ? '${summary.avgSleepHours!.toStringAsFixed(1)} ч'
                      : '—',
                  sub: summary.avgSleepQuality != null
                      ? 'качество ${summary.avgSleepQuality!.toStringAsFixed(1)}/5'
                      : 'дней: ${summary.loggedDays}',
                ),
                _KpiCard(
                  width: w,
                  label: 'Энергия / Настр.',
                  value: summary.avgEnergy != null
                      ? summary.avgEnergy!.toStringAsFixed(1)
                      : '—',
                  sub: summary.avgMood != null
                      ? 'настроение ${summary.avgMood!.toStringAsFixed(1)}/5'
                      : 'шкала 1–5',
                ),
                _KpiCard(
                  width: w,
                  label: 'Вес',
                  value: summary.latestWeightKg != null
                      ? '${summary.latestWeightKg!.toStringAsFixed(1)} кг'
                      : '—',
                  sub: deltaLabel,
                ),
                _KpiCard(
                  width: w,
                  label: 'Тренировки',
                  value: '${summary.workoutsCount}',
                  sub: 'за $rangeDays дн',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        HealthCorrelationChart(
          points: report.points,
          metricKind: metricKind,
        ),
        const SizedBox(height: 16),
        // Sleep threshold & workout impact comparison
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCols = constraints.maxWidth >= 640;
            final w = twoCols
                ? (constraints.maxWidth - 10) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                SizedBox(
                  width: w,
                  child: _ComparisonCard(
                    title: 'Влияние сна на привычки',
                    leftLabel: 'Сон ≥ 7.5 ч',
                    leftRate: report.habitRateGoodSleep,
                    rightLabel: 'Сон < 7.5 ч',
                    rightRate: report.habitRateLowSleep,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _ComparisonCard(
                    title: 'Тренировки и дисциплина',
                    leftLabel: 'В дни тренировок',
                    leftRate: report.habitRateWorkoutDay,
                    rightLabel: 'В дни отдыха',
                    rightRate: report.habitRateRestDay,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Корреляция привычек с состоянием (r Пирсона)',
          style: AppTypography.sectionTitle(c),
        ),
        const SizedBox(height: 8),
        if (report.perHabit.isEmpty)
          AppSurface(
            level: AppSurfaceLevel.surface2,
            padding: const EdgeInsets.all(14),
            child: Text(
              'Добавьте привычки и отмечайте сон/энергию минимум 3 дня, чтобы увидеть корреляции.',
              style: AppTypography.meta(c),
            ),
          )
        else
          AppSurface(
            level: AppSurfaceLevel.surface2,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: Text('Привычка', style: AppTypography.meta(c)),
                      ),
                      Expanded(
                        child: Text(
                          'Сон',
                          textAlign: TextAlign.right,
                          style: AppTypography.meta(c),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Энергия',
                          textAlign: TextAlign.right,
                          style: AppTypography.meta(c),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Настр.',
                          textAlign: TextAlign.right,
                          style: AppTypography.meta(c),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(color: c.borderSubtle, height: 1),
                for (final item in report.perHabit)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: Row(
                            children: <Widget>[
                              ColorDot(token: item.habit.colorToken, size: 6),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.habit.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: _CorrValueText(value: item.sleepCorrelation),
                        ),
                        Expanded(
                          child: _CorrValueText(value: item.energyCorrelation),
                        ),
                        Expanded(
                          child: _CorrValueText(value: item.moodCorrelation),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppChoiceChip(
      label: label,
      selected: selected,
      onTap: onTap,
    );
  }
}

class _KpiCard extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final String sub;

  const _KpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AppMetricCard(
        label: label,
        value: value,
        sub: sub,
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  final String title;
  final String leftLabel;
  final double? leftRate;
  final String rightLabel;
  final double? rightRate;

  const _ComparisonCard({
    required this.title,
    required this.leftLabel,
    required this.leftRate,
    required this.rightLabel,
    required this.rightRate,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String fmt(double? r) => r == null ? '—' : '${(r * 100).round()}%';

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(leftLabel, style: AppTypography.meta(c)),
                    const SizedBox(height: 4),
                    Text(
                      fmt(leftRate),
                      style: AppTypography.tabular(
                        AppTypography.screenTitle(c).copyWith(
                          fontSize: 18,
                          color: c.semanticSuccess,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 34, color: c.borderSubtle),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(rightLabel, style: AppTypography.meta(c)),
                    const SizedBox(height: 4),
                    Text(
                      fmt(rightRate),
                      style: AppTypography.tabular(
                        AppTypography.screenTitle(c).copyWith(fontSize: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CorrValueText extends StatelessWidget {
  final double? value;

  const _CorrValueText({required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (value == null) {
      return Text(
        '—',
        textAlign: TextAlign.right,
        style: AppTypography.meta(c).copyWith(color: c.textMuted),
      );
    }
    final v = value!;
    final color = v >= 0.3
        ? c.semanticSuccess
        : (v <= -0.3 ? c.semanticDanger : c.textSecondary);
    final sign = v > 0 ? '+' : '';
    return Text(
      '$sign${v.toStringAsFixed(2)}',
      textAlign: TextAlign.right,
      style: AppTypography.meta(c).copyWith(color: color),
    );
  }
}
