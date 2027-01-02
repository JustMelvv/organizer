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
    final goalsAsync = ref.watch(goalsProvider);
    final goals = goalsAsync.asData?.value ?? const <Goal>[];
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

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showSideInspector =
                isDesktop && AppSpacing.canShowSideInspector(constraints.maxWidth);

            final mainColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ScreenHeader(
                  title: 'Цели и ревью',
                  subtitle:
                      isCompact || goals.isEmpty || mode != GoalScreenMode.goals
                      ? null
                      : 'Активных: $activeCount · Достигнуто: $achievedCount',
                  trailing: mode == GoalScreenMode.goals && goals.isNotEmpty
                      ? AppButton(
                          label: isCompact ? 'Цель' : 'Новая цель',
                          icon: Icons.add_rounded,
                          variant: AppButtonVariant.primary,
                          size: AppButtonSize.sm,
                          onPressed: () => showGoalEditorDialog(context),
                        )
                      : null,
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
                  child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        modeSwitcher,
                        if (mode == GoalScreenMode.goals && goals.isNotEmpty) ...<Widget>[
                          AppFilterMenuButton<GoalHorizon?>(
                            label: selectedHorizon == null
                                ? 'Все сроки'
                                : selectedHorizon.label,
                            active: selectedHorizon != null,
                            tooltip: 'Срок цели',
                            items: <({
                              GoalHorizon? value,
                              String label,
                              Color? dotColor,
                              bool selected
                            })>[
                              (
                                value: null,
                                label: 'Все сроки',
                                dotColor: null,
                                selected: selectedHorizon == null,
                              ),
                              for (final h in GoalHorizon.values)
                                (
                                  value: h,
                                  label: h.label,
                                  dotColor: null,
                                  selected: selectedHorizon == h,
                                ),
                            ],
                            onSelected: (h) => ref
                                .read(
                                  selectedGoalHorizonFilterProvider.notifier,
                                )
                                .select(h),
                          ),
                          if (areas.isNotEmpty) ...<Widget>[
                            AppFilterMenuButton<String?>(
                              label: selectedAreaId == null
                                  ? 'Все сферы'
                                  : (areaById[selectedAreaId]?.name ?? 'Сфера'),
                              dotColor: selectedAreaId != null
                                  ? c.dotColor(
                                      areaById[selectedAreaId]?.colorToken,
                                    )
                                  : null,
                              active: selectedAreaId != null,
                              tooltip: 'Сфера',
                              items: <({
                                String? value,
                                String label,
                                Color? dotColor,
                                bool selected
                              })>[
                                (
                                  value: null,
                                  label: 'Все сферы',
                                  dotColor: null,
                                  selected: selectedAreaId == null,
                                ),
                                for (final a in areas)
                                  (
                                    value: a.id,
                                    label: a.name,
                                    dotColor: c.dotColor(a.colorToken),
                                    selected: selectedAreaId == a.id,
                                  ),
                              ],
                              onSelected: (id) => ref
                                  .read(selectedGoalAreaFilterProvider.notifier)
                                  .select(id),
                            ),
                          ],
                          AppChoiceChip(
                            label: showClosed ? 'С закрытыми' : 'Показать закрытые',
                            selected: showClosed,
                            onTap: () => ref
                                .read(showClosedGoalsProvider.notifier)
                                .toggle(),
                          ),
                        ],
                      ],
                  ),
                ),
                if (mode == GoalScreenMode.goals) ...<Widget>[
                  Expanded(
                    child: goalsAsync.hasError && !goalsAsync.hasValue
                        ? EmptyState(
                            icon: Icons.error_outline_rounded,
                            title: 'Не удалось загрузить цели',
                            description: 'Попробуйте обновить список целей.',
                            action: AppButton(
                              label: 'Повторить',
                              onPressed: () => ref.invalidate(goalsProvider),
                            ),
                          )
                        : goalsAsync.isLoading && !goalsAsync.hasValue
                        ? const Center(child: CircularProgressIndicator())
                        : filteredGoals.isEmpty
                        ? (goals.isEmpty
                              ? EmptyState(
                                  icon: Icons.flag_outlined,
                                  title: 'Нет целей',
                                  description: 'Укажите, чего хотите достичь. Срок можно добавить позже.',
                                  action: AppButton(
                                    label: 'Создать первую цель',
                                    icon: Icons.add_rounded,
                                    variant: AppButtonVariant.primary,
                                    onPressed: () =>
                                        showGoalEditorDialog(context),
                                  ),
                                )
                              : EmptyState(
                                  icon: Icons.filter_list_off_rounded,
                                  title:
                                      selectedAreaId == null &&
                                          selectedHorizon == null
                                      ? 'Все цели закрыты'
                                      : 'Нет целей по выбранным фильтрам',
                                  description:
                                      selectedAreaId == null &&
                                          selectedHorizon == null
                                      ? 'Здесь можно посмотреть закрытые цели.'
                                      : 'Измените срок или сферу.',
                                  action: AppButton(
                                    label:
                                        selectedAreaId == null &&
                                            selectedHorizon == null
                                        ? 'Показать все цели'
                                        : 'Сбросить фильтры',
                                    onPressed: () {
                                      ref
                                          .read(
                                            selectedGoalHorizonFilterProvider
                                                .notifier,
                                          )
                                          .select(null);
                                      ref
                                          .read(
                                            selectedGoalAreaFilterProvider
                                                .notifier,
                                          )
                                          .select(null);
                                      if (!showClosed &&
                                          goals.every(
                                            (g) =>
                                                GoalStatus.fromValue(g.status)
                                                    .isClosed,
                                          )) {
                                        ref
                                            .read(
                                              showClosedGoalsProvider.notifier,
                                            )
                                            .toggle();
                                      }
                                    },
                                  ),
                                ))
                        : ListView.separated(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.pagePadding(isDesktop),
                              vertical: AppSpacing.lg,
                            ),
                            itemCount: filteredGoals.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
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
                              final area = goal.areaId != null
                                  ? areaById[goal.areaId]
                                  : null;
                              return _GoalCard(
                                goal: goal,
                                summary: summary,
                                area: area,
                                today: today,
                                selected: showSideInspector &&
                                    selectedGoalId == goal.id,
                                onTap: () {
                                  if (showSideInspector) {
                                    ref
                                        .read(selectedGoalIdProvider.notifier)
                                        .select(goal.id);
                                  } else {
                                    showGoalDetailBottomSheet(
                                      context,
                                      goalId: goal.id,
                                    );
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

            return Row(
              children: <Widget>[
                Expanded(child: mainColumn),
                if (showSideInspector &&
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
            );
          },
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
    final hasArea = area != null;
    final goalColor = hasArea ? c.dotColor(area!.colorToken) : c.accentPrimary;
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

    final showOverdueDanger =
        status == GoalStatus.active && summary.isOverdue;

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      borderColor: selected
          ? c.borderStrong
          : (showOverdueDanger
              ? c.semanticDanger.withValues(alpha: 0.45)
              : c.borderSubtle),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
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
                : (showOverdueDanger ? c.semanticDanger : goalColor),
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
                  color: showOverdueDanger ? c.semanticDanger : c.textMuted,
                ),
              ),
              if (summary.paceStatus != GoalPaceStatus.none &&
                  summary.paceLabel.isNotEmpty &&
                  !status.isClosed)
                GoalPaceBadge(
                  status: summary.paceStatus,
                  label: summary.paceLabel,
                  compact: true,
                ),
              if (summary.breakdownLabel.isNotEmpty &&
                  status != GoalStatus.achieved &&
                  (summary.usedAutoCalculation ||
                      goal.targetValue != 100 ||
                      (goal.unit ?? '').trim().isNotEmpty))
                Text(summary.breakdownLabel, style: AppTypography.meta(c)),
              if (area != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ColorDot(token: area!.colorToken, size: 6),
                    const SizedBox(width: 5),
                    Flexible(child: Text(
                      area!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta(c).copyWith(
                        color: c.textSecondary,
                      ),
                    )),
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
