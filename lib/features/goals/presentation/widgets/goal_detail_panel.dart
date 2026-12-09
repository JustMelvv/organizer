import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../habits/presentation/habits_providers.dart';
import '../../../tasks/domain/task_models.dart';
import '../../../tasks/presentation/tasks_providers.dart';
import '../../../tasks/presentation/widgets/project_area_dialogs.dart';
import '../../domain/goal_engine.dart';
import '../../domain/goal_models.dart';
import '../goals_providers.dart';
import 'goal_editor_dialog.dart';
import 'goal_progress_widgets.dart';

/// Opens Goal detail & `entity_links` manager as a bottom sheet on Android.
Future<void> showGoalDetailBottomSheet(
  BuildContext context, {
  required String goalId,
}) {
  var popped = false;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, controller) => GoalDetailPanel(
        goalId: goalId,
        scrollController: controller,
        onClose: () {
          if (popped) return;
          popped = true;
          safePopModalRoute<void>(ctx);
        },
        isBottomSheet: true,
      ),
    ),
  );
}

/// Side/sheet panel showing goal progress, status controls, manual value
/// adjustment, and weighted linked Projects / Habits / Tasks via `entity_links`.
class GoalDetailPanel extends ConsumerStatefulWidget {
  final String goalId;
  final VoidCallback onClose;
  final ScrollController? scrollController;
  final bool isBottomSheet;

  const GoalDetailPanel({
    super.key,
    required this.goalId,
    required this.onClose,
    this.scrollController,
    this.isBottomSheet = false,
  });

  @override
  ConsumerState<GoalDetailPanel> createState() => _GoalDetailPanelState();
}

class _GoalDetailPanelState extends ConsumerState<GoalDetailPanel> {
  final _manualValController = TextEditingController();
  String? _loadedGoalId;
  bool _autoClosed = false;

