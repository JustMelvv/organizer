import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../habits/presentation/habits_providers.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/goal_engine.dart';
import '../domain/goal_models.dart';
import 'goals_providers.dart';
import 'reviews_view.dart';
import 'widgets/goal_detail_panel.dart';
import 'widgets/goal_editor_dialog.dart';
import 'widgets/goal_progress_widgets.dart';

/// Main screen for Life OS module «Цели и ревью».
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final today = LocalDate.today();

    final mode = ref.watch(goalScreenModeProvider);
    final goals = ref.watch(goalsProvider).asData?.value ?? const <Goal>[];
    final links =
        ref.watch(entityLinksProvider).asData?.value ?? const <EntityLink>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final habitLogs = ref.watch(habitLogsMapProvider);

    final selectedAreaId = ref.watch(selectedGoalAreaFilterProvider);
    final selectedHorizon = ref.watch(selectedGoalHorizonFilterProvider);
    final showClosed = ref.watch(showClosedGoalsProvider);
    final selectedGoalId = ref.watch(selectedGoalIdProvider);

    final areaById = <String, Area>{for (final a in areas) a.id: a};

    final filteredGoals = goals.where((g) {
      if (selectedAreaId != null && g.areaId != selectedAreaId) return false;
      if (selectedHorizon != null &&
          GoalHorizon.fromValue(g.horizon) != selectedHorizon) {
        return false;
      }
      final st = GoalStatus.fromValue(g.status);
      if (!showClosed && st.isClosed) return false;
      return true;
    }).toList();

    final activeCount = goals
        .where((g) => GoalStatus.fromValue(g.status) == GoalStatus.active)
        .length;
    final achievedCount = goals
        .where((g) => GoalStatus.fromValue(g.status) == GoalStatus.achieved)
        .length;

    final modeSwitcher = AppSegmentedControl<GoalScreenMode>(
      items: <({GoalScreenMode value, String label})>[
        for (final m in GoalScreenMode.values) (value: m, label: m.label),
      ],
      selected: mode,
      onChanged: (m) => ref.read(goalScreenModeProvider.notifier).setMode(m),
    );

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScreenHeader(
          title: 'Цели и ревью',
          subtitle: isCompact
              ? null
              : 'Активных: $activeCount · Достигнуто: $achievedCount',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              modeSwitcher,
              if (mode == GoalScreenMode.goals) ...<Widget>[
                const SizedBox(width: 8),
                AppButton(
                  label: isCompact ? 'Цель' : 'Новая цель',
                  icon: Icons.add_rounded,
                  variant: AppButtonVariant.primary,
                  size: isCompact ? AppButtonSize.sm : AppButtonSize.md,
                  onPressed: () => showGoalEditorDialog(context),
                ),
              ],
            ],
          ),
        ),
        if (mode == GoalScreenMode.goals) ...<Widget>[
          // Filter strip
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.pagePadding(isDesktop),
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: c.bgCanvas,
              border: Border(
                bottom: BorderSide(color: c.borderSubtle, width: 1),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _FilterPill(
                    label: 'Все сроки',
                    selected: selectedHorizon == null,
                    onTap: () => ref
                        .read(selectedGoalHorizonFilterProvider.notifier)
                        .select(null),
                  ),
                  const SizedBox(width: 6),
                  for (final h in GoalHorizon.values) ...<Widget>[
                    _FilterPill(
                      label: h.label,
                      selected: selectedHorizon == h,
                      onTap: () => ref
                          .read(selectedGoalHorizonFilterProvider.notifier)
                          .select(selectedHorizon == h ? null : h),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (areas.isNotEmpty) ...<Widget>[
                    Container(
                      width: 1,
                      height: 18,
                      color: c.borderSubtle,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    for (final a in areas) ...<Widget>[
                      _FilterPill(
                        label: a.name,
                        dotColor: c.dotColor(a.colorToken),
                        selected: selectedAreaId == a.id,
                        onTap: () => ref
                            .read(selectedGoalAreaFilterProvider.notifier)
                            .select(selectedAreaId == a.id ? null : a.id),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                  Container(
                    width: 1,
                    height: 18,
                    color: c.borderSubtle,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  _FilterPill(
                    label: showClosed ? 'Скрыть закрытые' : 'Показать закрытые',
                    selected: showClosed,
                    onTap: () =>
                        ref.read(showClosedGoalsProvider.notifier).toggle(),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: filteredGoals.isEmpty
                ? EmptyState(
                    icon: Icons.flag_outlined,
                    title: 'Нет целей',
                    description:
                        'Создайте цель со сроком или бессрочную цель и свяжите её с проектами, задачами или привычками.',
                    action: AppButton(
                      label: 'Создать первую цель',
                      icon: Icons.add_rounded,
                      variant: AppButtonVariant.primary,
                      onPressed: () => showGoalEditorDialog(context),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.pagePadding(isDesktop),
                      vertical: AppSpacing.lg,
                    ),
                    itemCount: filteredGoals.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final goal = filteredGoals[i];
                      final summary = GoalEngine.evaluateGoal(
                        goal: goal,
                        links: links,
                        projects: projects,
                        tasks: tasks,
                        habits: habits,
                        habitLogsByHabit: habitLogs,
                        today: today,
                      );
                      final area =
                          goal.areaId != null ? areaById[goal.areaId] : null;
                      return _GoalCard(
                        goal: goal,
                        summary: summary,
                        area: area,
                        today: today,
                        selected: isDesktop && selectedGoalId == goal.id,
                        onTap: () {
                          if (isDesktop) {
                            ref
                                .read(selectedGoalIdProvider.notifier)
                                .select(goal.id);
                          } else {
                            showGoalDetailBottomSheet(context, goalId: goal.id);
                          }
                        },
                      );
                    },
                  ),
          ),
        ] else
          const Expanded(child: ReviewsView()),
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
                mode == GoalScreenMode.goals &&
                selectedGoalId != null &&
                goals.any((g) => g.id == selectedGoalId))
              SizedBox(
                width: AppSpacing.detailPanelWidth,
                child: GoalDetailPanel(
                  goalId: selectedGoalId,
                  onClose: () =>
                      ref.read(selectedGoalIdProvider.notifier).select(null),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final Goal goal;
  final GoalProgressSummary summary;
  final Area? area;
  final LocalDate today;
  final bool selected;
  final VoidCallback onTap;

  const _GoalCard({
    required this.goal,
    required this.summary,
    required this.area,
    required this.today,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final goalColor = c.dotColor(goal.colorToken);
    final status = GoalStatus.fromValue(goal.status);

    final rangeText = GoalPeriodHelper.formatGoalRangeRussian(
      start: summary.startDate,
      end: summary.targetDate,
      today: today,
    );
    final remainingText = GoalPeriodHelper.formatRemainingLabel(
      start: summary.startDate,
      end: summary.targetDate,
      today: today,
      isClosed: status.isClosed,
    );
    final dateMeta = summary.targetDate == null || remainingText.isEmpty
        ? rangeText
        : '$rangeText · $remainingText';

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      borderColor: selected
          ? c.borderStrong
          : (summary.isOverdue
              ? c.semanticDanger.withValues(alpha: 0.45)
              : c.borderSubtle),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              ColorDot(color: goalColor, size: 8),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  goal.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyDesktop(c).copyWith(
                    fontWeight: FontWeight.w500,
                    color: status.isClosed ? c.textSecondary : c.textPrimary,
                  ),
                ),
              ),
              if (summary.paceStatus != GoalPaceStatus.none &&
                  summary.paceLabel.isNotEmpty) ...<Widget>[
                const SizedBox(width: 8),
                GoalPaceBadge(
                  status: summary.paceStatus,
                  label: summary.paceLabel,
                  compact: true,
                ),
              ],
              const SizedBox(width: 10),
              Text(
                '${summary.percent}%',
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: (status == GoalStatus.achieved ||
                            summary.isReadyToComplete)
                        ? c.semanticSuccess
                        : c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GoalPaceProgressBar(
            progress: summary.progress,
            expectedProgress: summary.expectedProgress,
            color: (status == GoalStatus.achieved || summary.isReadyToComplete)
                ? c.semanticSuccess
                : (summary.isOverdue ? c.semanticDanger : goalColor),
            height: 4,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                dateMeta,
                style: AppTypography.meta(c).copyWith(
                  color: summary.isOverdue ? c.semanticDanger : c.textMuted,
                ),
              ),
              if (summary.breakdownLabel.isNotEmpty)
                Text(
                  summary.breakdownLabel,
                  style: AppTypography.meta(c),
                ),
              if (area != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ColorDot(token: area!.colorToken, size: 6),
                    const SizedBox(width: 5),
                    Text(
                      area!.name,
                      style: AppTypography.meta(c).copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              if (status != GoalStatus.active)
                Text(
                  status.label,
                  style: AppTypography.meta(c).copyWith(
                    color: status == GoalStatus.achieved
                        ? c.semanticSuccess
                        : c.semanticWarning,
                  ),
                ),
              if (summary.totalLinksCount > 0)
                Text(
                  'Связей: ${summary.totalLinksCount}',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return AppChoiceChip(
      label: label,
      dotColor: dotColor,
      selected: selected,
      onTap: onTap,
    );
  }
}
