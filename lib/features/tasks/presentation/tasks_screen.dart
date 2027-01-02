import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/shell/quick_capture_dialog.dart';
import '../../../app/shell/resizable_inspector_panel.dart';
import '../../../app/state/ui_prefs_provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../../data/sync/sync_providers.dart';
import '../../../platform/platform_info.dart';
import '../../dynamics/dynamics_models.dart';
import '../../dynamics/presentation/scope_dynamics_screen.dart';
import '../../goals/presentation/goals_providers.dart';
import '../../habits/presentation/habits_providers.dart';
import '../../multiwork/multiwork_models.dart';
import '../../multiwork/multiwork_providers.dart';
import '../../multiwork/multiwork_repository.dart';
import '../../multiwork/project_notification_settings_dialog.dart';
import '../domain/task_models.dart';
import 'tasks_providers.dart';
import 'views/task_calendar_view.dart';
import 'views/task_kanban_view.dart';
import 'views/task_table_view.dart';
import 'views/task_view_shared.dart';
import 'widgets/bulk_action_bar.dart';
import 'widgets/bulk_task_editor.dart';
import 'widgets/project_area_dialogs.dart';
import 'widgets/project_filter_panel.dart';
import 'widgets/task_detail_panel.dart';
import 'widgets/task_row.dart';

const String _unsectionedKey = '__none__';

