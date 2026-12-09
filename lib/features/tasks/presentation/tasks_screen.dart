import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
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
import '../../../platform/platform_info.dart';
import '../../goals/presentation/goals_providers.dart';
import '../../habits/presentation/habits_providers.dart';
import '../domain/task_models.dart';
import 'tasks_providers.dart';
import 'views/task_calendar_view.dart';
import 'views/task_kanban_view.dart';
import 'views/task_table_view.dart';
import 'views/task_view_shared.dart';
import 'widgets/project_area_dialogs.dart';
import 'widgets/task_detail_panel.dart';
import 'widgets/task_row.dart';

/// Tasks workspace ("Задачи") with Inbox, Upcoming, Areas, Projects (grouped by Sections), and Backlog.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  Timer? _clockRefreshTimer;

  @override
  void initState() {
    super.initState();
    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      _clockRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clockRefreshTimer?.cancel();
    super.dispose();
  }

  bool _canShowSideInspector = false;

  void _openTask(String taskId, bool canShowSideInspector) {
    if (canShowSideInspector) {
      ref.read(selectedTaskIdProvider.notifier).select(taskId);
    } else {
      openTaskDetailObsidian(context, taskId: taskId);
    }
  }

  void _openTaskFullScreen(String taskId, bool canShowSideInspector) {
    if (canShowSideInspector) {
      ref.read(selectedTaskIdProvider.notifier).select(taskId);
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    } else {
      openTaskDetailObsidian(context, taskId: taskId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scope = ref.watch(taskListScopeProvider);
    final viewMode = ref.watch(taskViewModeProvider);
    final selectedTaskId = ref.watch(selectedTaskIdProvider);
    final uiPrefs = ref.watch(uiPrefsProvider);
    final showCompleted = uiPrefs.showCompletedTasks;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;

    final allTasksAsync = ref.watch(allTasksProvider);
    if (allTasksAsync.hasError && !allTasksAsync.hasValue) {
      return ColoredBox(
        color: c.bgCanvas,
        child: EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Не удалось загрузить задачи',
          description: 'Попробуйте обновить список задач.',
          action: AppButton(
            label: 'Повторить',
            onPressed: () => ref.invalidate(allTasksProvider),
          ),
        ),
      );
    }
    if (allTasksAsync.isLoading && !allTasksAsync.hasValue) {
      return ColoredBox(
        color: c.bgCanvas,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final sections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final allTasks = allTasksAsync.asData?.value ?? const <Task>[];
    final allSubtasks =
        ref.watch(allSubtasksProvider).asData?.value ?? const <Subtask>[];
    final allTaskTags =
        ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[];
    final inboxCount = ref.watch(inboxCountProvider);
    final autoUrgentDays =
        ref.watch(appSettingsProvider).asData?.value?.autoUrgentDays ?? 2;

    final today = LocalDate.today();
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};
    final tagById = <String, Tag>{for (final t in tags) t.id: t};

    final subtasksByTask = <String, List<Subtask>>{};
    for (final s in allSubtasks) {
      subtasksByTask.putIfAbsent(s.taskId, () => <Subtask>[]).add(s);
    }
    final tagsByTask = <String, List<Tag>>{};
    final tagIdsByTask = <String, Set<String>>{};
    for (final tt in allTaskTags) {
      final tag = tagById[tt.tagId];
      if (tag != null) {
        tagsByTask.putIfAbsent(tt.taskId, () => <Tag>[]).add(tag);
        tagIdsByTask.putIfAbsent(tt.taskId, () => <String>{}).add(tag.id);
      }
    }

    final activeProject =
        scope.kind == TaskScopeKind.project && scope.targetId != null
            ? projectById[scope.targetId]
            : null;
    final projectUseStatusSections = activeProject?.useStatusSections ?? false;
    final projectVisibleStatuses = activeProject != null
        ? ProjectStatusConfigHelper.parseVisibleStatuses(
            activeProject.visibleStatusesJson,
          )
        : null;

    final scopedTasks = _filterByScope(
      allTasks: allTasks,
      scope: scope,
      projectById: projectById,
      today: today,
      showCompleted: showCompleted ||
          (projectUseStatusSections && viewMode == TaskViewMode.list),
    );
    final statusSectionTasks = projectUseStatusSections &&
            projectVisibleStatuses != null
        ? scopedTasks
            .where(
              (t) => projectVisibleStatuses.contains(
                TaskStatus.fromValue(t.status),
              ),
            )
            .toList()
        : scopedTasks;
    final kanbanTasks = _filterByScope(
      allTasks: allTasks,
      scope: scope,
      projectById: projectById,
      today: today,
      showCompleted: true,
    )
        .where(
          (t) =>
              (TaskStatus.fromValue(t.status) != TaskStatus.cancelled ||
                  (projectVisibleStatuses?.contains(TaskStatus.cancelled) ??
                      false)) &&
              (showCompleted ||
                  !(t.isEvent && TaskViewPredicates.isEventExpired(t))),
        )
        .toList();
    final globalOrOrgTasks = _filterByOrgScope(
      allTasks,
      scope,
      projectById: projectById,
      today: today,
    );
    final isKanbanBySection =
        activeProject != null && uiPrefs.kanbanGrouping == 'bySection';
    final visibleKanbanCount = activeProject != null &&
            projectVisibleStatuses != null
        ? kanbanTasks
            .where(
              (t) => projectVisibleStatuses.contains(
                TaskStatus.fromValue(t.status),
              ),
            )
            .length
        : kanbanTasks.length;
    final calendarVisibleCount = globalOrOrgTasks
        .where(
          (t) => t.deletedAt == null && !TaskStatus.fromValue(t.status).isClosed,
        )
        .length;
    final tableVisibleCount = uiPrefs.tableFilterConfig
        .apply(
          globalOrOrgTasks,
          tagIdsByTask: tagIdsByTask,
          today: today,
          autoUrgentDays: autoUrgentDays,
        )
        .length;
    final activeViewCount = switch (viewMode) {
      TaskViewMode.list => projectUseStatusSections && activeProject != null
          ? statusSectionTasks.length
          : scopedTasks.length,
      TaskViewMode.kanban => visibleKanbanCount,
      TaskViewMode.calendar => calendarVisibleCount,
      TaskViewMode.table => tableVisibleCount,
    };

    final scopeTitle = _scopeTitle(scope, areaById, projectById);
    final repo = ref.read(taskRepositoryProvider);
    final orderedModes = uiPrefs.resolvedViewModeOrder;

    Widget buildTaskTile(Task t) {
      final subs = subtasksByTask[t.id] ?? const <Subtask>[];
      return TaskRow(
        task: t,
        project: t.projectId != null ? projectById[t.projectId] : null,
        area: t.areaId != null ? areaById[t.areaId] : null,
        tags: tagsByTask[t.id] ?? const <Tag>[],
        subtaskDone: subs.where((s) => s.isDone).length,
        subtaskTotal: subs.length,
        autoUrgentDays: autoUrgentDays,
        today: today,
        selected: _canShowSideInspector && selectedTaskId == t.id,
        hideProjectId:
            scope.kind == TaskScopeKind.project ? scope.targetId : null,
        hideAreaId: scope.kind == TaskScopeKind.area ? scope.targetId : null,
        onToggleComplete: () => repo.toggleTaskCompletion(t, today: today),
        onTap: () => _openTask(t.id, _canShowSideInspector),
        onDoubleTap: _canShowSideInspector
            ? () => _openTaskFullScreen(t.id, _canShowSideInspector)
            : null,
        onDelete: () async {
          final confirmed = await showConfirmDeleteDialog(
            context,
            title: t.isEvent
                ? 'Удалить событие «${t.title}»?'
                : 'Удалить задачу «${t.title}»?',
            message: 'Это действие нельзя отменить.',
          );
          if (!confirmed || !mounted) return;
          if (selectedTaskId == t.id) {
            ref.read(selectedTaskIdProvider.notifier).select(null);
          }
          await repo.deleteTask(t.id);
        },
      );
    }

    Future<void> createSectionPrompt() => showCreateSectionDialog(
          context,
          onSubmit: (name) async {
            await repo.createSection(
              projectId: scope.targetId!,
              name: name,
            );
          },
        );

    Future<void> createProjectPrompt() => showCreateProjectDialog(
          context,
          areas: areas,
          initialAreaId:
              scope.kind == TaskScopeKind.area ? scope.targetId : null,
          onSubmit: (name, color, areaId) async {
            final id = await repo.createProject(
              name: name,
              colorToken: color,
              areaId: areaId,
            );
            ref
                .read(taskListScopeProvider.notifier)
                .setScope(TaskListScope.project(id));
          },
        );

    Future<void> createAreaPrompt() => showCreateAreaDialog(
          context,
          onSubmit: (name, color) async {
            final id = await repo.createArea(name: name, colorToken: color);
            ref
                .read(taskListScopeProvider.notifier)
                .setScope(TaskListScope.area(id));
          },
        );

    Future<void> editAreaPrompt() async {
      final area = areaById[scope.targetId];
      if (area == null) return;
      await showEditAreaDialog(
        context,
        area: area,
        onSubmit: (name, color) => repo.updateArea(
          area.id,
          name: name,
          colorToken: color,
        ),
      );
    }

    Future<void> editProjectPrompt() async {
      final proj = projectById[scope.targetId];
      if (proj == null) return;
      await showEditProjectDialog(
        context,
        project: proj,
        areas: areas,
        onSubmit: (name, color, areaId) async {
          await repo.updateProject(
            proj.id,
            name: name,
            colorToken: color,
            areaId: areaId,
            updateAreaId: true,
          );
          if (areaId != null) {
            ref.read(uiPrefsProvider.notifier).setAreaCollapsed(areaId, false);
          }
        },
      );
    }

    Future<void> deleteAreaPrompt() async {
      final areaId = scope.targetId!;
      final areaName = areaById[areaId]?.name ?? 'Сфера';
      final confirmed = await showConfirmDeleteDialog(
        context,
        title: 'Удалить сферу «$areaName»?',
        message:
            'Сфера будет удалена. Проекты и задачи в ней сохранятся, но станут без сферы.',
      );
      if (!confirmed || !mounted) return;
      if (ref.read(selectedHabitAreaFilterProvider) == areaId) {
        ref.read(selectedHabitAreaFilterProvider.notifier).select(null);
      }
      if (ref.read(selectedGoalAreaFilterProvider) == areaId) {
        ref.read(selectedGoalAreaFilterProvider.notifier).select(null);
      }
      ref
          .read(taskListScopeProvider.notifier)
          .setScope(const TaskListScope.inbox());
      ref.read(uiPrefsProvider.notifier).removeScopeKey('area:$areaId');
      await repo.deleteArea(areaId);
    }

    Future<void> deleteProjectPrompt() async {
      final projectId = scope.targetId!;
      final projName = projectById[projectId]?.name ?? 'Проект';
      final confirmed = await showConfirmDeleteDialog(
        context,
        title: 'Удалить проект «$projName»?',
        message:
            'Проект и его секции будут удалены. Задачи сохранятся во Входящих/без проекта.',
      );
      if (!confirmed || !mounted) return;
      ref
          .read(taskListScopeProvider.notifier)
          .setScope(const TaskListScope.inbox());
      ref.read(uiPrefsProvider.notifier).removeScopeKey('project:$projectId');
      await repo.deleteProject(projectId);
    }

    Future<void> openScopePicker() async {
      await showDialog<void>(
        context: context,
        builder: (ctx) => _ScopeReorderDialog(
          inboxCount: inboxCount,
          areaById: areaById,
          projectById: projectById,
        ),
      );
    }

    final hasActiveFilterHighlight = showCompleted ||
        (viewMode == TaskViewMode.kanban && isKanbanBySection);
    final filterMenuButton = (viewMode == TaskViewMode.list ||
            (activeProject != null && viewMode == TaskViewMode.kanban))
        ? PopupMenuButton<String>(
            color: c.bgSurface2,
            tooltip: 'Параметры отображения',
            onSelected: (value) {
              if (value == 'toggle_completed') {
                ref
                    .read(uiPrefsProvider.notifier)
                    .setShowCompletedTasks(!showCompleted);
              } else if (value == 'toggle_status_sections' &&
                  activeProject != null) {
                repo.updateProject(
                  activeProject.id,
                  useStatusSections: !projectUseStatusSections,
                );
              } else if (value == 'toggle_kanban_sections' &&
                  activeProject != null) {
                ref.read(uiPrefsProvider.notifier).setKanbanGrouping(
                      isKanbanBySection ? 'byStatus' : 'bySection',
                    );
              } else if (value.startsWith('status:') &&
                  activeProject != null &&
                  projectVisibleStatuses != null) {
                final statusVal = value.substring(7);
                final st = TaskStatus.fromValue(statusVal);
                final next = Set<TaskStatus>.from(projectVisibleStatuses);
                if (next.contains(st)) {
                  if (next.length <= 1) return;
                  next.remove(st);
                } else {
                  next.add(st);
                }
                repo.updateProject(
                  activeProject.id,
                  visibleStatusesJson:
                      ProjectStatusConfigHelper.encodeVisibleStatuses(next),
                  updateVisibleStatuses: true,
                );
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              if (viewMode == TaskViewMode.list && !projectUseStatusSections)
                PopupMenuItem<String>(
                  value: 'toggle_completed',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        showCompleted
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color: showCompleted ? c.accentPrimary : c.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Показывать готовые',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ],
                  ),
                ),
              if (activeProject != null && viewMode == TaskViewMode.kanban)
                PopupMenuItem<String>(
                  value: 'toggle_kanban_sections',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        isKanbanBySection
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color: isKanbanBySection
                            ? c.accentPrimary
                            : c.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'По секциям',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ],
                  ),
                ),
              if (activeProject != null && viewMode == TaskViewMode.list)
                PopupMenuItem<String>(
                  value: 'toggle_status_sections',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        projectUseStatusSections
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color: projectUseStatusSections
                            ? c.accentPrimary
                            : c.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Секции по статусам',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ],
                  ),
                ),
              if (activeProject != null &&
                  ((viewMode == TaskViewMode.list &&
                          projectUseStatusSections) ||
                      viewMode == TaskViewMode.kanban)) ...<PopupMenuEntry<String>>[
                const PopupMenuDivider(),
                for (final st in TaskStatus.values)
                  PopupMenuItem<String>(
                    value: 'status:${st.value}',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          projectVisibleStatuses!.contains(st)
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 16,
                          color: projectVisibleStatuses.contains(st)
                              ? c.accentPrimary
                              : c.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          st.label,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
            child: Semantics(
              button: true,
              label: 'Параметры отображения',
              child: Container(
                height: isDesktop
                    ? AppSpacing.controlHeightSm
                    : AppSpacing.controlHeightSmMobile,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: hasActiveFilterHighlight
                      ? c.selectedSurface
                      : c.controlSurface,
                  borderRadius:
                      BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(
                    color: hasActiveFilterHighlight
                        ? c.borderStrong
                        : c.borderSubtle,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.tune_rounded,
                      size: 15,
                      color: hasActiveFilterHighlight
                          ? c.textPrimary
                          : c.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Вид',
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 12,
                        color: hasActiveFilterHighlight
                            ? c.textPrimary
                            : c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : null;

    final Widget? headerScopeDot = switch (scope.kind) {
      TaskScopeKind.area => ColorDot(
          token: areaById[scope.targetId]?.colorToken,
          size: 8,
        ),
      TaskScopeKind.project => ColorDot(
          token: projectById[scope.targetId]?.colorToken,
          size: 8,
        ),
      _ => null,
    };

    final listContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScreenHeader(
          title: scopeTitle,
          titleLeading: headerScopeDot,
          onTitleTap: openScopePicker,
          subtitle: 'Задач: $activeViewCount',
          trailing: PopupMenuButton<String>(
                color: c.bgSurface2,
                tooltip: 'Действия раздела',
                onSelected: (action) {
                  switch (action) {
                    case 'add_section':
                      createSectionPrompt();
                    case 'add_project':
                      createProjectPrompt();
                    case 'add_area':
                      createAreaPrompt();
                    case 'edit_area':
                      editAreaPrompt();
                    case 'edit_project':
                      editProjectPrompt();
                    case 'delete_area':
                      deleteAreaPrompt();
                    case 'delete_project':
                      deleteProjectPrompt();
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  if (scope.kind == TaskScopeKind.project &&
                      scope.targetId != null)
                    PopupMenuItem<String>(
                      value: 'add_section',
                      child: Text(
                        'Новая секция',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'add_project',
                    child: Text(
                      'Новый проект',
                      style: AppTypography.bodyDesktop(c),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'add_area',
                    child: Text(
                      'Новая сфера',
                      style: AppTypography.bodyDesktop(c),
                    ),
                  ),
                  if (scope.kind == TaskScopeKind.area &&
                      scope.targetId != null) ...<PopupMenuEntry<String>>[
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'edit_area',
                      child: Text(
                        'Изменить сферу',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete_area',
                      child: Text(
                        'Удалить сферу',
                        style: AppTypography.bodyDesktop(c)
                            .copyWith(color: c.semanticDanger),
                      ),
                    ),
                  ],
                  if (scope.kind == TaskScopeKind.project &&
                      scope.targetId != null) ...<PopupMenuEntry<String>>[
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'edit_project',
                      child: Text(
                        'Изменить проект',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete_project',
                      child: Text(
                        'Удалить проект',
                        style: AppTypography.bodyDesktop(c)
                            .copyWith(color: c.semanticDanger),
                      ),
                    ),
                  ],
                ],
                child: Semantics(
                  button: true,
                  label: 'Действия раздела',
                  child: Container(
                    width: isDesktop
                        ? AppSpacing.controlHeightSm
                        : AppSpacing.touchTargetMobile,
                    height: isDesktop
                        ? AppSpacing.controlHeightSm
                        : AppSpacing.touchTargetMobile,
                    decoration: BoxDecoration(
                      color: c.bgSurface1,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusControl),
                      border: Border.all(color: c.borderSubtle, width: 1),
                    ),
                    child: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
        ),
        // View mode + scope/filter toolbar
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding(isDesktop),
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: isDesktop
              ? HorizontalWheelScrollView(
                  child: Row(
                    children: <Widget>[
                      _ViewModeBar(
                        modes: orderedModes,
                        current: viewMode,
                        compactMobile: false,
                        onSelect: (mode) => ref
                            .read(taskViewModeProvider.notifier)
                            .setMode(mode),
                        onReorder: (dragged, target) => ref
                            .read(uiPrefsProvider.notifier)
                            .reorderViewModes(dragged, target),
                      ),
                      if (filterMenuButton != null) ...<Widget>[
                        const SizedBox(width: 8),
                        filterMenuButton,
                      ],
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _ViewModeBar(
                            modes: orderedModes,
                            current: viewMode,
                            compactMobile: true,
                            onSelect: (mode) => ref
                                .read(taskViewModeProvider.notifier)
                                .setMode(mode),
                            onReorder: (dragged, target) => ref
                                .read(uiPrefsProvider.notifier)
                                .reorderViewModes(dragged, target),
                          ),
                        ),
                        if (filterMenuButton != null) ...<Widget>[
                          const SizedBox(width: 8),
                          filterMenuButton,
                        ],
                      ],
                    ),
                  ],
                ),
        ),
        Expanded(
          child: switch (viewMode) {
            TaskViewMode.list => projectUseStatusSections &&
                    activeProject != null
                ? _buildProjectStatusList(
                    project: activeProject,
                    tasks: statusSectionTasks,
                    visibleStatuses: projectVisibleStatuses!,
                    today: today,
                    isDesktop: isDesktop,
                    tileBuilder: buildTaskTile,
                  )
                : (scopedTasks.isEmpty
                    ? EmptyState(
                        icon: Icons.check_box_outlined,
                        title: 'Нет задач в разделе «$scopeTitle»',
                        description:
                            'Добавьте новую задачу строкой ниже или переключите фильтр.',
                      )
                    : _buildGroupedList(
                        scope: scope,
                        tasks: scopedTasks,
                        sections: sections,
                        today: today,
                        isDesktop: isDesktop,
                        tileBuilder: buildTaskTile,
                      )),
            TaskViewMode.kanban => TaskKanbanView(
                scope: scope,
                tasks: kanbanTasks,
                projectSections: scope.kind == TaskScopeKind.project
                    ? sections
                        .where((s) => s.projectId == scope.targetId)
                        .toList()
                    : const <Section>[],
                visibleStatuses: activeProject != null
                    ? projectVisibleStatuses
                    : null,
                areaById: areaById,
                projectById: projectById,
                subtasksByTask: subtasksByTask,
                tagsByTask: tagsByTask,
                today: today,
                autoUrgentDays: autoUrgentDays,
                selectedTaskId: selectedTaskId,
                isDesktop: isDesktop,
                onOpenTask: (id) => _openTask(id, _canShowSideInspector),
                onOpenTaskFullScreen: _canShowSideInspector
                    ? (id) => _openTaskFullScreen(id, _canShowSideInspector)
                    : null,
              ),
            TaskViewMode.calendar => TaskCalendarView(
                tasks: globalOrOrgTasks,
                areaById: areaById,
                projectById: projectById,
                subtasksByTask: subtasksByTask,
                tagsByTask: tagsByTask,
                today: today,
                autoUrgentDays: autoUrgentDays,
                selectedTaskId: selectedTaskId,
                isDesktop: isDesktop,
                onOpenTask: (id) => _openTask(id, _canShowSideInspector),
                onOpenTaskFullScreen: _canShowSideInspector
                    ? (id) => _openTaskFullScreen(id, _canShowSideInspector)
                    : null,
              ),
            TaskViewMode.table => TaskTableView(
                allTasks: globalOrOrgTasks,
                areas: areas,
                projects: projects,
                tags: tags,
                areaById: areaById,
                projectById: projectById,
                tagsByTask: tagsByTask,
                tagIdsByTask: tagIdsByTask,
                today: today,
                autoUrgentDays: autoUrgentDays,
                selectedTaskId: selectedTaskId,
                isDesktop: isDesktop,
                onOpenTask: (id) => _openTask(id, _canShowSideInspector),
                onOpenTaskFullScreen: _canShowSideInspector
                    ? (id) => _openTaskFullScreen(id, _canShowSideInspector)
                    : null,
              ),
          },
        ),
        // Quick add bar at bottom (List mode)
        if (viewMode == TaskViewMode.list)
          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.pagePadding(isDesktop),
              AppSpacing.md,
              AppSpacing.pagePadding(isDesktop),
              isDesktop ? AppSpacing.lg : AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: c.bgCanvas,
              border: Border(top: BorderSide(color: c.borderSubtle, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: QuickCaptureInput(
                hintText: '+ Добавить в «$scopeTitle»',
                submitLabel: 'Добавить',
                submitVariant: AppButtonVariant.primary,
                defaultAreaId:
                    scope.kind == TaskScopeKind.area ? scope.targetId : null,
                defaultProjectId:
                    scope.kind == TaskScopeKind.project ? scope.targetId : null,
                defaultStatus: TaskStatus.todo,
                defaultScheduledDate:
                    scope.kind == TaskScopeKind.upcoming ? today : null,
              ),
            ),
          ),
      ],
    );

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showSideInspector =
                isDesktop && AppSpacing.canShowSideInspector(constraints.maxWidth);
            _canShowSideInspector = showSideInspector;
            return Row(
              children: <Widget>[
                Expanded(child: listContent),
                if (showSideInspector &&
                    selectedTaskId != null &&
                    allTasks.any((t) => t.id == selectedTaskId))
                  SizedBox(
                    width: AppSpacing.detailPanelWidth,
                    child: TaskDetailPanel(
                      taskId: selectedTaskId,
                      onClose: () =>
                          ref.read(selectedTaskIdProvider.notifier).select(null),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildProjectStatusList({
    required Project project,
    required List<Task> tasks,
    required List<TaskStatus> visibleStatuses,
    required LocalDate today,
    required bool isDesktop,
    required Widget Function(Task) tileBuilder,
  }) {
    final c = context.colors;
    final repo = ref.read(taskRepositoryProvider);
    final padding = EdgeInsets.symmetric(
      horizontal: isDesktop ? 24 : 12,
      vertical: 14,
    );

    Color statusColor(TaskStatus st) => switch (st) {
          TaskStatus.todo => c.textSecondary,
          TaskStatus.inProgress => c.accentPrimary,
          TaskStatus.done => c.semanticSuccess,
          TaskStatus.cancelled => c.semanticDanger,
        };

    Future<void> dropTaskToStatus(
      Task dragged,
      TaskStatus targetStatus,
      List<Task> targetList,
      int insertIdx,
    ) async {
      final currentStatus = TaskStatus.fromValue(dragged.status);
      if (dragged.isEvent && targetStatus.isClosed) return;

      if (targetStatus == TaskStatus.done &&
          !currentStatus.isClosed &&
          RecurrenceRule.tryParse(dragged.recurrenceJson) != null) {
        await repo.toggleTaskCompletion(dragged, today: today);
        return;
      }

      final withoutDragged =
          targetList.where((t) => t.id != dragged.id).toList();
      final clamped = insertIdx.clamp(0, withoutDragged.length);
      final prevOrder =
          clamped > 0 ? withoutDragged[clamped - 1].sortOrder : null;
      final nextOrder = clamped < withoutDragged.length
          ? withoutDragged[clamped].sortOrder
          : null;
      final newSortOrder =
          TaskViewHelpers.safeSortOrderBetween(prevOrder, nextOrder);

      final extra = <String, Object?>{};
      if (targetStatus != currentStatus) {
        extra['status'] = targetStatus.value;
        extra['completedAt'] = targetStatus.isClosed
            ? DateTime.now().millisecondsSinceEpoch
            : null;
      }
      await repo.reorderTask(
        taskId: dragged.id,
        newSortOrder: newSortOrder,
        extraFields: extra,
      );
    }

    return ListView.builder(
      padding: padding,
      itemCount: visibleStatuses.length,
      itemBuilder: (context, statusIdx) {
        final st = visibleStatuses[statusIdx];
        final sectionTasks = tasks
            .where((t) => TaskStatus.fromValue(t.status) == st)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        final stColor = statusColor(st);

        return DragTarget<Task>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (d) => dropTaskToStatus(
            d.data,
            st,
            sectionTasks,
            sectionTasks.length,
          ),
          builder: (ctx, candidateData, _) {
            final hovered = candidateData.isNotEmpty;
            return AnimatedContainer(
              duration: AppSpacing.anim(ctx),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: hovered
                          ? c.accentPrimary.withValues(alpha: 0.08)
                          : c.bgSurface1,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusCard),
                      border: Border.all(
                        color: hovered ? c.accentPrimary : c.borderSubtle,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: stColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                st.label,
                                style: AppTypography.sectionTitle(c).copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${sectionTasks.length}',
                                style: AppTypography.meta(c).copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (sectionTasks.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.bgCanvas.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusControl,
                              ),
                              border: Border.all(
                                color: hovered
                                    ? c.accentPrimary.withValues(alpha: 0.5)
                                    : c.borderSubtle.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              'Перетащите задачу в «${st.label}»',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11.5,
                                color: c.textMuted,
                              ),
                            ),
                          )
                        else
                          for (var idx = 0;
                              idx < sectionTasks.length;
                              idx++) ...<Widget>[
                            DragTarget<Task>(
                              onWillAcceptWithDetails: (d) =>
                                  d.data.id != sectionTasks[idx].id,
                              onAcceptWithDetails: (d) => dropTaskToStatus(
                                d.data,
                                st,
                                sectionTasks,
                                idx,
                              ),
                              builder: (slotCtx, slotCand, _) {
                                final active = slotCand.isNotEmpty;
                                return AnimatedContainer(
                                  duration: AppSpacing.anim(slotCtx),
                                  height: 6,
                                  decoration: active
                                      ? BoxDecoration(
                                          color: c.accentPrimary
                                              .withValues(alpha: 0.20),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                            color: c.accentPrimary,
                                          ),
                                        )
                                      : null,
                                );
                              },
                            ),
                            LongPressDraggable<Task>(
                              data: sectionTasks[idx],
                              delay: const Duration(milliseconds: 220),
                              onDragStarted: () =>
                                  HapticFeedback.selectionClick(),
                              feedback: Material(
                                color: Colors.transparent,
                                child: Container(
                                  width: isDesktop ? 420 : 280,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.bgSurface3,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusCard,
                                    ),
                                    border: Border.all(
                                      color: c.accentPrimary,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    sectionTasks[idx].title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        AppTypography.bodyDesktop(c).copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: tileBuilder(sectionTasks[idx]),
                              ),
                              child: tileBuilder(sectionTasks[idx]),
                            ),
                          ],
                      ],
                    ),
                  );
                },
              );
      },
    );
  }

  Widget _buildGroupedList({
    required TaskListScope scope,
    required List<Task> tasks,
    required List<Section> sections,
    required LocalDate today,
    required bool isDesktop,
    required Widget Function(Task) tileBuilder,
  }) {
    final padding = EdgeInsets.symmetric(
      horizontal: isDesktop ? 24 : 12,
      vertical: 14,
    );

    if (scope.kind == TaskScopeKind.upcoming) {
      final byDate = <String, List<Task>>{};
      for (final t in tasks) {
        final key = t.scheduledDate ?? t.deadline ?? '9999-12-31';
        byDate.putIfAbsent(key, () => <Task>[]).add(t);
      }
      final sortedKeys = byDate.keys.toList()..sort();
      final itemBuilders = <Widget Function()>[
        for (final key in sortedKeys) ...<Widget Function()>[
          () => _GroupHeader(
                title: LocalDate.tryParse(key)?.formatFullRussian() ??
                    'Без даты',
                count: byDate[key]!.length,
              ),
          for (final t in byDate[key]!) () => tileBuilder(t),
          () => const SizedBox(height: 12),
        ],
      ];
      return ListView.builder(
        padding: padding,
        itemCount: itemBuilders.length,
        itemBuilder: (_, idx) => itemBuilders[idx](),
      );
    }

    if (scope.kind == TaskScopeKind.project && scope.targetId != null) {
      final projectSections =
          sections.where((s) => s.projectId == scope.targetId).toList();
      final unsectioned =
          tasks.where((t) => t.sectionId == null).toList();

      final itemBuilders = <Widget Function()>[
        if (unsectioned.isNotEmpty) ...<Widget Function()>[
          for (final t in unsectioned) () => tileBuilder(t),
          () => const SizedBox(height: 12),
        ],
        for (final sec in projectSections) ...<Widget Function()>[
          () => _GroupHeader(
                title: sec.name,
                count: tasks.where((t) => t.sectionId == sec.id).length,
                onDelete: () async {
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: 'Удалить секцию «${sec.name}»?',
                    message:
                        'Секция будет удалена, задачи внутри неё останутся в проекте без секции.',
                  );
                  if (!confirmed) return;
                  await ref.read(taskRepositoryProvider).deleteSection(sec.id);
                },
              ),
          for (final t in tasks.where((t) => t.sectionId == sec.id))
            () => tileBuilder(t),
          () => const SizedBox(height: 12),
        ],
      ];

      return ListView.builder(
        padding: padding,
        itemCount: itemBuilders.length,
        itemBuilder: (_, idx) => itemBuilders[idx](),
      );
    }

    return ListView.builder(
      padding: padding,
      itemCount: tasks.length,
      itemBuilder: (_, index) => tileBuilder(tasks[index]),
    );
  }

  List<Task> _filterByOrgScope(
    List<Task> allTasks,
    TaskListScope scope, {
    required Map<String, Project> projectById,
    required LocalDate today,
  }) {
    return switch (scope.kind) {
      TaskScopeKind.inbox =>
        allTasks.where(TaskViewPredicates.isInbox).toList(),
      TaskScopeKind.upcoming => allTasks
          .where(
            (t) =>
                TaskViewPredicates.isOverdue(t, today) ||
                TaskViewPredicates.isUpcoming(t, today),
          )
          .toList(),
      TaskScopeKind.area => allTasks
          .where(
            (t) =>
                t.areaId == scope.targetId ||
                (t.projectId != null &&
                    projectById[t.projectId]?.areaId == scope.targetId),
          )
          .toList(),
      TaskScopeKind.project =>
        allTasks.where((t) => t.projectId == scope.targetId).toList(),
      TaskScopeKind.all => allTasks,
    };
  }

  List<Task> _filterByScope({
    required List<Task> allTasks,
    required TaskListScope scope,
    required Map<String, Project> projectById,
    required LocalDate today,
    required bool showCompleted,
  }) {
    final filtered = allTasks.where((t) {
      final closed = TaskStatus.fromValue(t.status).isClosed;
      if (!showCompleted && closed) return false;
      if (!showCompleted &&
          t.isEvent &&
          TaskViewPredicates.isEventExpired(t)) {
        return false;
      }

      return switch (scope.kind) {
        TaskScopeKind.inbox => TaskViewPredicates.isInbox(t),
        TaskScopeKind.upcoming =>
          TaskViewPredicates.isOverdue(t, today) ||
              TaskViewPredicates.isUpcoming(t, today),
        TaskScopeKind.all => true,
        TaskScopeKind.area => t.areaId == scope.targetId ||
            (t.projectId != null &&
                projectById[t.projectId]?.areaId == scope.targetId),
        TaskScopeKind.project => t.projectId == scope.targetId,
      };
    }).toList();

    filtered.sort((a, b) {
      final aClosed = TaskStatus.fromValue(a.status).isClosed;
      final bClosed = TaskStatus.fromValue(b.status).isClosed;
      if (aClosed != bClosed) return aClosed ? 1 : -1;
      return a.sortOrder.compareTo(b.sortOrder);
    });
    return filtered;
  }

  String _scopeTitle(
    TaskListScope scope,
    Map<String, Area> areas,
    Map<String, Project> projects,
  ) {
    return switch (scope.kind) {
      TaskScopeKind.inbox => 'Входящие',
      TaskScopeKind.upcoming => 'Предстоящие',
      TaskScopeKind.all => 'Все задачи',
      TaskScopeKind.area => areas[scope.targetId]?.name ?? 'Сфера',
      TaskScopeKind.project => projects[scope.targetId]?.name ?? 'Проект',
    };
  }
}

class _ViewModeBar extends StatelessWidget {
  final List<TaskViewMode> modes;
  final TaskViewMode current;
  final bool compactMobile;
  final ValueChanged<TaskViewMode> onSelect;
  final void Function(TaskViewMode dragged, TaskViewMode target) onReorder;

  const _ViewModeBar({
    required this.modes,
    required this.current,
    required this.compactMobile,
    required this.onSelect,
    required this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final barHeight = compactMobile ? 42.0 : AppSpacing.controlHeightSm;
    return Container(
      constraints: BoxConstraints(minHeight: barHeight),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.isLight ? c.bgSurface2 : c.bgSurface1,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: compactMobile ? MainAxisSize.max : MainAxisSize.min,
        children: <Widget>[
          for (final mode in modes)
            Builder(
              builder: (_) {
                final child = DragTarget<TaskViewMode>(
                  onWillAcceptWithDetails: (details) => details.data != mode,
                  onAcceptWithDetails: (details) =>
                      onReorder(details.data, mode),
                  builder: (ctx, candidateData, _) {
                    final tab = AnimatedContainer(
                      duration: AppSpacing.anim(context),
                      curve: AppSpacing.animCurve,
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(
                        horizontal: compactMobile ? 4 : 10,
                      ),
                      decoration: BoxDecoration(
                        color: candidateData.isNotEmpty
                            ? c.accentPrimary.withValues(alpha: 0.16)
                            : (current == mode
                                ? (c.isLight ? c.bgCanvas : c.bgSurface3)
                                : c.bgSurface3.withValues(alpha: 0)),
                        borderRadius: BorderRadius.circular(6),
                        border: current == mode &&
                                candidateData.isEmpty &&
                                c.isLight
                            ? Border.all(color: c.borderSubtle, width: 1)
                            : null,
                      ),
                      child: Text(
                        mode.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: compactMobile ? 11.5 : 12.0,
                          color:
                              current == mode ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                    );
                    return LongPressDraggable<TaskViewMode>(
                      data: mode,
                      delay: PlatformInfo.isMobile
                          ? const Duration(milliseconds: 520)
                          : const Duration(milliseconds: 280),
                      onDragStarted: () => HapticFeedback.selectionClick(),
                      feedback: Material(
                        color: Colors.transparent,
                        child: Container(
                          height: barHeight - 4,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: c.bgSurface3,
                            borderRadius: BorderRadius.circular(6),
                            border:
                                Border.all(color: c.accentPrimary, width: 1),
                          ),
                          child: Text(
                            mode.label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTypography.meta(c)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                      ),
                      childWhenDragging: Opacity(opacity: 0.35, child: tab),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(mode),
                        child: tab,
                      ),
                    );
                  },
                );
                return compactMobile ? Expanded(child: child) : child;
              },
            ),
        ],
      ),
    );
  }
}

class _ScopeReorderDialog extends ConsumerWidget {
  final int inboxCount;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;

  const _ScopeReorderDialog({
    required this.inboxCount,
    required this.areaById,
    required this.projectById,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final scope = ref.watch(taskListScopeProvider);
    final uiPrefs = ref.watch(uiPrefsProvider);
    final orderedKeys = uiPrefs.resolvedScopeKeys(
      areaIds: areaById.keys,
      projectIds: projectById.keys,
    );

    ({String label, Color? dotColor, TaskListScope target, int? count})?
        resolveKey(String key) {
      if (key == 'upcoming') {
        return (
          label: 'Предстоящие',
          dotColor: null,
          target: const TaskListScope.upcoming(),
          count: null,
        );
      }
      if (key == 'inbox') {
        return (
          label: 'Входящие',
          dotColor: null,
          target: const TaskListScope.inbox(),
          count: inboxCount > 0 ? inboxCount : null,
        );
      }
      if (key == 'all') {
        return (
          label: 'Все',
          dotColor: null,
          target: const TaskListScope.all(),
          count: null,
        );
      }
      if (key.startsWith('area:')) {
        final area = areaById[key.substring(5)];
        if (area == null) return null;
        return (
          label: area.name,
          dotColor: c.dotColor(area.colorToken),
          target: TaskListScope.area(area.id),
          count: null,
        );
      }
      if (key.startsWith('project:')) {
        final proj = projectById[key.substring(8)];
        if (proj == null) return null;
        return (
          label: proj.name,
          dotColor: c.dotColor(proj.colorToken),
          target: TaskListScope.project(proj.id),
          count: null,
        );
      }
      return null;
    }

    final visibleKeys = orderedKeys.where((k) => resolveKey(k) != null).toList();

    return Dialog(
      insetPadding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 20)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 420,
          maxHeight: 520,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Разделы задач',
                          style: AppTypography.screenTitle(c)
                              .copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Зажмите строку или используйте стрелки',
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11.5,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Закрыть',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  itemCount: visibleKeys.length,
                  onReorderItem: (oldIndex, newIndex) {
                    final draggedKey = visibleKeys[oldIndex];
                    final targetKey = visibleKeys[newIndex];
                    if (draggedKey == targetKey) return;
                    ref
                        .read(uiPrefsProvider.notifier)
                        .reorderGlobalScope(draggedKey, targetKey, visibleKeys);
                  },
                  itemBuilder: (ctx, idx) {
                    final key = visibleKeys[idx];
                    final item = resolveKey(key)!;
                    final selected = scope == item.target;
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey<String>(key),
                      index: idx,
                      child: InkWell(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusControl),
                        onTap: () {
                          ref
                              .read(taskListScopeProvider.notifier)
                              .setScope(item.target);
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: selected
                                ? c.selectedSurface
                                : c.controlSurface,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusControl),
                            border: Border.all(
                              color:
                                  selected ? c.accentPrimary : c.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.drag_indicator_rounded,
                                size: 16,
                                color: c.textMuted,
                              ),
                              const SizedBox(width: 8),
                              if (item.dotColor != null) ...<Widget>[
                                ColorDot(color: item.dotColor!, size: 7),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyDesktop(c).copyWith(
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                              if (item.count != null) ...<Widget>[
                                Text(
                                  '${item.count}',
                                  style: AppTypography.meta(c).copyWith(
                                    color: c.accentPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              if (selected)
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: c.accentPrimary,
                                ),
                              const SizedBox(width: 4),
                              AppIconButton(
                                icon: Icons.keyboard_arrow_up_rounded,
                                tooltip: 'Переместить выше',
                                size: 28,
                                iconSize: 16,
                                onPressed: idx > 0
                                    ? () => ref
                                        .read(uiPrefsProvider.notifier)
                                        .reorderGlobalScope(
                                          key,
                                          visibleKeys[idx - 1],
                                          visibleKeys,
                                        )
                                    : null,
                              ),
                              const SizedBox(width: 4),
                              AppIconButton(
                                icon: Icons.keyboard_arrow_down_rounded,
                                tooltip: 'Переместить ниже',
                                size: 28,
                                iconSize: 16,
                                onPressed: idx + 1 < visibleKeys.length
                                    ? () => ref
                                        .read(uiPrefsProvider.notifier)
                                        .reorderGlobalScope(
                                          key,
                                          visibleKeys[idx + 1],
                                          visibleKeys,
                                        )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final int count;
  final VoidCallback? onDelete;

  const _GroupHeader({
    required this.title,
    required this.count,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Row(
        children: <Widget>[
          Text(title, style: AppTypography.sectionTitle(c)),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.meta(c).copyWith(color: c.textMuted),
          ),
          if (onDelete != null) ...<Widget>[
            const Spacer(),
            IconButton(
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline_rounded, size: 15, color: c.textMuted),
              tooltip: 'Удалить секцию',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            ),
          ],
        ],
      ),
    );
  }
}
