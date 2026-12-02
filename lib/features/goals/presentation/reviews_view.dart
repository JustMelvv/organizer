import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../habits/presentation/habits_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/goal_engine.dart';
import '../domain/goal_models.dart';
import 'goals_providers.dart';
import 'widgets/goal_detail_panel.dart';
import 'widgets/goal_progress_widgets.dart';

/// Weekly and Monthly structured review view inside «Цели и ревью».
class ReviewsView extends ConsumerStatefulWidget {
  const ReviewsView({super.key});

  @override
  ConsumerState<ReviewsView> createState() => _ReviewsViewState();
}

class _ReviewsViewState extends ConsumerState<ReviewsView> {
  final _winsCtrl = TextEditingController();
  final _challengesCtrl = TextEditingController();
  final _lessonsCtrl = TextEditingController();
  final _focusCtrl = TextEditingController();

  String? _loadedReviewKey;
  int? _rating;
  bool _saving = false;

  @override
  void dispose() {
    _winsCtrl.dispose();
    _challengesCtrl.dispose();
    _lessonsCtrl.dispose();
    _focusCtrl.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(String key, Review? existing) {
    if (_loadedReviewKey == key) return;
    _loadedReviewKey = key;
    _winsCtrl.text = existing?.winsMd ?? '';
    _challengesCtrl.text = existing?.challengesMd ?? '';
    _lessonsCtrl.text = existing?.lessonsMd ?? '';
    _focusCtrl.text = existing?.nextFocusMd ?? '';
    _rating = existing?.rating;
  }

  Future<void> _saveReview({
    required ReviewType type,
    required String periodKey,
    required LocalDate start,
    required LocalDate end,
    required ReviewStatus status,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(goalRepositoryProvider).upsertReview(
            type: type,
            periodKey: periodKey,
            periodStart: start,
            periodEnd: end,
            winsMd: _winsCtrl.text,
            challengesMd: _challengesCtrl.text,
            lessonsMd: _lessonsCtrl.text,
            nextFocusMd: _focusCtrl.text,
            rating: _rating,
            includeRating: true,
            status: status,
          );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                status == ReviewStatus.completed
                    ? 'Обзор завершён и сохранён'
                    : 'Черновик обзора сохранён',
              ),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;

    final type = ref.watch(selectedReviewTypeProvider);
    final anchor = ref.watch(selectedReviewAnchorProvider);
    final bounds = GoalPeriodHelper.reviewBounds(type, anchor);
    final reviewId = '${type.value}:${bounds.periodKey}';

    final reviews = ref.watch(reviewsProvider).asData?.value ?? const <Review>[];
    final existing = reviews.cast<Review?>().firstWhere(
          (r) => r?.id == reviewId,
          orElse: () => null,
        );
    _syncControllersIfNeeded(
      '$reviewId:${existing?.updatedAt ?? 0}',
      existing,
    );

    final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final habitLogs = ref.watch(habitLogsMapProvider);
    final healthLogs = ref.watch(healthLogsMapProvider);
    final goals = ref.watch(goalsProvider).asData?.value ?? const <Goal>[];
    final links =
        ref.watch(entityLinksProvider).asData?.value ?? const <EntityLink>[];

    final today = LocalDate.today();
    final reviewEvalDate = today < bounds.end ? today : bounds.end;

    final metrics = GoalEngine.computeReviewMetrics(
      periodStart: bounds.start,
      periodEnd: bounds.end,
      tasks: tasks,
      habits: habits,
      habitLogsByHabit: habitLogs,
      healthLogsByDate: healthLogs,
      goals: goals,
    );

    final activeGoals = goals
        .where(
          (g) =>
              g.deletedAt == null &&
              GoalStatus.fromValue(g.status) == GoalStatus.active,
        )
        .toList();

    final status = ReviewStatus.fromValue(existing?.status);

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(isDesktop),
        vertical: AppSpacing.lg,
      ),
      children: <Widget>[
        // Review type + period selector bar
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: <Widget>[
            AppSegmentedControl<ReviewType>(
              items: const <({ReviewType value, String label})>[
                (value: ReviewType.weekly, label: 'Неделя'),
                (value: ReviewType.monthly, label: 'Месяц'),
              ],
              selected: type,
              onChanged: (t) {
                ref.read(selectedReviewTypeProvider.notifier).setType(t);
                _loadedReviewKey = null;
              },
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Предыдущий период',
                  onPressed: () {
                    ref.read(selectedReviewAnchorProvider.notifier).shift(type, -1);
                    _loadedReviewKey = null;
                  },
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      GoalPeriodHelper.formatPeriodKeyRussian(bounds.periodKey),
                      style: AppTypography.sectionTitle(c).copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      '${bounds.start.formatShortRussian()} – ${bounds.end.formatShortRussian()}',
                      style: AppTypography.meta(c).copyWith(fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                AppIconButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Следующий период',
                  onPressed: () {
                    ref.read(selectedReviewAnchorProvider.notifier).shift(type, 1);
                    _loadedReviewKey = null;
                  },
                ),
                const SizedBox(width: 6),
                AppButton(
                  label: 'Текущий',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.ghost,
                  onPressed: () {
                    ref.read(selectedReviewAnchorProvider.notifier).resetToToday();
                    _loadedReviewKey = null;
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Auto-aggregated period snapshot
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 680 ? 4 : 2;
            final cardWidth =
                (constraints.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _MetricCard(
                  width: cardWidth,
                  label: 'Закрыто задач',
                  value: '${metrics.tasksCompletedCount}',
                  sub: 'за период',
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Привычки',
                  value: '${metrics.habitPercent}%',
                  sub: '${metrics.habitCompletedDays}/${metrics.habitDueDays} отм.',
                  valueColor: metrics.habitPercent >= 75
                      ? c.semanticSuccess
                      : null,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Сон и энергия',
                  value: metrics.avgSleepHours != null
                      ? '${metrics.avgSleepHours!.toStringAsFixed(1)} ч'
                      : '—',
                  sub: metrics.avgEnergy != null
                      ? 'энергия ${metrics.avgEnergy!.toStringAsFixed(1)}/5 · трен. ${metrics.workoutsCount}'
                      : 'тренировок: ${metrics.workoutsCount}',
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Цели',
                  value: '${metrics.achievedGoalsCount}',
                  sub: 'закрыто · активных ${metrics.activeGoalsCount}',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        if (activeGoals.isNotEmpty) ...<Widget>[
          AppSurface(
            level: AppSurfaceLevel.surface2,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Активные цели (${activeGoals.length})',
                        style: AppTypography.sectionTitle(c),
                      ),
                    ),
                    AppButton(
                      label: 'Все цели',
                      size: AppButtonSize.sm,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => ref
                          .read(goalScreenModeProvider.notifier)
                          .setMode(GoalScreenMode.goals),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < activeGoals.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  Builder(
                    builder: (ctx) {
                      final goal = activeGoals[i];
                      final summary = GoalEngine.evaluateGoal(
                        goal: goal,
                        links: links,
                        projects: projects,
                        tasks: tasks,
                        habits: habits,
                        habitLogsByHabit: habitLogs,
                        today: reviewEvalDate,
                      );
                      final area =
                          goal.areaId != null ? areaById[goal.areaId] : null;
                      final goalColor = area != null
                          ? c.dotColor(area.colorToken)
                          : c.accentPrimary;
                      final range = GoalPeriodHelper.formatGoalRangeRussian(
                        start: summary.startDate,
                        end: summary.targetDate,
                        today: reviewEvalDate,
                      );

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ref
                              .read(goalScreenModeProvider.notifier)
                              .setMode(GoalScreenMode.goals);
                          if (isDesktop) {
                            ref
                                .read(selectedGoalIdProvider.notifier)
                                .select(goal.id);
                          } else {
                            showGoalDetailBottomSheet(context, goalId: goal.id);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSurface1,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.borderSubtle, width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  if (area != null) ...<Widget>[
                                    ColorDot(color: goalColor, size: 7),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: Text(
                                      goal.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyDesktop(c)
                                          .copyWith(fontSize: 13),
                                    ),
                                  ),
                                  if (summary.paceStatus !=
                                          GoalPaceStatus.none &&
                                      summary.paceLabel.isNotEmpty) ...<Widget>[
                                    const SizedBox(width: 8),
                                    GoalPaceBadge(
                                      status: summary.paceStatus,
                                      label: summary.paceLabel,
                                      compact: true,
                                    ),
                                  ],
                                  const SizedBox(width: 8),
                                  Text(
                                    '${summary.percent}%',
                                    style: AppTypography.tabular(
                                      AppTypography.meta(c).copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              GoalPaceProgressBar(
                                progress: summary.progress,
                                expectedProgress: summary.expectedProgress,
                                color: summary.isOverdue
                                    ? c.semanticDanger
                                    : goalColor,
                                height: 3,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                summary.breakdownLabel.isEmpty
                                    ? range
                                    : '$range · ${summary.breakdownLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 11,
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        // Structured reflection form
        AppSurface(
          level: AppSurfaceLevel.surface2,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      type.label,
                      style: AppTypography.sectionTitle(c).copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: status == ReviewStatus.completed
                          ? c.semanticSuccess.withValues(alpha: 0.14)
                          : c.bgSurface3,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: status == ReviewStatus.completed
                            ? c.semanticSuccess.withValues(alpha: 0.45)
                            : c.borderSubtle,
                      ),
                    ),
                    child: Text(
                      status.label,
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 11,
                        color: status == ReviewStatus.completed
                            ? c.semanticSuccess
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppInput(
                controller: _winsCtrl,
                labelText: 'Главные победы и результаты',
                hintText: 'Что получилось лучше всего за этот период?',
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              AppInput(
                controller: _challengesCtrl,
                labelText: 'Трудности и потери фокуса',
                hintText: 'Что мешало, где просели привычки или энергия?',
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              AppInput(
                controller: _lessonsCtrl,
                labelText: 'Выводы и корректировки',
                hintText: 'Что изменить в системе или расписании?',
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              AppInput(
                controller: _focusCtrl,
                labelText: 'Ключевой фокус следующего периода',
                hintText: '1–3 приоритета на следующую неделю / месяц',
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              Text('Оценка периода (1–5)', style: AppTypography.meta(c)),
              const SizedBox(height: 8),
              RatingSquarePicker(
                value: _rating,
                onSelect: (score) => setState(() {
                  _rating = _rating == score ? null : score;
                }),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: <Widget>[
                  AppButton(
                    label: 'Сохранить черновик',
                    variant: AppButtonVariant.secondary,
                    onPressed: _saving
                        ? null
                        : () => _saveReview(
                              type: type,
                              periodKey: bounds.periodKey,
                              start: bounds.start,
                              end: bounds.end,
                              status: ReviewStatus.draft,
                            ),
                  ),
                  AppButton(
                    label: 'Завершить обзор',
                    variant: AppButtonVariant.primary,
                    icon: Icons.check_rounded,
                    onPressed: _saving
                        ? null
                        : () => _saveReview(
                              type: type,
                              periodKey: bounds.periodKey,
                              start: bounds.start,
                              end: bounds.end,
                              status: ReviewStatus.completed,
                            ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (reviews.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          Text('История обзоров', style: AppTypography.sectionTitle(c)),
          const SizedBox(height: 8),
          for (final rev in reviews.take(10))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppSurface(
                level: AppSurfaceLevel.surface1,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                onTap: () {
                  final parsedType = ReviewType.fromValue(rev.reviewType);
                  final start = LocalDate.tryParse(rev.periodStart);
                  ref
                      .read(selectedReviewTypeProvider.notifier)
                      .setType(parsedType);
                  if (start != null) {
                    ref
                        .read(selectedReviewAnchorProvider.notifier)
                        .setAnchor(start);
                  }
                  _loadedReviewKey = null;
                },
                child: Row(
                  children: <Widget>[
                    Icon(
                      rev.status == ReviewStatus.completed.value
                          ? Icons.check_circle_outline_rounded
                          : Icons.edit_note_rounded,
                      size: 16,
                      color: rev.status == ReviewStatus.completed.value
                          ? c.semanticSuccess
                          : c.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            GoalPeriodHelper.formatPeriodKeyRussian(
                              rev.periodKey,
                            ),
                            style: AppTypography.bodyDesktop(c),
                          ),
                          if (rev.nextFocusMd.trim().isNotEmpty)
                            Text(
                              rev.nextFocusMd.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.meta(c).copyWith(
                                color: c.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (rev.rating != null)
                      Text(
                        '${rev.rating}/5',
                        style: AppTypography.meta(c),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final String sub;
  final Color? valueColor;

  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.sub,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AppMetricCard(
        label: label,
        value: value,
        sub: sub,
        valueColor: valueColor,
      ),
    );
  }
}