/// Tasks workspace ("Задачи") with Inbox, Upcoming, Areas, Projects (sectioned
/// List with drag-and-drop & filters), Kanban, Calendar, Table, Bulk selection,
/// and Scope Dynamics (§1, §2, §4, §5, §6).
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  Timer? _clockRefreshTimer;
  final LayerLink _filterLayerLink = LayerLink();
  bool _isFilterPopoverOpen = false;
  bool _isBulkEditing = false;
  bool _canShowSideInspector = false;

  /// Active Dynamics overlay scope; null means normal Tasks workspace.
  DynamicsScopeKey? _activeDynamicsScope;

  /// Tracks scope/view changes so selection resets cleanly.
  TaskListScope? _lastScope;
  TaskViewMode? _lastViewMode;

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
    if (_activeDynamicsScope != null) {
      // Best-effort reset if unmounted while Dynamics was open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          ref.read(isDynamicsActiveProvider.notifier).setActive(false);
        } catch (_) {}
      });
    }
    super.dispose();
  }

  void _openDynamics(DynamicsScopeKey scopeKey) {
    setState(() => _activeDynamicsScope = scopeKey);
    ref.read(isDynamicsActiveProvider.notifier).setActive(true);
  }

  void _closeDynamics() {
    if (_activeDynamicsScope == null) return;
    setState(() => _activeDynamicsScope = null);
    ref.read(isDynamicsActiveProvider.notifier).setActive(false);
  }

  void _setBulkEditing(bool editing) {
    if (_isBulkEditing == editing) return;
    setState(() => _isBulkEditing = editing);
    ref.read(taskSelectionControllerProvider.notifier).setFrozen(editing);
    if (editing) {
      // Suspend single-detail presentation while bulk editing (§2).
      ref.read(selectedTaskIdProvider.notifier).select(null);
    }
  }

  void _clearSelection() {
    _setBulkEditing(false);
    ref.read(taskSelectionControllerProvider.notifier).clear();
  }

  void _toggleSectionCollapsed(String scopeKey, String sectionKey) {
    ref.read(collapsedSectionsProvider.notifier).toggle(scopeKey, sectionKey);
  }

  void _setSectionCollapsed(
    String scopeKey,
    String sectionKey,
    bool collapsed,
  ) {
    ref
        .read(collapsedSectionsProvider.notifier)
        .setCollapsed(scopeKey, sectionKey, collapsed);
  }

  void _openTask(String taskId, bool canShowSideInspector) {
    if (canShowSideInspector) {
      ref.read(selectedTaskIdProvider.notifier).select(taskId);
    } else if (MediaQuery.sizeOf(context).width >=
            AppSpacing.desktopBreakpoint ||
        PlatformInfo.isWindows) {
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    } else {
      openTaskDetailObsidian(context, taskId: taskId);
    }
  }

  void _openTaskFullScreen(String taskId, bool canShowSideInspector) {
    if (canShowSideInspector) {
      ref.read(selectedTaskIdProvider.notifier).select(taskId);
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    } else if (MediaQuery.sizeOf(context).width >=
            AppSpacing.desktopBreakpoint ||
        PlatformInfo.isWindows) {
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    } else {
      openTaskDetailObsidian(context, taskId: taskId);
    }
  }

  bool _isTypingInEditableText() {
    final primaryFocus = FocusManager.instance.primaryFocus;
    final ctx = primaryFocus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Future<void> _openScopedQuickCapture({
    required TaskListScope scope,
    required Map<String, Area> areaById,
    required Map<String, Project> projectById,
    required LocalDate today,
    String? projectIdOverride,
    String? sectionId,
    String? sectionName,
    LocalDate? dateOverride,
    String source = 'tasks_screen',
  }) async {
    final projectId = projectIdOverride ??
        (scope.kind == TaskScopeKind.project ? scope.targetId : null);
    final areaId = scope.kind == TaskScopeKind.area
        ? scope.targetId
        : (projectId != null ? projectById[projectId]?.areaId : null);
    final project = projectId != null ? projectById[projectId] : null;
    final area = areaId != null ? areaById[areaId] : null;

    await openUnifiedQuickCapture(
      context,
      ref,
      initialContext: CaptureContext(
        scheduledDate: dateOverride ??
            (scope.kind == TaskScopeKind.upcoming ? today : null),
        projectId: projectId,
        projectName: project?.name,
        areaId: areaId,
        areaName: area?.name,
        sectionId: sectionId,
        sectionName: sectionName,
        source: source,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scope = ref.watch(taskListScopeProvider);
    final viewMode = ref.watch(taskViewModeProvider);
    final selectedTaskId = ref.watch(selectedTaskIdProvider);
    final uiPrefs = ref.watch(uiPrefsProvider);
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final selectionState = ref.watch(taskSelectionControllerProvider);
    final isTableMode = viewMode == TaskViewMode.table;
    final selectionActive = isTableMode && selectionState.isActive;

    // Reset selection when switching scope or leaving Table view (multi-selection
    // is strictly Table-only per user feedback).
    if (_lastScope != null &&
        (_lastScope != scope || _lastViewMode != viewMode)) {
      if (_activeDynamicsScope != null && _lastScope != scope) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _closeDynamics();
        });
      }
      final leftTable =
          _lastViewMode == TaskViewMode.table && viewMode != TaskViewMode.table;
      final scopeChanged = _lastScope != scope;
      if ((leftTable || scopeChanged) &&
          (selectionState.isActive ||
              selectionState.visibleOrderedIds.isNotEmpty ||
              _isBulkEditing)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_isBulkEditing) setState(() => _isBulkEditing = false);
          ref
              .read(taskSelectionControllerProvider.notifier)
              .clear(restoreFocusToAnchor: false);
        });
      }
    }
    _lastScope = scope;
    _lastViewMode = viewMode;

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
    final activeArea =
        scope.kind == TaskScopeKind.area && scope.targetId != null
            ? areaById[scope.targetId]
            : null;
    final projectVisibleStatuses = activeProject != null
        ? ProjectStatusConfigHelper.parseVisibleStatuses(
            activeProject.visibleStatusesJson,
          )
        : null;
    final projectFilter = activeProject != null
        ? ref.watch(projectFilterForProvider(activeProject.id))
        : ProjectFilterConfig.empty;
    final areaFilter = activeArea != null
        ? ref.watch(areaFilterForProvider(activeArea.id))
        : ProjectFilterConfig.empty;
    final generalScopeFilter = (activeProject == null && activeArea == null)
        ? ref.watch(generalScopeFilterForProvider(scope.filterKey))
        : ProjectFilterConfig.empty;
    final scopeFilter = activeProject != null
        ? projectFilter
        : (activeArea != null ? areaFilter : generalScopeFilter);
    final effectiveShowCompleted = scopeFilter.hasStatusFamily
        ? true
        : scopeFilter.showCompleted;
    final projectAccess = activeProject != null
        ? ref.watch(projectAccessEvaluatorProvider(activeProject.id))
        : const MultiworkAccessEvaluator.solo();
    final projectMembers = activeProject != null && activeProject.isMultiwork
        ? (ref.watch(projectMembersProvider(activeProject.id)).asData?.value ??
            const <ProjectMemberModel>[])
        : const <ProjectMemberModel>[];
    final projectSections = activeProject != null
        ? (sections.where((s) => s.projectId == activeProject.id).toList()
          ..sort((a, b) {
            final cmp = a.sortOrder.compareTo(b.sortOrder);
            return cmp != 0 ? cmp : a.id.compareTo(b.id);
          }))
        : const <Section>[];
    final areaSections = activeArea != null
        ? ref.watch(areaSectionsProvider(activeArea.id))
        : const <Section>[];
    final nestedAreaProjects = activeArea != null
        ? (projects
            .where((p) => p.areaId == activeArea.id && p.deletedAt == null)
            .toList()
          ..sort((a, b) {
            final cmp = a.sortOrder.compareTo(b.sortOrder);
            return cmp != 0 ? cmp : a.id.compareTo(b.id);
          }))
        : const <Project>[];
    final customAreaSections = activeArea != null
        ? (sections
            .where(
              (s) =>
                  s.projectId == AreaSectionHelper.scopeKeyForArea(activeArea.id) &&
                  s.deletedAt == null,
            )
            .toList()
          ..sort((a, b) {
            final cmp = a.sortOrder.compareTo(b.sortOrder);
            return cmp != 0 ? cmp : a.id.compareTo(b.id);
          }))
        : const <Section>[];
    final collapseScopeKey = activeProject != null
        ? activeProject.id
        : (activeArea != null ? 'area:${activeArea.id}' : null);
    final activeCollapsedKeys = collapseScopeKey != null
        ? ref.watch(collapsedSectionsForProvider(collapseScopeKey))
        : const <String>{};
    final availableSectionKeys = activeProject != null
        ? projectSections.map((s) => s.id).toSet()
        : (activeArea != null
            ? areaSections.map((s) => s.id).toSet()
            : const <String>{});
    final allSectionsCollapsed = availableSectionKeys.isNotEmpty &&
        availableSectionKeys.every(activeCollapsedKeys.contains);
    final anySectionCollapsed =
        availableSectionKeys.any(activeCollapsedKeys.contains);

    // Canonical authorized + unified scope-filtered tasks (§4).
    final authorizedProjectTasks = activeProject != null
        ? ref.watch(authorizedFilteredProjectTasksProvider(activeProject.id))
        : const <Task>[];
    final filteredAreaTasks = activeArea != null
        ? ref.watch(filteredAreaTasksProvider(activeArea.id))
        : const <Task>[];
    final generalScopeOrgTasks = (activeProject == null && activeArea == null)
        ? _filterByOrgScope(
            allTasks,
            scope,
            projectById: projectById,
            today: today,
          )
        : const <Task>[];
    final filteredGeneralTasks = (activeProject == null && activeArea == null)
        ? generalScopeFilter.apply(
            generalScopeOrgTasks,
            tagIdsByTask: tagIdsByTask,
            today: today,
            autoUrgentDays: autoUrgentDays,
            showCompleted: effectiveShowCompleted,
          )
        : const <Task>[];

    List<Task> sortGeneralListTasks(List<Task> items) {
      final sorted = items
          .where(
            (t) =>
                effectiveShowCompleted ||
                !(t.isEvent && TaskViewPredicates.isEventExpired(t)),
          )
          .toList();
      sorted.sort((a, b) {
        final aClosed = TaskStatus.fromValue(a.status).isClosed;
        final bClosed = TaskStatus.fromValue(b.status).isClosed;
        if (aClosed != bClosed) return aClosed ? 1 : -1;
        if (!aClosed) {
          final aRisk = TaskViewPredicates.isOverdue(a, today) ||
              TaskUrgencyHelper.isAutoUrgent(
                a,
                today,
                thresholdDays: autoUrgentDays,
              );
          final bRisk = TaskViewPredicates.isOverdue(b, today) ||
              TaskUrgencyHelper.isAutoUrgent(
                b,
                today,
                thresholdDays: autoUrgentDays,
              );
          if (aRisk != bRisk) return aRisk ? -1 : 1;
        }
        return a.sortOrder.compareTo(b.sortOrder);
      });
      return sorted;
    }

    final scopedTasks = activeProject != null
        ? authorizedProjectTasks
        : (activeArea != null
            ? filteredAreaTasks
            : sortGeneralListTasks(filteredGeneralTasks));

    final kanbanTasks = activeProject != null
        ? authorizedProjectTasks
        : (activeArea != null
            ? filteredAreaTasks
            : sortGeneralListTasks(filteredGeneralTasks))
            .where(
              (t) =>
                  (TaskStatus.fromValue(t.status) != TaskStatus.cancelled ||
                      (projectVisibleStatuses?.contains(TaskStatus.cancelled) ??
                          false) ||
                      scopeFilter.statuses.contains(TaskStatus.cancelled)) &&
                  (effectiveShowCompleted ||
                      scopeFilter.hasStatusFamily ||
                      !(t.isEvent && TaskViewPredicates.isEventExpired(t))),
            )
            .toList();

    final globalOrOrgTasks = activeProject != null
        ? authorizedProjectTasks
        : (activeArea != null ? filteredAreaTasks : filteredGeneralTasks);

    final isKanbanBySection =
        activeProject != null && uiPrefs.kanbanGrouping == 'bySection';

    final visibleKanbanCount = activeProject != null &&
            projectVisibleStatuses != null &&
            !isKanbanBySection
        ? kanbanTasks
            .where(
              (t) =>
                  projectVisibleStatuses
                      .contains(TaskStatus.fromValue(t.status)) ||
                  projectFilter.statuses.contains(TaskStatus.fromValue(t.status)),
            )
            .length
        : kanbanTasks.length;

    final calendarVisibleCount = globalOrOrgTasks.length;
    final tableVisibleCount = (() {
      final q = uiPrefs.tableFilterConfig.searchQuery.trim().toLowerCase();
      if (q.isEmpty) return globalOrOrgTasks.length;
      return globalOrOrgTasks
          .where(
            (t) =>
                t.title.toLowerCase().contains(q) ||
                (t.descriptionMd ?? '').toLowerCase().contains(q),
          )
          .length;
    })();

    final activeViewCount = switch (viewMode) {
      TaskViewMode.list => scopedTasks.length,
      TaskViewMode.kanban => visibleKanbanCount,
      TaskViewMode.calendar => calendarVisibleCount,
      TaskViewMode.table => tableVisibleCount,
    };

    final scopeTitle = _scopeTitle(scope, areaById, projectById);
    final repo = ref.read(taskRepositoryProvider);
    final orderedModes = uiPrefs.resolvedViewModeOrder;

    final bool canOpenDynamics =
        (activeProject != null || activeArea != null);
    final DynamicsScopeKey? dynamicsScopeKey = activeProject != null
        ? DynamicsScopeKey.project(activeProject.id)
        : (activeArea != null ? DynamicsScopeKey.area(activeArea.id) : null);

    // If Dynamics is open, show it cleanly over the work area (preserving
    // underlying scroll/filters/view/inspector state in Offstage or Stack).
    if (_activeDynamicsScope != null) {
      final dynKey = _activeDynamicsScope!;
      final dynName = dynKey.kind == DynamicsScopeKind.project
          ? (projectById[dynKey.scopeId]?.name ?? 'Проект')
          : (areaById[dynKey.scopeId]?.name ?? 'Сфера');
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeDynamics();
        },
        child: Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.escape): _CloseDynamicsIntent(),
            SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
                _CloseDynamicsIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              _CloseDynamicsIntent: CallbackAction<_CloseDynamicsIntent>(
                onInvoke: (_) {
                  _closeDynamics();
                  return null;
                },
              ),
            },
            child: ScopeDynamicsScreen(
              scopeKey: dynKey,
              scopeName: dynName,
              onBack: _closeDynamics,
            ),
          ),
        ),
      );
    }

    // Selected task models for BulkActionBar / BulkTaskEditor
    final selectedTasks = selectionState.selectedTasksInOrder(allTasks);
    if (_isBulkEditing && selectedTasks.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setBulkEditing(false);
      });
    }

    // Helper for moving tasks between/within project sections (shared by drag & menu)
    Future<void> moveTaskToSection({
      required Task task,
      required String? targetSectionId,
      required List<Task> targetSectionTasks,
      required int insertIndex,
    }) async {
      if (activeProject == null) return;
      if (task.projectId != activeProject.id) return;
      if (!projectAccess.canEdit) return;

      final withoutDragged =
          targetSectionTasks.where((t) => t.id != task.id).toList();
      final clamped = insertIndex.clamp(0, withoutDragged.length);
      final prevOrder =
          clamped > 0 ? withoutDragged[clamped - 1].sortOrder : null;
      final nextOrder = clamped < withoutDragged.length
          ? withoutDragged[clamped].sortOrder
          : null;
      final newSortOrder = TaskViewHelpers.safeSortOrderBetween(
        prevOrder,
        nextOrder,
      );

      try {
        await repo.reorderTask(
          taskId: task.id,
          newSortOrder: newSortOrder,
          sectionId: targetSectionId,
          updateSectionId: true,
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Не удалось переместить задачу')),
        );
      }
    }

    Future<void> moveTaskToAreaSection({
      required Task task,
      required String? targetProjectId,
      required String? targetCustomSectionId,
      required List<Task> targetList,
      required int insertIndex,
    }) async {
      if (activeArea == null) return;
      final withoutDragged = targetList.where((t) => t.id != task.id).toList();
      final clamped = insertIndex.clamp(0, withoutDragged.length);
      final prevOrder =
          clamped > 0 ? withoutDragged[clamped - 1].sortOrder : null;
      final nextOrder = clamped < withoutDragged.length
          ? withoutDragged[clamped].sortOrder
          : null;
      final newSortOrder = TaskViewHelpers.safeSortOrderBetween(
        prevOrder,
        nextOrder,
      );

      try {
        await repo.reorderTask(
          taskId: task.id,
          newSortOrder: newSortOrder,
          sectionId: targetProjectId != null ? null : targetCustomSectionId,
          updateSectionId: true,
          extraFields: <String, Object?>{
            'projectId': targetProjectId,
            'areaId': activeArea.id,
          },
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Не удалось переместить задачу')),
        );
      }
    }

    Future<void> openMoveToSectionMenu(Task task) async {
      if (activeProject == null || !projectAccess.canEdit) return;
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: c.cardSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusModal),
          ),
        ),
        builder: (sheetCtx) {
          final sc = sheetCtx.colors;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Переместить в секцию',
                    style: AppTypography.sectionTitle(sc).copyWith(
                      fontSize: 15,
                      color: sc.textPrimary,
                    ),
                  ),
                ),
                Divider(height: 1, color: sc.borderSubtle),
                ListTile(
                  leading: Icon(
                    task.sectionId == null
                        ? Icons.check_rounded
                        : Icons.inbox_outlined,
                    size: 18,
                    color: task.sectionId == null
                        ? sc.accentPrimary
                        : sc.textSecondary,
                  ),
                  title: Text('Без секции', style: AppTypography.bodyDesktop(sc)),
                  onTap: () => Navigator.of(sheetCtx).pop(_unsectionedKey),
                ),
                for (final sec in projectSections)
                  ListTile(
                    leading: Icon(
                      task.sectionId == sec.id
                          ? Icons.check_rounded
                          : Icons.view_list_rounded,
                      size: 18,
                      color: task.sectionId == sec.id
                          ? sc.accentPrimary
                          : sc.textSecondary,
                    ),
                    title: Text(sec.name, style: AppTypography.bodyDesktop(sc)),
                    onTap: () => Navigator.of(sheetCtx).pop(sec.id),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );
      if (choice == null || !mounted) return;
      final targetSecId = choice == _unsectionedKey ? null : choice;
      final destTasks = scopedTasks
          .where((t) => targetSecId == null
              ? (t.sectionId == null ||
                  !projectSections.any((s) => s.id == t.sectionId))
              : t.sectionId == targetSecId)
          .toList()
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
      await moveTaskToSection(
        task: task,
        targetSectionId: targetSecId,
        targetSectionTasks: destTasks,
        insertIndex: destTasks.length,
      );
    }

    Widget buildTaskTile(
      Task t, {
      List<Task>? sectionTasks,
      int? indexInSection,
    }) {
      final subs = subtasksByTask[t.id] ?? const <Subtask>[];
      final canMoveUp = activeProject != null &&
          projectAccess.canEdit &&
          sectionTasks != null &&
          indexInSection != null &&
          indexInSection > 0;
      final canMoveDown = activeProject != null &&
          projectAccess.canEdit &&
          sectionTasks != null &&
          indexInSection != null &&
          indexInSection + 1 < sectionTasks.length;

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
        hideScheduledDateIf: scope.kind != TaskScopeKind.inbox &&
                scopeFilter.groupByDate
            ? LocalDate.tryParse(t.scheduledDate)
            : null,
        onToggleComplete: activeProject != null && !projectAccess.canEdit
            ? null
            : () => repo.toggleTaskCompletion(t, today: today),
        onTap: () => _openTask(t.id, _canShowSideInspector),
        onDoubleTap: _canShowSideInspector
            ? () => _openTaskFullScreen(t.id, _canShowSideInspector)
            : null,
        onMoveToSection: activeProject != null && projectAccess.canEdit
            ? () => openMoveToSectionMenu(t)
            : null,
        onMoveUp: canMoveUp
            ? () => moveTaskToSection(
                  task: t,
                  targetSectionId: t.sectionId,
                  targetSectionTasks: sectionTasks,
                  insertIndex: indexInSection - 1,
                )
            : null,
        onMoveDown: canMoveDown
            ? () => moveTaskToSection(
                  task: t,
                  targetSectionId: t.sectionId,
                  targetSectionTasks: sectionTasks,
                  insertIndex: indexInSection + 2,
                )
            : null,
        onDelete: activeProject != null && !projectAccess.canDelete
            ? null
            : () async {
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

    Future<void> createSectionPrompt() {
      if (activeProject != null && !projectAccess.canManageSections) {
        return Future<void>.value();
      }
      return showCreateSectionDialog(
        context,
        onSubmit: (name) async {
          final targetKey = activeArea != null
              ? AreaSectionHelper.scopeKeyForArea(activeArea.id)
              : scope.targetId!;
          await repo.createSection(projectId: targetKey, name: name);
        },
      );
    }

    Future<void> renameSectionPrompt(Section section) {
      if (activeProject != null && !projectAccess.canManageSections) {
        return Future<void>.value();
      }
      return showRenameSectionDialog(
        context,
        initialName: section.name,
        onSubmit: (newName) => repo.renameSection(section.id, newName),
      );
    }

    Future<void> deleteSectionPrompt(Section section) async {
      if (activeProject != null && !projectAccess.canManageSections) return;
      final deleteMsg = activeArea != null
          ? 'Задачи останутся в сфере без секции'
          : 'Задачи останутся в проекте без секции';
      final confirmed = await showConfirmDeleteDialog(
        context,
        title: 'Удалить секцию «${section.name}»?',
        message: deleteMsg,
      );
      if (!confirmed || !mounted) return;
      await repo.deleteSection(section.id);
      if (collapseScopeKey != null) {
        ref
            .read(collapsedSectionsProvider.notifier)
            .setCollapsed(collapseScopeKey, section.id, false);
      }
    }

    Future<void> editAreaPrompt() async {
      final area = areaById[scope.targetId];
      if (area == null) return;
      await showEditAreaDialog(
        context,
        area: area,
        onSubmit: (name, color) =>
            repo.updateArea(area.id, name: name, colorToken: color),
      );
    }

    Future<void> manageSections() async {
      final targetKey = activeArea != null
          ? AreaSectionHelper.scopeKeyForArea(activeArea.id)
          : scope.targetId;
      if (targetKey == null) return;
      final canManage = activeArea != null || projectAccess.canManageSections;
      final localSections =
          sections.where((s) => s.projectId == targetKey).toList();
      final dialogTitle =
          activeArea != null ? 'Секции сферы' : 'Секции проекта';
      final deleteMsg = activeArea != null
          ? 'Задачи останутся в сфере без секции'
          : 'Задачи останутся в проекте без секции';
      await showManageSectionsDialog(
        context,
        title: dialogTitle,
        deleteMessage: deleteMsg,
        initialSections: localSections,
        canManage: canManage,
        onRename: (sectionId, newName) async {
          if (activeProject != null && !projectAccess.canManageSections) return;
          await repo.renameSection(sectionId, newName);
        },
        onReorder: (orderedIds) async {
          if (activeProject != null && !projectAccess.canManageSections) return;
          await repo.reorderSections(orderedIds);
        },
        onDelete: (sectionId) async {
          if (activeProject != null && !projectAccess.canManageSections) return;
          await repo.deleteSection(sectionId);
          if (collapseScopeKey != null) {
            ref
                .read(collapsedSectionsProvider.notifier)
                .setCollapsed(collapseScopeKey, sectionId, false);
          }
        },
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
      ref.read(collapsedSectionsProvider.notifier).expandAll('area:$areaId');
      await repo.deleteArea(areaId);
    }

    Future<void> deleteProjectPrompt() async {
      final projectId = scope.targetId!;
      final proj = projectById[projectId];
      final projName = proj?.name ?? 'Проект';
      final isMemberOnly =
          proj != null && MultiworkRepository.isNonOwnerMember(proj);
      final confirmed = await showConfirmDeleteDialog(
        context,
        title: isMemberOnly
            ? 'Удалить проект «$projName» только у вас?'
            : 'Удалить проект «$projName»?',
        message: isMemberOnly
            ? 'Проект и его задачи будут удалены только на этом устройстве. Он останется у владельца и других участников.'
            : 'Проект и его секции будут удалены. Задачи сохранятся во Входящих/без проекта.',
      );
      if (!confirmed || !mounted) return;
      ref
          .read(taskListScopeProvider.notifier)
          .setScope(const TaskListScope.inbox());
      ref.read(uiPrefsProvider.notifier).removeScopeKey('project:$projectId');
      ref.read(collapsedSectionsProvider.notifier).expandAll(projectId);
      if (isMemberOnly) {
        await ref
            .read(multiworkRepositoryProvider)
            .removeProjectLocally(projectId);
      } else {
        await repo.deleteProject(projectId);
      }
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

    Future<void> openScopeFilters() async {
      if (activeProject != null) {
        setState(() => _isFilterPopoverOpen = true);
        final rawProjectTasks = allTasks
            .where((t) => t.projectId == activeProject.id)
            .toList(growable: false);
        final initialProjectFilter = viewMode == TaskViewMode.kanban
            ? projectFilter.copyWith(groupBySections: isKanbanBySection)
            : projectFilter;
        final result = await showProjectFilterPanel(
          context: context,
          layerLink: _filterLayerLink,
          isDesktop: isDesktop,
          initialConfig: initialProjectFilter,
          projectSections: projectSections,
          tags: tags,
          showListGroupingToggles: !isTableMode,
          projectTasks: rawProjectTasks,
          tagIdsByTask: tagIdsByTask,
          today: today,
          autoUrgentDays: autoUrgentDays,
          showCompleted: scopeFilter.showCompleted,
          isMultiwork: activeProject.isMultiwork,
          members: projectMembers,
          accessEvaluator: projectAccess,
        );
        if (!mounted) return;
        setState(() => _isFilterPopoverOpen = false);
        if (result != null) {
          if (viewMode == TaskViewMode.kanban) {
            ref.read(uiPrefsProvider.notifier).setKanbanGrouping(
                  result.groupBySections ? 'bySection' : 'byStatus',
                );
            ref.read(projectFiltersProvider.notifier).setFor(
                  activeProject.id,
                  result.copyWith(
                    groupBySections: projectFilter.groupBySections,
                  ),
                );
          } else {
            ref
                .read(projectFiltersProvider.notifier)
                .setFor(activeProject.id, result);
          }
        }
        return;
      }
      if (activeArea != null) {
        setState(() => _isFilterPopoverOpen = true);
        final nestedProjectIds =
            nestedAreaProjects.map((p) => p.id).toSet();
        final customSectionIds =
            customAreaSections.map((s) => s.id).toSet();
        final rawAreaTasks = allTasks
            .where(
              (t) =>
                  t.areaId == activeArea.id ||
                  (t.projectId != null &&
                      nestedProjectIds.contains(t.projectId)),
            )
            .toList(growable: false);
        final result = await showProjectFilterPanel(
          context: context,
          layerLink: _filterLayerLink,
          isDesktop: isDesktop,
          initialConfig: areaFilter,
          projectSections: areaSections,
          tags: tags,
          showListGroupingToggles: !isTableMode,
          projectTasks: rawAreaTasks,
          tagIdsByTask: tagIdsByTask,
          today: today,
          autoUrgentDays: autoUrgentDays,
          showCompleted: scopeFilter.showCompleted,
          isMultiwork: false,
          members: const <ProjectMemberModel>[],
          accessEvaluator: const MultiworkAccessEvaluator.solo(),
          sectionIdResolver: (t) => AreaSectionHelper.resolveTaskSectionId(
            t,
            validProjectIds: nestedProjectIds,
            validCustomSectionIds: customSectionIds,
          ),
          preserveSectionOrder: true,
        );
        if (!mounted) return;
        setState(() => _isFilterPopoverOpen = false);
        if (result != null) {
          ref
              .read(areaFiltersProvider.notifier)
              .setFor(activeArea.id, result);
        }
        return;
      }

      // General scopes (inbox / upcoming / all) share the exact same top-right filter panel.
      setState(() => _isFilterPopoverOpen = true);
      final result = await showProjectFilterPanel(
        context: context,
        layerLink: _filterLayerLink,
        isDesktop: isDesktop,
        initialConfig: generalScopeFilter,
        projectSections: const <Section>[],
        tags: tags,
        areas: areas,
        projects: projects,
        showScopeFilters: true,
        showSectionDisplayToggles: false,
        showDateGroupingToggle: scope.kind != TaskScopeKind.inbox,
        showListGroupingToggles: !isTableMode,
        projectTasks: generalScopeOrgTasks,
        tagIdsByTask: tagIdsByTask,
        today: today,
        autoUrgentDays: autoUrgentDays,
        showCompleted: generalScopeFilter.showCompleted,
        isMultiwork: false,
        members: const <ProjectMemberModel>[],
        accessEvaluator: const MultiworkAccessEvaluator.solo(),
      );
      if (!mounted) return;
      setState(() => _isFilterPopoverOpen = false);
      if (result != null) {
        ref
            .read(generalScopeFiltersProvider.notifier)
            .setFor(scope.filterKey, result);
      }
    }

    void handleViewAction(String value) {
      if (value.startsWith('status:') &&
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
          visibleStatusesJson: ProjectStatusConfigHelper.encodeVisibleStatuses(
            next,
          ),
          updateVisibleStatuses: true,
        );
      }
    }

    // Notice: "Показывать готовые" and "Отображать по секциям" live in Filters.
    final viewMenuItems = <PopupMenuEntry<String>>[
      if (activeProject != null && viewMode == TaskViewMode.kanban)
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
                Text(st.label, style: AppTypography.bodyDesktop(c)),
              ],
            ),
          ),
    ];

    final controlBoxSize = isDesktop
        ? AppSpacing.controlHeightSm
        : AppSpacing.touchTargetMobile;
    final controlGlyphSize = isDesktop ? 17.0 : 18.0;

    final moreMenuButton = AppPopupMenuButton<String>(
      color: c.bgSurface2,
      tooltip: 'Ещё',
      padding: EdgeInsets.zero,
      onSelected: (action) {
        if (action.startsWith('status:')) {
          handleViewAction(action);
          return;
        }
        switch (action) {
          case 'add_section':
            createSectionPrompt();
          case 'manage_sections':
            manageSections();
          case 'collapse_all_sections':
            if (collapseScopeKey != null && availableSectionKeys.isNotEmpty) {
              ref
                  .read(collapsedSectionsProvider.notifier)
                  .collapseAll(collapseScopeKey, availableSectionKeys);
            }
          case 'expand_all_sections':
            if (collapseScopeKey != null) {
              ref
                  .read(collapsedSectionsProvider.notifier)
                  .expandAll(collapseScopeKey);
            }
          case 'edit_area':
            editAreaPrompt();
          case 'edit_project':
            editProjectPrompt();
          case 'project_notifications':
            if (activeProject != null && activeProject.isMultiwork) {
              showProjectNotificationSettingsDialog(
                context,
                project: activeProject,
              );
            }
          case 'delete_area':
            deleteAreaPrompt();
          case 'delete_project':
            deleteProjectPrompt();
        }
      },
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        if (viewMenuItems.isNotEmpty) ...<PopupMenuEntry<String>>[
          ...viewMenuItems,
          if (activeProject != null || activeArea != null)
            const PopupMenuDivider(),
        ],
        if (activeProject != null)
          PopupMenuItem<String>(
            value: 'add_section',
            enabled: projectAccess.canManageSections,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Новая секция',
                  style: AppTypography.bodyDesktop(c).copyWith(
                    color: projectAccess.canManageSections
                        ? c.textPrimary
                        : c.textMuted,
                  ),
                ),
                if (!projectAccess.canManageSections) ...<Widget>[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Нет права «Управляет секциями»',
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (activeProject != null && projectSections.isNotEmpty) ...<PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            value: 'manage_sections',
            enabled: projectAccess.canManageSections,
            child: Text(
              'Секции проекта…',
              style: AppTypography.bodyDesktop(c).copyWith(
                color: projectAccess.canManageSections
                    ? c.textPrimary
                    : c.textMuted,
              ),
            ),
          ),
          PopupMenuItem<String>(
            value: 'collapse_all_sections',
            enabled: !allSectionsCollapsed,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.unfold_less_rounded,
                  size: 16,
                  color: !allSectionsCollapsed ? c.textSecondary : c.textMuted,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Свернуть все секции',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyDesktop(c).copyWith(
                      color: !allSectionsCollapsed ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'expand_all_sections',
            enabled: anySectionCollapsed,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.unfold_more_rounded,
                  size: 16,
                  color: anySectionCollapsed ? c.textSecondary : c.textMuted,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Развернуть все секции',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyDesktop(c).copyWith(
                      color: anySectionCollapsed ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (activeArea != null) ...<PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            value: 'add_section',
            child: Text('Новая секция', style: AppTypography.bodyDesktop(c)),
          ),
          if (customAreaSections.isNotEmpty)
            PopupMenuItem<String>(
              value: 'manage_sections',
              child: Text('Секции сферы…', style: AppTypography.bodyDesktop(c)),
            ),
          if (areaSections.isNotEmpty) ...<PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'collapse_all_sections',
              enabled: !allSectionsCollapsed,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.unfold_less_rounded,
                    size: 16,
                    color: !allSectionsCollapsed ? c.textSecondary : c.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Свернуть все секции',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyDesktop(c).copyWith(
                        color: !allSectionsCollapsed ? c.textPrimary : c.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'expand_all_sections',
              enabled: anySectionCollapsed,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 16,
                    color: anySectionCollapsed ? c.textSecondary : c.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Развернуть все секции',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyDesktop(c).copyWith(
                        color: anySectionCollapsed ? c.textPrimary : c.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'edit_area',
            child: Text('Изменить сферу', style: AppTypography.bodyDesktop(c)),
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
        if (activeProject != null) ...<PopupMenuEntry<String>>[
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'edit_project',
            child: Text(
              activeProject.isMultiwork ? 'Настройки проекта…' : 'Изменить проект',
              style: AppTypography.bodyDesktop(c),
            ),
          ),
          if (activeProject.isMultiwork)
            PopupMenuItem<String>(
              value: 'project_notifications',
              child: Text(
                'Уведомления…',
                style: AppTypography.bodyDesktop(c),
              ),
            ),
          PopupMenuItem<String>(
            value: 'delete_project',
            child: Text(
              MultiworkRepository.isNonOwnerMember(activeProject)
                  ? 'Удалить только у себя'
                  : 'Удалить проект',
              style: AppTypography.bodyDesktop(c)
                  .copyWith(color: c.semanticDanger),
            ),
          ),
        ],
      ],
      child: Semantics(
        button: true,
        label: 'Ещё',
        child: Container(
          width: controlBoxSize,
          height: controlBoxSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.isLight ? c.bgCanvas : c.bgSurface2,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(color: c.borderSubtle, width: 1),
          ),
          child: Icon(
            Icons.more_horiz_rounded,
            size: controlGlyphSize,
            color: c.textSecondary,
          ),
        ),
      ),
    );

    final trailingActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (canOpenDynamics && dynamicsScopeKey != null) ...<Widget>[
          AppIconButton(
            icon: Icons.show_chart_rounded,
            tooltip: 'Динамика',
            size: controlBoxSize,
            iconSize: controlGlyphSize,
            onPressed: () => _openDynamics(dynamicsScopeKey),
          ),
          const SizedBox(width: 6),
        ],
        ProjectFilterButton(
          layerLink: _filterLayerLink,
          activeFamilyCount: scopeFilter.activeFamilyCount,
          isOpen: _isFilterPopoverOpen,
          isDesktop: isDesktop,
          size: controlBoxSize,
          iconSize: controlGlyphSize,
          onPressed: openScopeFilters,
        ),
        if (activeProject != null || activeArea != null) ...<Widget>[
          const SizedBox(width: 6),
          moreMenuButton,
        ] else if (viewMenuItems.isNotEmpty) ...<Widget>[
          const SizedBox(width: 6),
          moreMenuButton,
        ],
      ],
    );

    final Widget? titleDot = activeProject != null
        ? ColorDot(color: c.dotColor(activeProject.colorToken), size: 8)
        : (activeArea != null
            ? ColorDot(color: c.dotColor(activeArea.colorToken), size: 8)
            : null);

    final bottomListReserve = isDesktop ? 24.0 : 16.0;
    final showBottomCaptureBar = viewMode != TaskViewMode.calendar &&
        !(isTableMode && selectionActive);

    Widget buildListContent(bool compactEditing, double height) => Stack(
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Header: mobile selection bar OR single-row ScreenHeader
            if (selectionActive && !isDesktop)
              _MobileSelectionHeader(
                selectedCount: selectionState.selectedCount,
                allVisibleSelected: selectionState.allVisibleSelected,
                onSelectAll: () => ref
                    .read(taskSelectionControllerProvider.notifier)
                    .selectAll(),
                onClose: _clearSelection,
              )
            else if (!compactEditing)
              ScreenHeader(
                title: scopeTitle,
                titleLeading: titleDot,
                onTitleTap: openScopePicker,
                subtitle: activeProject != null &&
                        activeProject.isMultiwork &&
                        !projectAccess.canCreate
                    ? 'Задач: $activeViewCount · Только чтение'
                    : 'Задач: $activeViewCount',
                trailing: trailingActions,
              ),
            // View mode switcher bar
            if (!compactEditing)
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
                        ],
                      ),
                    )
                  : Row(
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
                      ],
                    ),
            ),
            // Active view body
            Expanded(
              child: switch (viewMode) {
                TaskViewMode.list => activeProject != null
                    ? (projectFilter.hasActiveFilters && scopedTasks.isEmpty
                        ? EmptyState(
                            icon: Icons.filter_list_off_rounded,
                            title: 'Нет задач по этим фильтрам',
                            description: 'Измените или сбросьте фильтры проекта.',
                            action: AppButton(
                              label: 'Сбросить',
                              onPressed: () => ref
                                  .read(projectFiltersProvider.notifier)
                                  .resetFor(activeProject.id),
                            ),
                          )
                        : _ProjectSectionList(
                            project: activeProject,
                            sections: projectSections,
                            tasks: scopedTasks,
                            filter: projectFilter,
                            access: projectAccess,
                            collapsedKeys: activeCollapsedKeys,
                            isDesktop: isDesktop,
                            bottomPadding: bottomListReserve,
                            onToggleSection: (secKey) =>
                                _toggleSectionCollapsed(
                              activeProject.id,
                              secKey,
                            ),
                            onExpandSection: (secKey) => _setSectionCollapsed(
                              activeProject.id,
                              secKey,
                              false,
                            ),
                            onRenameSection: projectAccess.canManageSections
                                ? renameSectionPrompt
                                : null,
                            onManageSections: projectAccess.canManageSections
                                ? manageSections
                                : null,
                            onDeleteSection: projectAccess.canManageSections
                                ? deleteSectionPrompt
                                : null,
                            onQuickCreateInSection: (secId, secName) =>
                                _openScopedQuickCapture(
                              scope: scope,
                              areaById: areaById,
                              projectById: projectById,
                              today: today,
                              sectionId: secId,
                              sectionName: secName,
                              source: 'project_section',
                            ),
                            onDropTask: ({
                              required dragged,
                              required targetSectionId,
                              required targetList,
                              required insertIndex,
                            }) =>
                                moveTaskToSection(
                              task: dragged,
                              targetSectionId: targetSectionId,
                              targetSectionTasks: targetList,
                              insertIndex: insertIndex,
                            ),
                            tileBuilder: (t, sectionTasks, idx) =>
                                buildTaskTile(
                              t,
                              sectionTasks: sectionTasks,
                              indexInSection: idx,
                            ),
                          ))
                    : (activeArea != null
                        ? (areaFilter.hasActiveFilters && scopedTasks.isEmpty
                            ? EmptyState(
                                icon: Icons.filter_list_off_rounded,
                                title: 'Нет задач по этим фильтрам',
                                description:
                                    'Измените или сбросьте фильтры сферы.',
                                action: AppButton(
                                  label: 'Сбросить',
                                  onPressed: () => ref
                                      .read(areaFiltersProvider.notifier)
                                      .resetFor(activeArea.id),
                                ),
                              )
                            : _AreaSectionList(
                                area: activeArea,
                                nestedProjects: nestedAreaProjects,
                                customSections: customAreaSections,
                                tasks: scopedTasks,
                                filter: areaFilter,
                                collapsedKeys: activeCollapsedKeys,
                                isDesktop: isDesktop,
                                bottomPadding: bottomListReserve,
                                onToggleSection: (secKey) =>
                                    _toggleSectionCollapsed(
                                  'area:${activeArea.id}',
                                  secKey,
                                ),
                                onExpandSection: (secKey) =>
                                    _setSectionCollapsed(
                                  'area:${activeArea.id}',
                                  secKey,
                                  false,
                                ),
                                onRenameCustomSection: renameSectionPrompt,
                                onManageSections: manageSections,
                                onDeleteCustomSection: deleteSectionPrompt,
                                onQuickCreateInProject: (projId) =>
                                    _openScopedQuickCapture(
                                  scope: scope,
                                  areaById: areaById,
                                  projectById: projectById,
                                  today: today,
                                  projectIdOverride: projId,
                                  source: 'area_project_section',
                                ),
                                onQuickCreateInCustomSection:
                                    (secId, secName) => _openScopedQuickCapture(
                                  scope: scope,
                                  areaById: areaById,
                                  projectById: projectById,
                                  today: today,
                                  sectionId: secId,
                                  sectionName: secName,
                                  source: 'area_section',
                                ),
                                onDropTask: ({
                                  required dragged,
                                  required targetProjectId,
                                  required targetCustomSectionId,
                                  required targetList,
                                  required insertIndex,
                                }) =>
                                    moveTaskToAreaSection(
                                  task: dragged,
                                  targetProjectId: targetProjectId,
                                  targetCustomSectionId: targetCustomSectionId,
                                  targetList: targetList,
                                  insertIndex: insertIndex,
                                ),
                                tileBuilder: (t) => buildTaskTile(t),
                              ))
                        : (scopedTasks.isEmpty
                            ? (generalScopeFilter.hasActiveFilters
                                ? EmptyState(
                                    icon: Icons.filter_list_off_rounded,
                                    title: 'Нет задач по этим фильтрам',
                                    description:
                                        'Измените или сбросьте фильтры раздела.',
                                    action: AppButton(
                                      label: 'Сбросить',
                                      onPressed: () => ref
                                          .read(
                                            generalScopeFiltersProvider.notifier,
                                          )
                                          .resetFor(scope.filterKey),
                                    ),
                                  )
                                : EmptyState(
                                    icon: Icons.check_box_outlined,
                                    title: 'Нет задач в разделе «$scopeTitle»',
                                    description: scope.kind == TaskScopeKind.inbox
                                        ? 'Здесь собираются задачи без даты и проекта.'
                                        : 'Добавьте задачу в поле внизу.',
                                  ))
                            : _buildGroupedList(
                                scope: scope,
                                tasks: scopedTasks,
                                groupByDate: generalScopeFilter.groupByDate,
                                today: today,
                                isDesktop: isDesktop,
                                bottomPadding: bottomListReserve,
                                tileBuilder: (t) => buildTaskTile(t),
                              ))),
                TaskViewMode.kanban => TaskKanbanView(
                    scope: scope,
                    tasks: kanbanTasks,
                    projectSections: projectSections,
                    visibleStatuses:
                        activeProject != null ? projectVisibleStatuses : null,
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
                  canCreate: activeProject == null || projectAccess.canCreate,
                  showCompleted: effectiveShowCompleted,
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
                  onQuickCreateForDate: (LocalDate date) {
                    _openScopedQuickCapture(
                      scope: scope,
                      areaById: areaById,
                      projectById: projectById,
                      today: today,
                      dateOverride: date,
                      source: 'calendar',
                    );
                  },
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
                    projectScopeId: activeProject?.id,
                    areaScopeId: activeArea?.id,
                    generalScopeKey:
                        (activeProject == null && activeArea == null)
                            ? scope.filterKey
                            : null,
                    sections: activeProject != null
                        ? projectSections
                        : (activeArea != null ? areaSections : sections),
                    preserveSectionOrder: activeArea != null,
                    isDesktop: isDesktop,
                    onOpenTask: (id) => _openTask(id, _canShowSideInspector),
                    onOpenTaskFullScreen: _canShowSideInspector
                        ? (id) => _openTaskFullScreen(id, _canShowSideInspector)
                        : null,
                  ),
              },
            ),
            // Upgraded bottom Quick Capture bar on List, Kanban & Table (hidden on Calendar & during Table bulk selection)
            if (showBottomCaptureBar)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(76, height - (compactEditing ? 70 : 214)),
                ),
                child: QuickCaptureInput(
                  initialContext: CaptureContext(
                    scheduledDate: scope.kind == TaskScopeKind.upcoming
                        ? today
                        : null,
                    projectId: activeProject?.id,
                    projectName: activeProject?.name,
                    areaId: activeArea?.id,
                    areaName: activeArea?.name,
                    source: 'tasks_bar',
                  ),
                  hintText: isDesktop
                      ? 'Добавить в «$scopeTitle»'
                      : 'Новая задача',
                  enabled: activeProject == null || projectAccess.canCreate,
                  disabledReason: 'Только чтение',
                ),
              ),
          ],
        ),
        // Floating BulkActionBar over work area when Table selection is active (§2)
        if (isTableMode && selectionActive && !_isBulkEditing)
          Positioned(
            left: isDesktop ? 16 : 12,
            right: isDesktop ? 16 : 12,
            bottom: isDesktop ? 16 : 8,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: BulkActionBar(
                selectedTasks: selectedTasks,
                onEdit: () => _setBulkEditing(true),
                onClear: _clearSelection,
                projectsById: projectById,
                tagsByTaskId: tagsByTask,
              ),
            ),
          ),
      ],
    );

    final keyboardWrapped = Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyA, control: true):
            _SelectAllTasksIntent(),
        SingleActivator(LogicalKeyboardKey.keyA, meta: true):
            _SelectAllTasksIntent(),
        SingleActivator(LogicalKeyboardKey.escape): _ClearSelectionIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _SelectAllTasksIntent: CallbackAction<_SelectAllTasksIntent>(
            onInvoke: (_) {
              if (_isTypingInEditableText() ||
                  _isBulkEditing ||
                  !isTableMode) {
                return null;
              }
              ref
                  .read(taskSelectionControllerProvider.notifier)
                  .selectAll();
              return null;
            },
          ),
          _ClearSelectionIntent: CallbackAction<_ClearSelectionIntent>(
            onInvoke: (_) {
              if (_isTypingInEditableText() || !isTableMode) return null;
              if (_isBulkEditing) {
                _setBulkEditing(false);
                return null;
              }
              if (selectionActive) {
                _clearSelection();
                return null;
              }
              return null;
            },
          ),
        },
        // Scaffold has already subtracted the keyboard and bottom navigation.
        child: LayoutBuilder(
          builder: (_, bounds) => buildListContent(
            !isDesktop && bounds.maxHeight < 280,
            bounds.maxHeight,
          ),
        ),
      ),
    );

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showSideInspector = isDesktop &&
                AppSpacing.canShowSideInspector(constraints.maxWidth);
            _canShowSideInspector = showSideInspector;

            if (isTableMode && _isBulkEditing && !showSideInspector) {
              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) _setBulkEditing(false);
                },
                child: BulkTaskEditor(
                  tasks: selectedTasks,
                  onClose: () => _setBulkEditing(false),
                  isFullPage: true,
                ),
              );
            }

            return Row(
              children: <Widget>[
                Expanded(child: keyboardWrapped),
                if (showSideInspector && isTableMode && _isBulkEditing)
                  ResizableInspectorPanel(
                    availableWidth: constraints.maxWidth,
                    child: BulkTaskEditor(
                      tasks: selectedTasks,
                      onClose: () => _setBulkEditing(false),
                      isFullPage: false,
                    ),
                  )
                else if (showSideInspector &&
                    selectedTaskId != null &&
                    allTasks.any((t) => t.id == selectedTaskId))
                  ResizableInspectorPanel(
                    availableWidth: constraints.maxWidth,
                    child: TaskDetailPanel(
                      taskId: selectedTaskId,
                      onClose: () => ref
                          .read(selectedTaskIdProvider.notifier)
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

  Widget _buildGroupedList({
    required TaskListScope scope,
    required List<Task> tasks,
    required bool groupByDate,
    required LocalDate today,
    required bool isDesktop,
    required double bottomPadding,
    required Widget Function(Task) tileBuilder,
  }) {
    final padding = EdgeInsets.fromLTRB(
      AppSpacing.pagePadding(isDesktop),
      14,
      AppSpacing.pagePadding(isDesktop),
      bottomPadding,
    );

    if (scope.kind != TaskScopeKind.inbox && groupByDate) {
      final dateGroups = _groupTasksByDate(tasks);
      final itemBuilders = <Widget Function()>[
        for (var i = 0; i < dateGroups.length; i++) ...<Widget Function()>[
          if (i > 0) () => const SizedBox(height: 12),
          if (dateGroups[i].title.isNotEmpty)
            () => _GroupHeader(
                  title: dateGroups[i].title,
                  count: dateGroups[i].tasks.length,
                ),
          for (final t in dateGroups[i].tasks) () => tileBuilder(t),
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

class _SelectAllTasksIntent extends Intent {
  const _SelectAllTasksIntent();
}

class _ClearSelectionIntent extends Intent {
  const _ClearSelectionIntent();
}

class _CloseDynamicsIntent extends Intent {
  const _CloseDynamicsIntent();
}

/// Mobile contextual header bar shown when task selection is active (§2).
class _MobileSelectionHeader extends StatelessWidget {
  final int selectedCount;
  final bool allVisibleSelected;
  final VoidCallback onSelectAll;
  final VoidCallback onClose;

  const _MobileSelectionHeader({
    required this.selectedCount,
    required this.allVisibleSelected,
    required this.onSelectAll,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(false),
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              'Выбрано: $selectedCount',
              style: AppTypography.tabular(
                AppTypography.screenTitle(c).copyWith(fontSize: 18),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.select_all_rounded,
            tooltip: 'Выбрать все видимые задачи, кроме событий',
            size: AppSpacing.touchTargetMobile,
            onPressed: allVisibleSelected ? null : onSelectAll,
          ),
          const SizedBox(width: 6),
          AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Снять выделение',
            size: AppSpacing.touchTargetMobile,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// Collapsible Project Section List with drag-and-drop between/within sections
/// and unified Quick Capture `+` actions (§4).
class _ProjectSectionList extends StatelessWidget {
  final Project project;
  final List<Section> sections;
  final List<Task> tasks;
  final ProjectFilterConfig filter;
  final MultiworkAccessEvaluator access;
  final Set<String> collapsedKeys;
  final bool isDesktop;
  final double bottomPadding;
  final ValueChanged<String> onToggleSection;
  final ValueChanged<String> onExpandSection;
  final ValueChanged<Section>? onRenameSection;
  final VoidCallback? onManageSections;
  final ValueChanged<Section>? onDeleteSection;
  final void Function(String? sectionId, String? sectionName)
      onQuickCreateInSection;
  final Future<void> Function({
    required Task dragged,
    required String? targetSectionId,
    required List<Task> targetList,
    required int insertIndex,
  }) onDropTask;
  final Widget Function(Task task, List<Task> sectionTasks, int index)
      tileBuilder;

  const _ProjectSectionList({
    required this.project,
    required this.sections,
    required this.tasks,
    required this.filter,
    required this.access,
    required this.collapsedKeys,
    required this.isDesktop,
    required this.bottomPadding,
    required this.onToggleSection,
    required this.onExpandSection,
    this.onRenameSection,
    this.onManageSections,
    this.onDeleteSection,
    required this.onQuickCreateInSection,
    required this.onDropTask,
    required this.tileBuilder,
  });

  List<Task> _sorted(Iterable<Task> items) {
    final list = items.toList();
    list.sort(TaskDateSorter.compareByNearestDate);
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = AppSpacing.pagePadding(isDesktop);
    final validSectionIds = sections.map((s) => s.id).toSet();

    // When grouping by sections is disabled, render all tasks flat or grouped by date.
    if (!filter.groupBySections) {
      final flat = _sorted(tasks);
      if (flat.isEmpty) {
        return const EmptyState(
          icon: Icons.check_box_outlined,
          title: 'Нет задач',
          description: 'Добавьте новую задачу в этот проект.',
        );
      }
      if (filter.groupByDate) {
        final dateGroups = _groupTasksByDate(flat);
        final flatIndexById = <String, int>{
          for (var i = 0; i < flat.length; i++) flat[i].id: i,
        };
        final items = <Widget Function()>[
          for (var i = 0; i < dateGroups.length; i++) ...<Widget Function()>[
            if (i > 0) () => const SizedBox(height: 12),
            if (dateGroups[i].title.isNotEmpty)
              () => _GroupHeader(
                    title: dateGroups[i].title,
                    count: dateGroups[i].tasks.length,
                  ),
            for (final t in dateGroups[i].tasks)
              () => tileBuilder(t, flat, flatIndexById[t.id] ?? 0),
          ],
        ];
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, bottomPadding),
          itemCount: items.length,
          itemBuilder: (_, idx) => items[idx](),
        );
      }
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(hPad, 12, hPad, bottomPadding),
        itemCount: flat.length,
        itemBuilder: (_, idx) => tileBuilder(flat[idx], flat, idx),
      );
    }

    final canDrag = access.canEdit;

    Widget buildSectionItemsSliver({
      required List<Task> sectionTasks,
      required String? targetSectionId,
      required bool compactHeaders,
    }) {
      final flatIndexById = <String, int>{
        for (var i = 0; i < sectionTasks.length; i++) sectionTasks[i].id: i,
      };
      final entries = <Widget Function()>[];
      if (filter.groupByDate) {
        final dateGroups = _groupTasksByDate(sectionTasks);
        for (var i = 0; i < dateGroups.length; i++) {
          final dg = dateGroups[i];
          if (i > 0 && dg.title.isEmpty) {
            entries.add(() => const SizedBox(height: 8));
          }
          if (dg.title.isNotEmpty) {
            entries.add(
              () => _GroupHeader(
                title: dg.title,
                count: dg.tasks.length,
                compact: compactHeaders,
              ),
            );
          }
          for (final task in dg.tasks) {
            final idx = flatIndexById[task.id] ?? 0;
            entries.add(() {
              final tile = tileBuilder(task, sectionTasks, idx);
              final draggable = canDrag && isDesktop
                  ? TaskDraggableWrapper(
                      task: task,
                      feedbackWidth: 360,
                      child: tile,
                    )
                  : tile;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SectionDropLine(
                    height: 4,
                    enabled: canDrag,
                    projectId: project.id,
                    excludeTaskId: task.id,
                    onAccept: (dragged) => onDropTask(
                      dragged: dragged,
                      targetSectionId: targetSectionId,
                      targetList: sectionTasks,
                      insertIndex: idx,
                    ),
                  ),
                  draggable,
                ],
              );
            });
          }
        }
      } else {
        for (var idx = 0; idx < sectionTasks.length; idx++) {
          final task = sectionTasks[idx];
          entries.add(() {
            final tile = tileBuilder(task, sectionTasks, idx);
            final draggable = canDrag && isDesktop
                ? TaskDraggableWrapper(
                    task: task,
                    feedbackWidth: 360,
                    child: tile,
                  )
                : tile;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SectionDropLine(
                  height: 4,
                  enabled: canDrag,
                  projectId: project.id,
                  excludeTaskId: task.id,
                  onAccept: (dragged) => onDropTask(
                    dragged: dragged,
                    targetSectionId: targetSectionId,
                    targetList: sectionTasks,
                    insertIndex: idx,
                  ),
                ),
                draggable,
              ],
            );
          });
        }
      }
      entries.add(
        () => _SectionDropLine(
          height: 8,
          enabled: canDrag,
          projectId: project.id,
          onAccept: (dragged) => onDropTask(
            dragged: dragged,
            targetSectionId: targetSectionId,
            targetList: sectionTasks,
            insertIndex: sectionTasks.length,
          ),
        ),
      );
      return SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (ctx, idx) => entries[idx](),
      );
    }

    final slivers = <Widget>[];

    // 1. Unsectioned tasks FIRST with NO "Без секции" header/label.
    if (!filter.hasSectionFamily || filter.includeUnassignedSection) {
      final unsec = _sorted(
        tasks.where(
          (t) => t.sectionId == null || !validSectionIds.contains(t.sectionId),
        ),
      );
      if (unsec.isNotEmpty) {
        slivers.add(
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            sliver: buildSectionItemsSliver(
              sectionTasks: unsec,
              targetSectionId: null,
              compactHeaders: false,
            ),
          ),
        );
      }
    }

    // 2. Authorized project sections ordered by sortOrder then id.
    final groups = <({
      String key,
      Section section,
      String title,
      List<Task> tasks,
    })>[];
    for (final sec in sections) {
      if (filter.hasSectionFamily && !filter.sectionIds.contains(sec.id)) {
        continue;
      }
      final secTasks = _sorted(tasks.where((t) => t.sectionId == sec.id));
      if (!filter.showEmptySections && secTasks.isEmpty) {
        continue;
      }
      groups.add((
        key: sec.id,
        section: sec,
        title: sec.name,
        tasks: secTasks,
      ));
    }

    for (var gIdx = 0; gIdx < groups.length; gIdx++) {
      final group = groups[gIdx];
      final collapsed = collapsedKeys.contains(group.key);

      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            hPad,
            12,
            hPad,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: _SectionHeader(
              key: ValueKey<String>('sec_hdr_${project.id}_${group.key}'),
              title: group.title,
              count: group.tasks.length,
              collapsed: collapsed,
              isDesktop: isDesktop,
              canCreate: access.canCreate,
              canAcceptDrop: canDrag,
              projectId: project.id,
              addTooltip: access.canCreate
                  ? 'Новая задача в секции «${group.title}»'
                  : 'Нет права «Создаёт»',
              onToggle: () => onToggleSection(group.key),
              onExpand: () => onExpandSection(group.key),
              onRename: onRenameSection != null
                  ? () => onRenameSection!(group.section)
                  : null,
              onManageSections: onManageSections,
              manageSectionsLabel: 'Секции проекта…',
              onDelete: onDeleteSection != null
                  ? () => onDeleteSection!(group.section)
                  : null,
              menuKey: ValueKey<String>('sec_menu_${project.id}_${group.key}'),
              onAdd: () => onQuickCreateInSection(
                group.section.id,
                group.title,
              ),
              onDropTask: (dragged) => onDropTask(
                dragged: dragged,
                targetSectionId: group.section.id,
                targetList: group.tasks,
                insertIndex: group.tasks.length,
              ),
            ),
          ),
        ),
      );

      if (!collapsed) {
        if (group.tasks.isEmpty) {
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              sliver: SliverToBoxAdapter(
                child: DragTarget<Task>(
                  onWillAcceptWithDetails: (d) =>
                      canDrag && d.data.projectId == project.id,
                  onAcceptWithDetails: (d) => onDropTask(
                    dragged: d.data,
                    targetSectionId: group.section.id,
                    targetList: group.tasks,
                    insertIndex: 0,
                  ),
                  builder: (ctx, candidateData, _) {
                    final hovered = candidateData.isNotEmpty;
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: hovered ? c.activeFill : Colors.transparent,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                        border: hovered
                            ? Border.all(color: c.accentPrimary, width: 1)
                            : null,
                      ),
                      child: Text(
                        'Нет задач',
                        style: AppTypography.meta(c).copyWith(
                          color: c.textMuted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        } else {
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              sliver: buildSectionItemsSliver(
                sectionTasks: group.tasks,
                targetSectionId: group.section.id,
                compactHeaders: true,
              ),
            ),
          );
        }
      }
    }

    if (slivers.isEmpty) {
      return const EmptyState(
        icon: Icons.check_box_outlined,
        title: 'Нет задач',
        description: 'Добавьте новую задачу или включите показ пустых секций в фильтрах.',
      );
    }

    slivers.add(
      SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
    );

    return CustomScrollView(slivers: slivers);
  }
}

/// Collapsible Area Section List where nested projects appear by default each
/// in their own section, followed by custom area sections. Direct tasks without
/// a project or custom section render first with no "Без секции" header.
class _AreaSectionList extends StatelessWidget {
  final Area area;
  final List<Project> nestedProjects;
  final List<Section> customSections;
  final List<Task> tasks;
  final ProjectFilterConfig filter;
  final Set<String> collapsedKeys;
  final bool isDesktop;
  final double bottomPadding;
  final ValueChanged<String> onToggleSection;
  final ValueChanged<String> onExpandSection;
  final ValueChanged<Section>? onRenameCustomSection;
  final VoidCallback? onManageSections;
  final ValueChanged<Section>? onDeleteCustomSection;
  final ValueChanged<String> onQuickCreateInProject;
  final void Function(String sectionId, String sectionName)
      onQuickCreateInCustomSection;
  final Future<void> Function({
    required Task dragged,
    required String? targetProjectId,
    required String? targetCustomSectionId,
    required List<Task> targetList,
    required int insertIndex,
  }) onDropTask;
  final Widget Function(Task task) tileBuilder;

  const _AreaSectionList({
    required this.area,
    required this.nestedProjects,
    required this.customSections,
    required this.tasks,
    required this.filter,
    required this.collapsedKeys,
    required this.isDesktop,
    required this.bottomPadding,
    required this.onToggleSection,
    required this.onExpandSection,
    this.onRenameCustomSection,
    this.onManageSections,
    this.onDeleteCustomSection,
    required this.onQuickCreateInProject,
    required this.onQuickCreateInCustomSection,
    required this.onDropTask,
    required this.tileBuilder,
  });

  List<Task> _sorted(Iterable<Task> items) {
    final list = items.toList();
    list.sort(TaskDateSorter.compareByNearestDate);
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = AppSpacing.pagePadding(isDesktop);
    final validProjectIds = nestedProjects.map((p) => p.id).toSet();
    final validCustomSectionIds = customSections.map((s) => s.id).toSet();

    if (!filter.groupBySections) {
      final flat = _sorted(tasks);
      if (flat.isEmpty) {
        return const EmptyState(
          icon: Icons.check_box_outlined,
          title: 'Нет задач',
          description: 'Добавьте новую задачу в эту сферу.',
        );
      }
      if (filter.groupByDate) {
        final dateGroups = _groupTasksByDate(flat);
        final items = <Widget Function()>[
          for (var i = 0; i < dateGroups.length; i++) ...<Widget Function()>[
            if (i > 0) () => const SizedBox(height: 12),
            if (dateGroups[i].title.isNotEmpty)
              () => _GroupHeader(
                    title: dateGroups[i].title,
                    count: dateGroups[i].tasks.length,
                  ),
            for (final t in dateGroups[i].tasks) () => tileBuilder(t),
          ],
        ];
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, bottomPadding),
          itemCount: items.length,
          itemBuilder: (_, idx) => items[idx](),
        );
      }
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(hPad, 12, hPad, bottomPadding),
        itemCount: flat.length,
        itemBuilder: (_, idx) => tileBuilder(flat[idx]),
      );
    }

    Widget buildAreaItemsSliver({
      required List<Task> sectionTasks,
      required String? targetProjectId,
      required String? targetCustomSectionId,
      required bool compactHeaders,
    }) {
      final flatIndexById = <String, int>{
        for (var i = 0; i < sectionTasks.length; i++) sectionTasks[i].id: i,
      };
      final entries = <Widget Function()>[];
      if (filter.groupByDate) {
        final dateGroups = _groupTasksByDate(sectionTasks);
        for (var i = 0; i < dateGroups.length; i++) {
          final dg = dateGroups[i];
          if (i > 0 && dg.title.isEmpty) {
            entries.add(() => const SizedBox(height: 8));
          }
          if (dg.title.isNotEmpty) {
            entries.add(
              () => _GroupHeader(
                title: dg.title,
                count: dg.tasks.length,
                compact: compactHeaders,
              ),
            );
          }
          for (final task in dg.tasks) {
            final idx = flatIndexById[task.id] ?? 0;
            entries.add(() {
              final tile = tileBuilder(task);
              final draggable = isDesktop
                  ? TaskDraggableWrapper(
                      task: task,
                      feedbackWidth: 360,
                      child: tile,
                    )
                  : tile;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SectionDropLine(
                    height: 4,
                    enabled: true,
                    excludeTaskId: task.id,
                    canAcceptTask: (_) => true,
                    onAccept: (dragged) => onDropTask(
                      dragged: dragged,
                      targetProjectId: targetProjectId,
                      targetCustomSectionId: targetCustomSectionId,
                      targetList: sectionTasks,
                      insertIndex: idx,
                    ),
                  ),
                  draggable,
                ],
              );
            });
          }
        }
      } else {
        for (var idx = 0; idx < sectionTasks.length; idx++) {
          final task = sectionTasks[idx];
          entries.add(() {
            final tile = tileBuilder(task);
            final draggable = isDesktop
                ? TaskDraggableWrapper(
                    task: task,
                    feedbackWidth: 360,
                    child: tile,
                  )
                : tile;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SectionDropLine(
                  height: 4,
                  enabled: true,
                  excludeTaskId: task.id,
                  canAcceptTask: (_) => true,
                  onAccept: (dragged) => onDropTask(
                    dragged: dragged,
                    targetProjectId: targetProjectId,
                    targetCustomSectionId: targetCustomSectionId,
                    targetList: sectionTasks,
                    insertIndex: idx,
                  ),
                ),
                draggable,
              ],
            );
          });
        }
      }
      entries.add(
        () => _SectionDropLine(
          height: 8,
          enabled: true,
          canAcceptTask: (_) => true,
          onAccept: (dragged) => onDropTask(
            dragged: dragged,
            targetProjectId: targetProjectId,
            targetCustomSectionId: targetCustomSectionId,
            targetList: sectionTasks,
            insertIndex: sectionTasks.length,
          ),
        ),
      );
      return SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (ctx, idx) => entries[idx](),
      );
    }

    final slivers = <Widget>[];

    // 1. Direct unsectioned area tasks FIRST with NO "Без секции" header/label.
    if (!filter.hasSectionFamily || filter.includeUnassignedSection) {
      final unsec = _sorted(
        tasks.where(
          (t) =>
              AreaSectionHelper.resolveTaskSectionId(
                t,
                validProjectIds: validProjectIds,
                validCustomSectionIds: validCustomSectionIds,
              ) ==
              null,
        ),
      );
      if (unsec.isNotEmpty) {
        slivers.add(
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            sliver: buildAreaItemsSliver(
              sectionTasks: unsec,
              targetProjectId: null,
              targetCustomSectionId: null,
              compactHeaders: false,
            ),
          ),
        );
      }
    }

    // 2. Nested projects (default sections) + 3. Custom area sections.
    final groups = <({
      String key,
      String title,
      String? targetProjectId,
      Section? customSection,
      String? dotColorToken,
      List<Task> tasks,
    })>[];

    for (final proj in nestedProjects) {
      final secId = AreaSectionHelper.projectSectionId(proj.id);
      if (filter.hasSectionFamily && !filter.sectionIds.contains(secId)) {
        continue;
      }
      final projTasks = _sorted(tasks.where((t) => t.projectId == proj.id));
      if (!filter.showEmptySections && projTasks.isEmpty) continue;
      groups.add((
        key: secId,
        title: proj.name,
        targetProjectId: proj.id,
        customSection: null,
        dotColorToken: proj.colorToken,
        tasks: projTasks,
      ));
    }

    for (final sec in customSections) {
      if (filter.hasSectionFamily && !filter.sectionIds.contains(sec.id)) {
        continue;
      }
      final secTasks = _sorted(
        tasks.where(
          (t) =>
              (t.projectId == null || !validProjectIds.contains(t.projectId)) &&
              t.sectionId == sec.id,
        ),
      );
      if (!filter.showEmptySections && secTasks.isEmpty) continue;
      groups.add((
        key: sec.id,
        title: sec.name,
        targetProjectId: null,
        customSection: sec,
        dotColorToken: null,
        tasks: secTasks,
      ));
    }

    for (final group in groups) {
      final collapsed = collapsedKeys.contains(group.key);
      final isProjectSec = group.targetProjectId != null;
      final customSec = group.customSection;

      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
          sliver: SliverToBoxAdapter(
            child: _SectionHeader(
              key: ValueKey<String>('area_sec_hdr_${area.id}_${group.key}'),
              title: group.title,
              count: group.tasks.length,
              collapsed: collapsed,
              isDesktop: isDesktop,
              canCreate: true,
              canAcceptDrop: true,
              canAcceptTask: (_) => true,
              leadingDot: isProjectSec
                  ? ColorDot(
                      color: c.dotColor(group.dotColorToken),
                      size: 8,
                    )
                  : null,
              addTooltip: isProjectSec
                  ? 'Новая задача в проекте «${group.title}»'
                  : 'Новая задача в секции «${group.title}»',
              onToggle: () => onToggleSection(group.key),
              onExpand: () => onExpandSection(group.key),
              onRename: customSec != null && onRenameCustomSection != null
                  ? () => onRenameCustomSection!(customSec)
                  : null,
              onManageSections: customSec != null ? onManageSections : null,
              manageSectionsLabel: 'Секции сферы…',
              onDelete: customSec != null && onDeleteCustomSection != null
                  ? () => onDeleteCustomSection!(customSec)
                  : null,
              menuKey: customSec != null
                  ? ValueKey<String>('area_sec_menu_${area.id}_${customSec.id}')
                  : null,
              onAdd: () {
                if (isProjectSec) {
                  onQuickCreateInProject(group.targetProjectId!);
                } else {
                  onQuickCreateInCustomSection(
                    customSec!.id,
                    group.title,
                  );
                }
              },
              onDropTask: (dragged) => onDropTask(
                dragged: dragged,
                targetProjectId: group.targetProjectId,
                targetCustomSectionId: customSec?.id,
                targetList: group.tasks,
                insertIndex: group.tasks.length,
              ),
            ),
          ),
        ),
      );

      if (!collapsed) {
        if (group.tasks.isEmpty) {
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              sliver: SliverToBoxAdapter(
                child: DragTarget<Task>(
                  onWillAcceptWithDetails: (_) => true,
                  onAcceptWithDetails: (d) => onDropTask(
                    dragged: d.data,
                    targetProjectId: group.targetProjectId,
                    targetCustomSectionId: customSec?.id,
                    targetList: group.tasks,
                    insertIndex: 0,
                  ),
                  builder: (ctx, candidateData, _) {
                    final hovered = candidateData.isNotEmpty;
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: hovered ? c.activeFill : Colors.transparent,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                        border: hovered
                            ? Border.all(color: c.accentPrimary, width: 1)
                            : null,
                      ),
                      child: Text(
                        'Нет задач',
                        style: AppTypography.meta(c).copyWith(
                          color: c.textMuted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        } else {
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              sliver: buildAreaItemsSliver(
                sectionTasks: group.tasks,
                targetProjectId: group.targetProjectId,
                targetCustomSectionId: customSec?.id,
                compactHeaders: true,
              ),
            ),
          );
        }
      }
    }

    if (slivers.isEmpty) {
      return const EmptyState(
        icon: Icons.check_box_outlined,
        title: 'Нет задач',
        description:
            'Добавьте новую задачу или включите показ пустых секций в фильтрах.',
      );
    }

    slivers.add(
      SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
    );

    return CustomScrollView(slivers: slivers);
  }
}