  @override
  void didUpdateWidget(covariant GoalDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.goalId != widget.goalId) {
      _autoClosed = false;
    }
  }

  @override
  void dispose() {
    _manualValController.dispose();
    super.dispose();
  }

  Future<void> _showLinkEntityDialog(
    BuildContext context,
    Goal goal,
    List<EntityLink> existingLinks,
  ) async {
    final areas = ref.read(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.read(projectsProvider).asData?.value ?? const <Project>[];
    final habits = ref.read(habitsProvider).asData?.value ?? const <Habit>[];
    final tasks = ref.read(allTasksProvider).asData?.value ?? const <Task>[];

    final linkedKeys = <String>{
      for (final l in existingLinks) '${l.targetType}:${l.targetId}',
    };

    await showDialog<void>(
      context: context,
      builder: (ctx) => _LinkEntityDialog(
        goalId: goal.id,
        areas: areas,
        projects: projects,
        habits: habits,
        tasks: tasks.where((t) => t.deletedAt == null).toList(),
        alreadyLinkedKeys: linkedKeys,
      ),
    );
  }

  Future<void> _pickAndExtendDeadline(
    BuildContext context,
    Goal goal,
    LocalDate currentEnd,
    LocalDate today,
  ) async {
    final base = today > currentEnd ? today : currentEnd;
    final initial = base.addDays(14);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 10),
    );
    if (picked != null && mounted) {
      await ref
          .read(goalRepositoryProvider)
          .extendGoalDeadline(goal, LocalDate.fromDateTime(picked));
    }
  }

  Future<void> _showWeightDialog(
    BuildContext context,
    GoalLinkEvaluation eval,
    List<GoalLinkEvaluation> allEvaluations,
    String itemTitle,
  ) async {
    final otherWeightSum = allEvaluations
        .where((e) => e.link.id != eval.link.id)
        .fold<double>(0.0, (sum, e) => sum + e.weight);

    await showDialog<void>(
      context: context,
      builder: (ctx) => _LinkWeightDialog(
        itemTitle: itemTitle,
        initialWeight: eval.weight,
        otherWeightSum: otherWeightSum,
        onSave: (newWeight) async {
          await ref
              .read(goalRepositoryProvider)
              .updateEntityLinkWeight(eval.link.id, newWeight);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = LocalDate.today();

    final goals = ref.watch(goalsProvider).asData?.value ?? const <Goal>[];
    final goal = goals.cast<Goal?>().firstWhere(
          (g) => g?.id == widget.goalId,
          orElse: () => null,
        );

    if (goal == null) {
      if (!_autoClosed) {
        _autoClosed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onClose();
        });
      }
      return const SizedBox.shrink();
    }

    if (_loadedGoalId != goal.id) {
      _loadedGoalId = goal.id;
      _manualValController.text =
          goal.currentValue == goal.currentValue.roundToDouble()
              ? goal.currentValue.toInt().toString()
              : goal.currentValue.toStringAsFixed(1);
    }

    final links =
        ref.watch(entityLinksProvider).asData?.value ?? const <EntityLink>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final habitLogs = ref.watch(habitLogsMapProvider);

    final summary = GoalEngine.evaluateGoal(
      goal: goal,
      links: links,
      projects: projects,
      tasks: tasks,
      habits: habits,
      habitLogsByHabit: habitLogs,
      today: today,
    );

    final area = areas.cast<Area?>().firstWhere(
          (a) => a?.id == goal.areaId,
          orElse: () => null,
        );
    final goalLinks = links
        .where(
          (l) =>
              l.deletedAt == null &&
              l.sourceType == EntityLinkType.goal &&
              l.sourceId == goal.id,
        )
        .toList();
    final evalByLinkId = <String, GoalLinkEvaluation>{
      for (final ev in summary.linkEvaluations) ev.link.id: ev,
    };

    final projectById = <String, Project>{for (final p in projects) p.id: p};
    final habitById = <String, Habit>{for (final h in habits) h.id: h};
    final taskById = <String, Task>{for (final t in tasks) t.id: t};

    final hasArea = area != null;
    final goalColor = hasArea ? c.dotColor(area.colorToken) : c.accentPrimary;
    final status = GoalStatus.fromValue(goal.status);
    final mode = GoalProgressMode.fromValue(goal.progressMode);
    final repo = ref.read(goalRepositoryProvider);

    final rangeLabel = GoalPeriodHelper.formatGoalRangeRussian(
      start: summary.startDate,
      end: summary.targetDate,
      today: today,
    );
    final remainingLabel = GoalPeriodHelper.formatRemainingLabel(
      start: summary.startDate,
      end: summary.targetDate,
      today: today,
      isClosed: status.isClosed,
    );

    return Container(
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: widget.isBottomSheet
            ? null
            : Border(left: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Top bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: c.borderSubtle, width: 1),
              ),
            ),
            child: Row(
              children: <Widget>[
                if (hasArea) ...<Widget>[
                  ColorDot(color: goalColor, size: 9),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    rangeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c),
                  ),
                ),
                AppButton(
                  label: 'Изменить',
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.ghost,
                  onPressed: () =>
                      showGoalEditorDialog(context, existing: goal),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 18, color: c.textMuted),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Text(
                  goal.title,
                  style: AppTypography.screenTitle(c).copyWith(fontSize: 18),
                ),
                if (goal.descriptionMd != null &&
                    goal.descriptionMd!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    goal.descriptionMd!,
                    style: AppTypography.bodyDesktop(c).copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    _MetaPill(
                      label: GoalHorizon.fromValue(goal.horizon).label,
                    ),
                    if (area != null)
                      _MetaPill(
                        label: area.name,
                        dotColor: c.dotColor(area.colorToken),
                      ),
                    _MetaPill(
                      label: 'С ${summary.startDate.formatShortRussian()}',
                    ),
                    if (summary.targetDate != null)
                      _MetaPill(
                        label: summary.targetDate!.formatShortRussian(),
                        leadingIcon: Icons.flag_rounded,
                        iconColor: c.semanticDanger,
                        textColor: c.semanticDanger,
                      ),
                    if (remainingLabel.isNotEmpty &&
                        summary.targetDate != null)
                      _MetaPill(
                        label: remainingLabel,
                        textColor:
                            summary.isOverdue ? c.semanticDanger : null,
                      ),
                  ],
                ),
                if (summary.isReadyToComplete) ...<Widget>[
                  const SizedBox(height: 14),
                  AppSurface(
                    level: AppSurfaceLevel.surface2,
                    borderColor: c.semanticSuccess.withValues(alpha: 0.45),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.verified_outlined,
                          size: 18,
                          color: c.semanticSuccess,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Цель выполнена на 100% — можно зафиксировать результат.',
                            style: AppTypography.meta(c).copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          label: 'Завершить',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.primary,
                          onPressed: () =>
                              repo.setGoalStatus(goal.id, GoalStatus.achieved),
                        ),
                      ],
                    ),
                  ),
                ],
                if (summary.isOverdue && summary.targetDate != null) ...<Widget>[
                  const SizedBox(height: 14),
                  AppSurface(
                    level: AppSurfaceLevel.surface2,
                    borderColor: c.semanticDanger.withValues(alpha: 0.45),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: c.semanticDanger,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Срок истёк ${summary.targetDate!.formatShortRussian()} (${summary.paceLabel.toLowerCase()})',
                                style: AppTypography.meta(c).copyWith(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            AppButton(
                              label: '+14 дн',
                              size: AppButtonSize.sm,
                              onPressed: () {
                                final base = today > summary.targetDate!
                                    ? today
                                    : summary.targetDate!;
                                repo.extendGoalDeadline(
                                  goal,
                                  base.addDays(14),
                                );
                              },
                            ),
                            AppButton(
                              label: '+1 мес',
                              size: AppButtonSize.sm,
                              onPressed: () {
                                final base = today > summary.targetDate!
                                    ? today
                                    : summary.targetDate!;
                                repo.extendGoalDeadline(
                                  goal,
                                  base.addMonths(1),
                                );
                              },
                            ),
                            AppButton(
                              label: 'Выбрать дату',
                              size: AppButtonSize.sm,
                              variant: AppButtonVariant.ghost,
                              onPressed: () => _pickAndExtendDeadline(
                                context,
                                goal,
                                summary.targetDate!,
                                today,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Progress card
                AppSurface(
                  level: AppSurfaceLevel.surface2,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text('Прогресс', style: AppTypography.sectionTitle(c)),
                          const Spacer(),
                          if (summary.paceStatus != GoalPaceStatus.none &&
                              summary.paceLabel.isNotEmpty) ...<Widget>[
                            GoalPaceBadge(
                              status: summary.paceStatus,
                              label: summary.paceLabel,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            '${summary.percent}%',
                            style: AppTypography.tabular(
                              AppTypography.meta(c).copyWith(
                                fontSize: 15,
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
                      const SizedBox(height: 10),
                      GoalPaceProgressBar(
                        progress: summary.progress,
                        expectedProgress: summary.expectedProgress,
                        color: (status == GoalStatus.achieved ||
                                summary.isReadyToComplete)
                            ? c.semanticSuccess
                            : (summary.isOverdue ? c.semanticDanger : goalColor),
                        height: 5,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              summary.breakdownLabel,
                              style: AppTypography.meta(c).copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                          if (summary.expectedProgress != null)
                            Text(
                              'План на сегодня: ${(summary.expectedProgress! * 100).round()}%',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11,
                                color: c.textMuted,
                              ),
                            ),
                        ],
                      ),
                      if (mode == GoalProgressMode.manual ||
                          !summary.usedAutoCalculation) ...<Widget>[
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: AppInput(
                                controller: _manualValController,
                                hintText: 'Значение',
                                onSubmitted: (v) {
                                  final val = double.tryParse(
                                      v.replaceAll(',', '.').trim());
                                  if (val != null) {
                                    repo.updateManualProgress(goal.id, val);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            AppButton(
                              label: 'Обновить',
                              size: AppButtonSize.sm,
                              onPressed: () {
                                final val = double.tryParse(
                                  _manualValController.text
                                      .replaceAll(',', '.')
                                      .trim(),
                                );
                                if (val != null) {
                                  repo.updateManualProgress(goal.id, val);
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Status selector
                Text('Статус', style: AppTypography.sectionTitle(c)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final st in GoalStatus.values)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => repo.setGoalStatus(goal.id, st),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: status == st
                                ? c.selectedSurface
                                : c.controlSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
                            border: Border.all(
                              color: status == st
                                  ? (st == GoalStatus.achieved
                                      ? c.semanticSuccess
                                      : c.accentPrimary)
                                  : c.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            st.label,
                            style: AppTypography.meta(c).copyWith(
                              color: status == st
                                  ? c.textPrimary
                                  : c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                // Linked entities (`entity_links`)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Связанные проекты, привычки и задачи',
                        style: AppTypography.sectionTitle(c),
                      ),
                    ),
                    AppButton(
                      label: '+ Связать',
                      size: AppButtonSize.sm,
                      onPressed: () =>
                          _showLinkEntityDialog(context, goal, goalLinks),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (goalLinks.isEmpty)
                  AppSurface(
                    level: AppSurfaceLevel.surface2,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Нет связей. Привяжите проект, привычку или задачу — прогресс в авто-режиме рассчитается автоматически с учётом веса каждой связи.',
                      style: AppTypography.meta(c),
                    ),
                  )
                else
                  Column(
                    children: <Widget>[
                      for (final link in goalLinks)
                        Builder(
                          builder: (ctx) {
                            final eval = evalByLinkId[link.id];
                            final project =
                                link.targetType == EntityLinkType.project
                                    ? projectById[link.targetId]
                                    : null;
                            final habit =
                                link.targetType == EntityLinkType.habit
                                    ? habitById[link.targetId]
                                    : null;
                            final task = link.targetType == EntityLinkType.task
                                ? taskById[link.targetId]
                                : null;
                            final resolvedTitle = project?.name ??
                                habit?.name ??
                                task?.title ??
                                'Удалённый объект';

                            return _LinkedEntityTile(
                              link: link,
                              evaluation: eval,
                              project: project,
                              habit: habit,
                              task: task,
                              goalColor: goalColor,
                              onEditWeight: eval == null
                                  ? null
                                  : () => _showWeightDialog(
                                        ctx,
                                        eval,
                                        summary.linkEvaluations,
                                        resolvedTitle,
                                      ),
                              onUnlink: () async {
                                final confirmed = await showConfirmDeleteDialog(
                                  context,
                                  title: 'Отвязать элемент от цели?',
                                  message:
                                      'Связь с целью «${goal.title}» будет удалена, сам элемент сохранится.',
                                  confirmLabel: 'Отвязать',
                                );
                                if (!confirmed) return;
                                await repo.unlinkEntity(link.id);
                              },
                            );
                          },
                        ),
                    ],
                  ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Удалить цель',
                  variant: AppButtonVariant.danger,
                  icon: Icons.delete_outline_rounded,
                  onPressed: () async {
                    final confirmed = await showConfirmDeleteDialog(
                      context,
                      title: 'Удалить цель «${goal.title}»?',
                      message:
                          'Цель будет удалена безвозвратно. Связанные проекты, привычки и задачи сохранятся.',
                    );
                    if (!confirmed || !mounted) return;
                    await repo.deleteGoal(goal.id);
                    if (mounted) {
                      widget.onClose();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;
  final Color? dotColor;
  final Color? textColor;
  final IconData? leadingIcon;
  final Color? iconColor;

  const _MetaPill({
    required this.label,
    this.dotColor,
    this.textColor,
    this.leadingIcon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.bgSurface2,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leadingIcon != null) ...<Widget>[
            Icon(leadingIcon, size: 12, color: iconColor ?? textColor ?? c.textSecondary),
            const SizedBox(width: 5),
          ],
          if (dotColor != null) ...<Widget>[
            ColorDot(color: dotColor, size: 6),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppTypography.meta(c).copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}

class _LinkedEntityTile extends StatelessWidget {
  final EntityLink link;
  final GoalLinkEvaluation? evaluation;
  final Project? project;
  final Habit? habit;
  final Task? task;
  final Color goalColor;
  final VoidCallback? onEditWeight;
  final VoidCallback onUnlink;

  const _LinkedEntityTile({
    required this.link,
    required this.evaluation,
    required this.project,
    required this.habit,
    required this.task,
    required this.goalColor,
    required this.onEditWeight,
    required this.onUnlink,
  });

  static String _fmtWeight(double w) =>
      w == w.roundToDouble() ? w.toInt().toString() : w.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String title = 'Удалённый объект';
    String kindLabel = link.targetType;
    IconData icon = Icons.link_rounded;
    Color iconColor = c.textSecondary;

    if (project != null) {
      title = project!.name;
      kindLabel = 'Проект';
      icon = Icons.folder_outlined;
      iconColor = c.dotColor(project!.colorToken);
    } else if (habit != null) {
      title = habit!.name;
      kindLabel = 'Привычка';
      icon = Icons.grid_view_rounded;
      iconColor = c.dotColor(habit!.colorToken);
    } else if (task != null) {
      title = task!.title;
      kindLabel = 'Задача';
      icon = TaskStatus.fromValue(task!.status) == TaskStatus.done
          ? Icons.check_box_rounded
          : Icons.check_box_outline_blank_rounded;
    }

    final eval = evaluation;
    final subParts = <String>[
      kindLabel,
      if (eval != null) eval.progressLabel,
      if (eval?.paceDetailLabel != null) eval!.paceDetailLabel!,
    ];

    final weightText = eval == null
        ? null
        : (eval.weight == 1.0
            ? 'Доля ${eval.sharePercent}%'
            : '×${_fmtWeight(eval.weight)} · ${eval.sharePercent}%');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppSurface(
        level: AppSurfaceLevel.surface2,
        padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        subParts.join(' · '),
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
                if (weightText != null && onEditWeight != null) ...<Widget>[
                  const SizedBox(width: 6),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onEditWeight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSurface3,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Text(
                        weightText,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 10.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
                IconButton(
                  icon: Icon(
                    Icons.link_off_rounded,
                    size: 15,
                    color: c.textMuted,
                  ),
                  tooltip: 'Отвязать',
                  onPressed: onUnlink,
                ),
              ],
            ),
            if (eval != null) ...<Widget>[
              const SizedBox(height: 6),
              GoalPaceProgressBar(
                progress: eval.progress,
                expectedProgress: eval.expectedProgress,
                color: iconColor == c.textSecondary ? goalColor : iconColor,
                height: 3,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinkWeightDialog extends StatefulWidget {
  final String itemTitle;
  final double initialWeight;
  final double otherWeightSum;
  final Future<void> Function(double weight) onSave;

  const _LinkWeightDialog({
    required this.itemTitle,
    required this.initialWeight,
    required this.otherWeightSum,
    required this.onSave,
  });

  @override
  State<_LinkWeightDialog> createState() => _LinkWeightDialogState();
}

class _LinkWeightDialogState extends State<_LinkWeightDialog> {
  late final TextEditingController _controller;
  late double _weight;
  bool _saving = false;

  static const List<double> _presets = <double>[0.5, 1.0, 2.0, 3.0];

  @override
  void initState() {
    super.initState();
    _weight = widget.initialWeight > 0 ? widget.initialWeight : 1.0;
    _controller = TextEditingController(text: _fmt(_weight));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _setPreset(double v) {
    setState(() {
      _weight = v;
      _controller.text = _fmt(v);
    });
  }

  Future<void> _submit() async {
    if (_saving || _weight <= 0) return;
    setState(() => _saving = true);
    await widget.onSave(_weight);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = widget.otherWeightSum + (_weight > 0 ? _weight : 0.0);
    final sharePct = total <= 0 ? 100 : ((_weight / total) * 100).round();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Вес связи',
                style: AppTypography.screenTitle(c).copyWith(fontSize: 17),
              ),
              const SizedBox(height: 4),
              Text(
                widget.itemTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final p in _presets)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setPreset(p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _weight == p
                              ? c.selectedSurface
                              : c.controlSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusControl),
                          border: Border.all(
                            color: _weight == p
                                ? c.accentPrimary
                                : c.borderSubtle,
                          ),
                        ),
                        child: Text(
                          '×${_fmt(p)}',
                          style: AppTypography.meta(c).copyWith(
                            color: _weight == p
                                ? c.textPrimary
                                : c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AppInput(
                controller: _controller,
                labelText: 'Свой вес',
                hintText: '1',
                onChanged: (raw) {
                  final parsed =
                      double.tryParse(raw.replaceAll(',', '.').trim());
                  if (parsed != null && parsed > 0) {
                    setState(() => _weight = parsed);
                  }
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Итоговая доля в прогрессе цели: $sharePct%',
                style: AppTypography.meta(c).copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AppButton(
                    label: 'Отмена',
                    variant: AppButtonVariant.ghost,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    label: 'Сохранить',
                    variant: AppButtonVariant.primary,
                    onPressed: _saving ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkEntityDialog extends ConsumerStatefulWidget {
  final String goalId;
  final List<Area> areas;
  final List<Project> projects;
  final List<Habit> habits;
  final List<Task> tasks;
  final Set<String> alreadyLinkedKeys;

  const _LinkEntityDialog({
    required this.goalId,
    required this.areas,
    required this.projects,
    required this.habits,
    required this.tasks,
    required this.alreadyLinkedKeys,
  });

  @override
  ConsumerState<_LinkEntityDialog> createState() => _LinkEntityDialogState();
}

class _LinkEntityDialogState extends ConsumerState<_LinkEntityDialog> {
  String _tab = EntityLinkType.project;
  String _query = '';
  String? _selectedAreaId; // null = all, '__none__' = without area

  bool _matchesArea(String? areaId) {
    if (_selectedAreaId == null) return true;
    if (_selectedAreaId == '__none__') return areaId == null;
    return areaId == _selectedAreaId;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final repo = ref.read(goalRepositoryProvider);
    final q = _query.trim().toLowerCase();
    final projectById = <String, Project>{
      for (final p in widget.projects) p.id: p,
    };

    final items = <({String type, String id, String name, String? color})>[
      if (_tab == EntityLinkType.project)
        for (final p in widget.projects)
          if (_matchesArea(p.areaId) &&
              (q.isEmpty || p.name.toLowerCase().contains(q)))
            (
              type: EntityLinkType.project,
              id: p.id,
              name: p.name,
              color: p.colorToken,
            ),
      if (_tab == EntityLinkType.habit)
        for (final h in widget.habits)
          if (_matchesArea(h.areaId) &&
              (q.isEmpty || h.name.toLowerCase().contains(q)))
            (
              type: EntityLinkType.habit,
              id: h.id,
              name: h.name,
              color: h.colorToken,
            ),
      if (_tab == EntityLinkType.task)
        for (final t in widget.tasks)
          if (_matchesArea(t.areaId ?? projectById[t.projectId]?.areaId) &&
              (q.isEmpty || t.title.toLowerCase().contains(q)))
            (
              type: EntityLinkType.task,
              id: t.id,
              name: t.title,
              color: t.projectId != null
                  ? projectById[t.projectId]?.colorToken
                  : null,
            ),
    ];

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 500),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Привязать к цели',
                style: AppTypography.screenTitle(c).copyWith(fontSize: 17),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  for (final entry in const <(String, String)>[
                    (EntityLinkType.project, 'Проекты'),
                    (EntityLinkType.habit, 'Привычки'),
                    (EntityLinkType.task, 'Задачи'),
                  ]) ...<Widget>[
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _tab = entry.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _tab == entry.$1
                                ? c.selectedSurface
                                : c.controlSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _tab == entry.$1
                                  ? c.accentPrimary
                                  : c.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            entry.$2,
                            style: AppTypography.meta(c).copyWith(
                              color: _tab == entry.$1
                                  ? c.textPrimary
                                  : c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (entry.$1 != EntityLinkType.task) const SizedBox(width: 6),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              AppInput(
                hintText: 'Фильтр по названию...',
                onChanged: (v) => setState(() => _query = v),
              ),
              if (widget.areas.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _AreaLinkFilterPill(
                        label: 'Все сферы',
                        selected: _selectedAreaId == null,
                        onTap: () => setState(() => _selectedAreaId = null),
                      ),
                      const SizedBox(width: 6),
                      for (final area in widget.areas) ...<Widget>[
                        _AreaLinkFilterPill(
                          label: area.name,
                          colorToken: area.colorToken,
                          selected: _selectedAreaId == area.id,
                          onTap: () =>
                              setState(() => _selectedAreaId = area.id),
                        ),
                        const SizedBox(width: 6),
                      ],
                      _AreaLinkFilterPill(
                        label: 'Без сферы',
                        selected: _selectedAreaId == '__none__',
                        onTap: () =>
                            setState(() => _selectedAreaId = '__none__'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text('Нет доступных элементов',
                            style: AppTypography.meta(c)),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final item = items[i];
                          final already = widget.alreadyLinkedKeys
                              .contains('${item.type}:${item.id}');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: AppSurface(
                              level: AppSurfaceLevel.surface2,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              onTap: already
                                  ? null
                                  : () async {
                                      await repo.linkEntity(
                                        goalId: widget.goalId,
                                        targetType: item.type,
                                        targetId: item.id,
                                      );
                                      if (ctx.mounted) {
                                        Navigator.of(ctx).pop();
                                      }
                                    },
                              child: Row(
                                children: <Widget>[
                                  if (item.color != null) ...<Widget>[
                                    ColorDot(token: item.color, size: 7),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyDesktop(c),
                                    ),
                                  ),
                                  if (already)
                                    Text(
                                      'Связано',
                                      style: AppTypography.meta(c).copyWith(
                                        color: c.semanticSuccess,
                                      ),
                                    )
                                  else
                                    Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                      color: c.accentPrimary,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: AppButton(
                  label: 'Закрыть',
                  variant: AppButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AreaLinkFilterPill extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool selected;
  final VoidCallback onTap;

  const _AreaLinkFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c.selectedSurface : c.controlSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? c.accentPrimary : c.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (colorToken != null) ...<Widget>[
              ColorDot(token: colorToken, size: 6),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: AppTypography.meta(c).copyWith(
                fontSize: 11.5,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