class _SectionHeader extends StatefulWidget {
  final String title;
  final int count;
  final bool collapsed;
  final bool isDesktop;
  final bool canCreate;
  final bool canAcceptDrop;
  final String? projectId;
  final bool Function(Task task)? canAcceptTask;
  final Widget? leadingDot;
  final String addTooltip;
  final VoidCallback onToggle;
  final VoidCallback onExpand;
  final VoidCallback onAdd;
  final VoidCallback? onRename;
  final VoidCallback? onManageSections;
  final String? manageSectionsLabel;
  final VoidCallback? onDelete;
  final Key? menuKey;
  final ValueChanged<Task> onDropTask;

  const _SectionHeader({
    super.key,
    required this.title,
    required this.count,
    required this.collapsed,
    required this.isDesktop,
    required this.canCreate,
    required this.canAcceptDrop,
    this.projectId,
    this.canAcceptTask,
    this.leadingDot,
    required this.addTooltip,
    required this.onToggle,
    required this.onExpand,
    required this.onAdd,
    this.onRename,
    this.onManageSections,
    this.manageSectionsLabel,
    this.onDelete,
    this.menuKey,
    required this.onDropTask,
  });

  @override
  State<_SectionHeader> createState() => _SectionHeaderState();
}

class _SectionHeaderState extends State<_SectionHeader> {
  bool _hovered = false;
  Timer? _autoExpandTimer;

  @override
  void dispose() {
    _autoExpandTimer?.cancel();
    super.dispose();
  }

  void _scheduleAutoExpand() {
    if (!widget.collapsed) return;
    _autoExpandTimer ??= Timer(const Duration(milliseconds: 500), () {
      if (mounted && widget.collapsed) {
        widget.onExpand();
      }
    });
  }

  void _cancelAutoExpand() {
    _autoExpandTimer?.cancel();
    _autoExpandTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final minH = widget.isDesktop ? 36.0 : 40.0;
    final btnSize = widget.isDesktop ? 26.0 : 28.0;

    return DragTarget<Task>(
      onWillAcceptWithDetails: (d) {
        if (!widget.canAcceptDrop) return false;
        final accepts = widget.canAcceptTask != null
            ? widget.canAcceptTask!(d.data)
            : d.data.projectId == widget.projectId;
        if (!accepts) return false;
        _scheduleAutoExpand();
        return true;
      },
      onLeave: (_) => _cancelAutoExpand(),
      onAcceptWithDetails: (d) {
        _cancelAutoExpand();
        widget.onDropTask(d.data);
      },
      builder: (ctx, candidateData, _) {
        final isDropHovered = candidateData.isNotEmpty;
        return Container(
          constraints: BoxConstraints(minHeight: minH),
          decoration: BoxDecoration(
            color: isDropHovered
                ? c.activeFill
                : (_hovered ? c.hoverFill : c.bgCanvas),
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  button: true,
                  expanded: !widget.collapsed,
                  label: '${widget.title}, задач: ${widget.count}',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hovered = true),
                    onExit: (_) => setState(() => _hovered = false),
                    child: FocusableActionDetector(
                      shortcuts: <ShortcutActivator, Intent>{
                        const SingleActivator(LogicalKeyboardKey.enter):
                            const ActivateIntent(),
                        const SingleActivator(LogicalKeyboardKey.space):
                            const ActivateIntent(),
                        const SingleActivator(LogicalKeyboardKey.arrowLeft):
                            const _CollapseIntent(),
                        const SingleActivator(LogicalKeyboardKey.arrowRight):
                            const _ExpandIntent(),
                      },
                      actions: <Type, Action<Intent>>{
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            widget.onToggle();
                            return null;
                          },
                        ),
                        _CollapseIntent: CallbackAction<_CollapseIntent>(
                          onInvoke: (_) {
                            if (!widget.collapsed) widget.onToggle();
                            return null;
                          },
                        ),
                        _ExpandIntent: CallbackAction<_ExpandIntent>(
                          onInvoke: (_) {
                            if (widget.collapsed) widget.onExpand();
                            return null;
                          },
                        ),
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onToggle,
                        child: Container(
                          constraints: BoxConstraints(minHeight: minH),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                widget.collapsed
                                    ? Icons.keyboard_arrow_right_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: c.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              if (widget.leadingDot != null) ...<Widget>[
                                widget.leadingDot!,
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.sectionTitle(c).copyWith(
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${widget.count}',
                                style: AppTypography.tabular(
                                  AppTypography.meta(c).copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              AppIconButton(
                icon: widget.canCreate
                    ? Icons.add_rounded
                    : Icons.lock_outline_rounded,
                tooltip: widget.addTooltip,
                size: btnSize,
                iconSize: widget.isDesktop ? 15 : 16,
                onPressed: widget.canCreate ? widget.onAdd : null,
              ),
              if (widget.onRename != null ||
                  widget.onManageSections != null ||
                  widget.onDelete != null)
                AppPopupMenuButton<String>(
                  key: widget.menuKey,
                  color: c.bgSurface2,
                  tooltip: 'Действия с секцией «${widget.title}»',
                  padding: EdgeInsets.zero,
                  onSelected: (action) {
                    switch (action) {
                      case 'rename':
                        widget.onRename?.call();
                      case 'manage':
                        widget.onManageSections?.call();
                      case 'delete':
                        widget.onDelete?.call();
                    }
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    if (widget.onRename != null)
                      PopupMenuItem<String>(
                        value: 'rename',
                        child: Text(
                          'Переименовать',
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                    if (widget.onManageSections != null)
                      PopupMenuItem<String>(
                        value: 'manage',
                        child: Text(
                          widget.manageSectionsLabel ?? 'Секции…',
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                    if (widget.onDelete != null) ...<PopupMenuEntry<String>>[
                      if (widget.onRename != null ||
                          widget.onManageSections != null)
                        const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(
                          'Удалить секцию',
                          style: AppTypography.bodyDesktop(c)
                              .copyWith(color: c.semanticDanger),
                        ),
                      ),
                    ],
                  ],
                  child: Semantics(
                    button: true,
                    label: 'Действия с секцией «${widget.title}»',
                    child: SizedBox(
                      width: btnSize,
                      height: btnSize,
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: widget.isDesktop ? 15 : 16,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CollapseIntent extends Intent {
  const _CollapseIntent();
}

class _ExpandIntent extends Intent {
  const _ExpandIntent();
}

class _SectionDropLine extends StatelessWidget {
  final double height;
  final bool enabled;
  final String? projectId;
  final bool Function(Task task)? canAcceptTask;
  final String? excludeTaskId;
  final ValueChanged<Task> onAccept;

  const _SectionDropLine({
    required this.height,
    required this.enabled,
    this.projectId,
    this.canAcceptTask,
    this.excludeTaskId,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (d) =>
          enabled &&
          d.data.id != excludeTaskId &&
          (canAcceptTask != null
              ? canAcceptTask!(d.data)
              : d.data.projectId == projectId),
      onAcceptWithDetails: (d) => onAccept(d.data),
      builder: (ctx, candidateData, _) {
        final active = candidateData.isNotEmpty;
        return SizedBox(
          height: active ? height.clamp(6.0, 12.0) : height,
          child: Center(
            child: active
                ? Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: c.accentPrimary,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  )
                : null,
          ),
        );
      },
    );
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
    final barHeight = compactMobile
        ? AppSpacing.touchTargetMobile + 6
        : AppSpacing.controlHeightSm;
    final twoRows =
        compactMobile &&
        MediaQuery.sizeOf(context).width - 2 * AppSpacing.pagePadding(false) <
            MediaQuery.textScalerOf(context).scale(275);
    return Container(
      constraints: BoxConstraints(minHeight: barHeight),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.isLight ? c.bgSurface2 : c.bgSurface1,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final group
              in twoRows ? [modes.take(2), modes.skip(2)] : [modes])
            Row(
              mainAxisSize: compactMobile ? MainAxisSize.max : MainAxisSize.min,
              children: <Widget>[
                for (final mode in group)
                  Builder(
                    builder: (_) {
                      final child = DragTarget<TaskViewMode>(
                        onWillAcceptWithDetails: (details) =>
                            details.data != mode,
                        onAcceptWithDetails: (details) =>
                            onReorder(details.data, mode),
                        builder: (ctx, candidateData, _) {
                          final tab = AnimatedContainer(
                            duration: AppSpacing.anim(context),
                            curve: AppSpacing.animCurve,
                            constraints: BoxConstraints(
                              minHeight: barHeight - 6,
                            ),
                            alignment: Alignment.center,
                            padding: EdgeInsets.symmetric(
                              horizontal: compactMobile ? 4 : 10,
                            ),
                            decoration: BoxDecoration(
                              color: candidateData.isNotEmpty
                                  ? c.accentPrimary.withValues(alpha: 0.16)
                                  : (current == mode
                                        ? c.activeFill
                                        : c.bgSurface3.withValues(alpha: 0)),
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  current == mode &&
                                      candidateData.isEmpty &&
                                      c.isLight
                                  ? Border.all(color: c.borderSubtle, width: 1)
                                  : null,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                mode.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 13,
                                  fontWeight: current == mode
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: current == mode
                                      ? c.textPrimary
                                      : c.textSecondary,
                                ),
                              ),
                            ),
                          );
                          return LongPressDraggable<TaskViewMode>(
                            data: mode,
                            delay: PlatformInfo.isMobile
                                ? const Duration(milliseconds: 520)
                                : const Duration(milliseconds: 280),
                            onDragStarted: () =>
                                HapticFeedback.selectionClick(),
                            feedback: Material(
                              color: Colors.transparent,
                              child: Container(
                                height: barHeight - 4,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: c.bgSurface3,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: c.accentPrimary,
                                    width: 1,
                                  ),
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
                            childWhenDragging: Opacity(
                              opacity: 0.35,
                              child: tab,
                            ),
                            child: Semantics(
                              button: true,
                              selected: current == mode,
                              child: InkWell(
                                onTap: () => onSelect(mode),
                                borderRadius: BorderRadius.circular(6),
                                child: tab,
                              ),
                            ),
                          );
                        },
                      );
                      return compactMobile
                          ? Expanded(
                              flex: !twoRows && mode == TaskViewMode.calendar
                                  ? 13
                                  : 10,
                              child: child,
                            )
                          : child;
                    },
                  ),
              ],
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

    final visibleKeys =
        orderedKeys.where((k) => resolveKey(k) != null).toList();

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
                          style: AppTypography.meta(c)
                              .copyWith(fontSize: 11.5, color: c.textMuted),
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
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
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
                            color:
                                selected ? c.selectedSurface : c.controlSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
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
                                  style: AppTypography.tabular(
                                    AppTypography.meta(c)
                                        .copyWith(color: c.accentPrimary),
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

const String _noDateGroupKey = '__no_date__';

List<({String key, String title, List<Task> tasks})> _groupTasksByDate(
  List<Task> tasks,
) {
  final byDate = <String, List<Task>>{};
  for (final t in tasks) {
    final rawKey = t.scheduledDate ?? t.deadline;
    final key =
        LocalDate.tryParse(rawKey) != null ? rawKey! : _noDateGroupKey;
    byDate.putIfAbsent(key, () => <Task>[]).add(t);
  }
  final sortedKeys = byDate.keys.toList()
    ..sort((a, b) {
      if (a == _noDateGroupKey && b == _noDateGroupKey) return 0;
      if (a == _noDateGroupKey) return 1;
      if (b == _noDateGroupKey) return -1;
      return a.compareTo(b);
    });
  return <({String key, String title, List<Task> tasks})>[
    for (final key in sortedKeys)
      (
        key: key,
        title: key == _noDateGroupKey
            ? ''
            : (LocalDate.tryParse(key)?.formatFullRussian() ?? ''),
        tasks: byDate[key]!,
      ),
  ];
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool compact;

  const _GroupHeader({
    required this.title,
    required this.count,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 8, 6, 4)
          : const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: compact
                ? AppTypography.meta(c).copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w600,
                  )
                : AppTypography.sectionTitle(c),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.tabular(
              AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
