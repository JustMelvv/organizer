import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/shell/quick_capture_dialog.dart';
import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../widgets/project_area_dialogs.dart';
import 'task_view_shared.dart';

class _KanbanColumnModel {
  final String key;
  final String title;
  final Color accent;
  final TaskStatus? targetStatus;
  final String? targetSectionId;
  final bool clearSectionId;
  final List<Task> tasks;

  const _KanbanColumnModel({
    required this.key,
    required this.title,
    required this.accent,
    required this.tasks,
    this.targetStatus,
    this.targetSectionId,
    this.clearSectionId = false,
  });
}

/// Linear-style Kanban board supporting Status and Project Section columns,
/// cross-column and intra-column FractionalIndex drag-and-drop, and unified
/// Quick Capture creation from column headers (§1, §4).
class TaskKanbanView extends ConsumerStatefulWidget {
  final TaskListScope scope;
  final List<Task> tasks;
  final List<Section> projectSections;
  final List<TaskStatus>? visibleStatuses;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final Map<String, List<Subtask>> subtasksByTask;
  final Map<String, List<Tag>> tagsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final String? selectedTaskId;
  final bool isDesktop;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<String>? onOpenTaskFullScreen;

  const TaskKanbanView({
    super.key,
    required this.scope,
    required this.tasks,
    required this.projectSections,
    this.visibleStatuses,
    required this.areaById,
    required this.projectById,
    required this.subtasksByTask,
    required this.tagsByTask,
    required this.today,
    required this.autoUrgentDays,
    required this.selectedTaskId,
    required this.isDesktop,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
  });

  /// Compares two tasks by their nearest date (`scheduledDate` or `deadline`),
  /// placing dated tasks before undated tasks and breaking ties by `sortOrder`.
  static int compareByNearestDate(Task a, Task b) {
    final aDate = _nearestDate(a);
    final bDate = _nearestDate(b);
    if (aDate != null && bDate != null) {
      final dateCmp = aDate.compareTo(bDate);
      if (dateCmp != 0) return dateCmp;
    } else if (aDate != null) {
      return -1;
    } else if (bDate != null) {
      return 1;
    }
    return a.sortOrder.compareTo(b.sortOrder);
  }

  static LocalDate? _nearestDate(Task task) {
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    if (scheduled != null && deadline != null) {
      return scheduled.compareTo(deadline) <= 0 ? scheduled : deadline;
    }
    return scheduled ?? deadline;
  }

  @override
  ConsumerState<TaskKanbanView> createState() => _TaskKanbanViewState();
}

class _TaskKanbanViewState extends ConsumerState<TaskKanbanView> {
  final ScrollController _horizontalController = ScrollController();
  final GlobalKey _boardKey = GlobalKey();
  Timer? _edgeScrollTimer;
  double _edgeScrollVelocity = 0.0;

  bool get _isProjectScope =>
      widget.scope.kind == TaskScopeKind.project &&
      widget.scope.targetId != null;

  bool get _isBySection =>
      _isProjectScope && ref.watch(uiPrefsProvider).kanbanGrouping == 'bySection';

  void _panHorizontal(double deltaX) {
    if (!_horizontalController.hasClients) return;
    final pos = _horizontalController.position;
    final target = (pos.pixels - deltaX).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    _horizontalController.jumpTo(target);
  }

  void _handleTaskDragUpdate(DragUpdateDetails details) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_horizontalController.hasClients) return;
    final local = box.globalToLocal(details.globalPosition);
    final width = box.size.width;
    const edgeZone = 58.0;

    if (local.dx < edgeZone) {
      final ratio = ((edgeZone - local.dx) / edgeZone).clamp(0.2, 1.0);
      _startEdgeScroll(-12.0 * ratio);
    } else if (local.dx > width - edgeZone) {
      final ratio = ((local.dx - (width - edgeZone)) / edgeZone).clamp(0.2, 1.0);
      _startEdgeScroll(12.0 * ratio);
    } else {
      _stopEdgeScroll();
    }
  }

  void _startEdgeScroll(double velocity) {
    _edgeScrollVelocity = velocity;
    _edgeScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) {
        if (!_horizontalController.hasClients || _edgeScrollVelocity == 0.0) {
          _stopEdgeScroll();
          return;
        }
        final pos = _horizontalController.position;
        final next = (pos.pixels + _edgeScrollVelocity).clamp(
          pos.minScrollExtent,
          pos.maxScrollExtent,
        );
        if (next != pos.pixels) {
          _horizontalController.jumpTo(next);
        }
      },
    );
  }

  void _stopEdgeScroll() {
    _edgeScrollVelocity = 0.0;
    _edgeScrollTimer?.cancel();
    _edgeScrollTimer = null;
  }

  @override
  void dispose() {
    _stopEdgeScroll();
    _horizontalController.dispose();
    super.dispose();
  }

  List<_KanbanColumnModel> _buildColumns(
    AppColors c, {
    required bool bySection,
    required List<Task> sourceTasks,
    required Set<TaskStatus> explicitlyFilteredStatuses,
  }) {
    final sorted = List<Task>.from(sourceTasks)
      ..sort(TaskKanbanView.compareByNearestDate);

    if (bySection && _isProjectScope) {
      final sortedSections = List<Section>.from(widget.projectSections)
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
      final validSectionIds = sortedSections.map((s) => s.id).toSet();
      return <_KanbanColumnModel>[
        _KanbanColumnModel(
          key: 'sec:none',
          title: 'Без секции',
          accent: c.textSecondary,
          clearSectionId: true,
          tasks: sorted
              .where(
                (t) =>
                    t.sectionId == null ||
                    !validSectionIds.contains(t.sectionId),
              )
              .toList(),
        ),
        for (final sec in sortedSections)
          _KanbanColumnModel(
            key: 'sec:${sec.id}',
            title: sec.name,
            accent: c.accentPrimary,
            targetSectionId: sec.id,
            tasks: sorted.where((t) => t.sectionId == sec.id).toList(),
          ),
      ];
    }

    final baseStatuses = widget.visibleStatuses ??
        const <TaskStatus>[
          TaskStatus.todo,
          TaskStatus.inProgress,
          TaskStatus.done,
        ];
    // Spec §4: A Kanban status hidden by board settings gets a temporary
    // visible column while explicitly requested in project filters.
    final activeStatuses = <TaskStatus>[
      ...baseStatuses,
      for (final st in TaskStatus.values)
        if (!baseStatuses.contains(st) &&
            explicitlyFilteredStatuses.contains(st))
          st,
    ];

    Color colorForStatus(TaskStatus s) => switch (s) {
          TaskStatus.todo => c.textSecondary,
          TaskStatus.inProgress => c.accentPrimary,
          TaskStatus.done => c.semanticSuccess,
          TaskStatus.cancelled => c.semanticDanger,
        };

    return <_KanbanColumnModel>[
      for (final status in activeStatuses)
        _KanbanColumnModel(
          key: 'status:${status.value}',
          title: status.label,
          accent: colorForStatus(status),
          targetStatus: status,
          tasks: sorted
              .where((t) => TaskStatus.fromValue(t.status) == status)
              .toList(),
        ),
    ];
  }

  Future<void> _openQuickCaptureForColumn(_KanbanColumnModel column) async {
    final projectId =
        widget.scope.kind == TaskScopeKind.project ? widget.scope.targetId : null;
    final areaId =
        widget.scope.kind == TaskScopeKind.area ? widget.scope.targetId : null;
    final project = projectId != null ? widget.projectById[projectId] : null;
    final area = areaId != null ? widget.areaById[areaId] : null;

    await openUnifiedQuickCapture(
      context,
      ref,
      initialContext: CaptureContext(
        scheduledDate:
            widget.scope.kind == TaskScopeKind.upcoming ? widget.today : null,
        projectId: projectId,
        projectName: project?.name,
        areaId: areaId,
        areaName: area?.name,
        sectionId: column.clearSectionId ? null : column.targetSectionId,
        sectionName: column.clearSectionId
            ? null
            : (column.targetSectionId != null ? column.title : null),
        status: column.targetStatus?.value,
        source: 'kanban',
      ),
    );
  }

  Future<void> _dropTaskIntoColumn({
    required Task dragged,
    required _KanbanColumnModel column,
    required int targetIndex,
    required bool canEdit,
  }) async {
    if (!canEdit) return;
    final repo = ref.read(taskRepositoryProvider);
    final listWithoutDragged =
        column.tasks.where((t) => t.id != dragged.id).toList();
    final clampedIdx = targetIndex.clamp(0, listWithoutDragged.length);
    final prevOrder =
        clampedIdx > 0 ? listWithoutDragged[clampedIdx - 1].sortOrder : null;
    final nextOrder = clampedIdx < listWithoutDragged.length
        ? listWithoutDragged[clampedIdx].sortOrder
        : null;
    final newSortOrder =
        TaskViewHelpers.safeSortOrderBetween(prevOrder, nextOrder);

    final currentStatus = TaskStatus.fromValue(dragged.status);
    final targetStatus = column.targetStatus;

    // Events cannot be checked off / marked done.
    if (dragged.isEvent && targetStatus != null && targetStatus.isClosed) {
      return;
    }

    // If moving a recurring task into `done`, execute recurrence cycle.
    if (targetStatus == TaskStatus.done &&
        !currentStatus.isClosed &&
        RecurrenceRule.tryParse(dragged.recurrenceJson) != null) {
      await repo.toggleTaskCompletion(dragged, today: widget.today);
      return;
    }

    final extra = <String, Object?>{};
    if (targetStatus != null && targetStatus != currentStatus) {
      extra['status'] = targetStatus.value;
      extra['completedAt'] = targetStatus.isClosed
          ? DateTime.now().millisecondsSinceEpoch
          : null;
    }

    final updateSection = column.clearSectionId || column.targetSectionId != null;
    await repo.reorderTask(
      taskId: dragged.id,
      newSortOrder: newSortOrder,
      sectionId: column.clearSectionId ? null : column.targetSectionId,
      updateSectionId: updateSection,
      extraFields: extra,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final projectId = _isProjectScope ? widget.scope.targetId! : null;
    final projectFilter = projectId != null
        ? ref.watch(projectFilterForProvider(projectId))
        : ProjectFilterConfig.empty;
    final access = projectId != null
        ? ref.watch(projectAccessEvaluatorProvider(projectId))
        : null;
    final canCreate = access?.canCreate ?? true;
    final canEdit = access?.canEdit ?? true;
    final canManageSections = access?.canManageSections ?? true;

    final effectiveTasks = projectId != null
        ? ref.watch(authorizedFilteredProjectTasksProvider(projectId))
        : widget.tasks;

    final bySection = _isBySection;
    final columns = _buildColumns(
      c,
      bySection: bySection,
      sourceTasks: effectiveTasks,
      explicitlyFilteredStatuses: projectFilter.statuses,
    );

    if (projectId != null &&
        projectFilter.hasActiveFilters &&
        effectiveTasks.isEmpty) {
      return EmptyState(
        icon: Icons.filter_list_off_rounded,
        title: 'Нет задач по этим фильтрам',
        description: 'Измените или сбросьте фильтры проекта.',
        action: AppButton(
          label: 'Сбросить',
          onPressed: () =>
              ref.read(projectFiltersProvider.notifier).resetFor(projectId),
        ),
      );
    }

    return LayoutBuilder(
      key: _boardKey,
      builder: (context, constraints) {
        final screenW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final hPad = AppSpacing.pagePadding(widget.isDesktop);
        final columnWidth = widget.isDesktop
            ? (columns.isEmpty
                ? 292.0
                : math.max(
                    240.0,
                    (screenW - hPad * 2 - math.max(0, columns.length - 1) * 12) /
                        columns.length,
                  ))
            : (screenW - 44).clamp(260.0, 340.0).toDouble();

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate:
              widget.isDesktop ? (d) => _panHorizontal(d.delta.dx) : null,
          child: Scrollbar(
            controller: _horizontalController,
            thumbVisibility: widget.isDesktop,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const <PointerDeviceKind>{
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: ListView.separated(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                physics: widget.isDesktop
                    ? const ClampingScrollPhysics()
                    : _KanbanSnapScrollPhysics(
                        itemExtent: columnWidth + 12,
                      ),
                padding: EdgeInsets.symmetric(
                  horizontal: hPad,
                  vertical: 14,
                ),
                itemCount: columns.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, colIndex) {
                  final col = columns[colIndex];
                  final addTooltip = col.clearSectionId
                      ? 'Новая задача без секции'
                      : (col.targetSectionId != null
                          ? 'Новая задача в секции «${col.title}»'
                          : 'Новая задача со статусом «${col.title}»');

                  return RepaintBoundary(
                    child: SizedBox(
                      width: columnWidth,
                      child: _KanbanColumnWidget(
                        column: col,
                        selectedTaskId: widget.selectedTaskId,
                        isDesktop: widget.isDesktop,
                        canCreate: canCreate,
                        canEdit: canEdit,
                        addTooltip:
                            canCreate ? addTooltip : 'Нет права «Создаёт»',
                        areaById: widget.areaById,
                        projectById: widget.projectById,
                        subtasksByTask: widget.subtasksByTask,
                        tagsByTask: widget.tagsByTask,
                        today: widget.today,
                        autoUrgentDays: widget.autoUrgentDays,
                        onDropAt: (task, index) => _dropTaskIntoColumn(
                          dragged: task,
                          column: col,
                          targetIndex: index,
                          canEdit: canEdit,
                        ),
                        onQuickAdd: () => _openQuickCaptureForColumn(col),
                        onOpenTask: widget.onOpenTask,
                        onOpenTaskFullScreen: widget.onOpenTaskFullScreen,
                        onToggleComplete: (task) {
                          if (!canEdit) return;
                          ref
                              .read(taskRepositoryProvider)
                              .toggleTaskCompletion(task, today: widget.today);
                        },
                        onPanBoard: widget.isDesktop ? _panHorizontal : null,
                        onTaskDragUpdate: _handleTaskDragUpdate,
                        onTaskDragEnd: _stopEdgeScroll,
                        onDeleteSection: bySection &&
                                col.targetSectionId != null &&
                                canManageSections
                            ? () async {
                                final secId = col.targetSectionId!;
                                final confirmed =
                                    await showConfirmDeleteDialog(
                                  context,
                                  title: 'Удалить секцию «${col.title}»?',
                                  message:
                                      'Задачи останутся в проекте без секции.',
                                );
                                if (!confirmed) return;
                                await ref
                                    .read(taskRepositoryProvider)
                                    .deleteSection(secId);
                              }
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KanbanColumnWidget extends StatelessWidget {
  final _KanbanColumnModel column;
  final String? selectedTaskId;
  final bool isDesktop;
  final bool canCreate;
  final bool canEdit;
  final String addTooltip;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final Map<String, List<Subtask>> subtasksByTask;
  final Map<String, List<Tag>> tagsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final void Function(Task task, int targetIndex) onDropAt;
  final VoidCallback onQuickAdd;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<String>? onOpenTaskFullScreen;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<double>? onPanBoard;
  final ValueChanged<DragUpdateDetails>? onTaskDragUpdate;
  final VoidCallback? onTaskDragEnd;
  final VoidCallback? onDeleteSection;

  const _KanbanColumnWidget({
    required this.column,
    required this.selectedTaskId,
    required this.isDesktop,
    required this.canCreate,
    required this.canEdit,
    required this.addTooltip,
    required this.areaById,
    required this.projectById,
    required this.subtasksByTask,
    required this.tagsByTask,
    required this.today,
    required this.autoUrgentDays,
    required this.onDropAt,
    required this.onQuickAdd,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
    required this.onToggleComplete,
    this.onPanBoard,
    this.onTaskDragUpdate,
    this.onTaskDragEnd,
    this.onDeleteSection,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => canEdit,
      onAcceptWithDetails: (details) =>
          onDropAt(details.data, column.tasks.length),
      builder: (context, candidateData, rejectedData) {
        final isColumnTargeted = candidateData.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: c.bgSurface1,
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(
              color: isColumnTargeted ? c.accentPrimary : c.borderSubtle,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: onPanBoard != null
                    ? (d) => onPanBoard!(d.delta.dx)
                    : null,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    isDesktop ? 8 : 6,
                    isDesktop ? 8 : 6,
                    isDesktop ? 8 : 6,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: column.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          column.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sectionTitle(c).copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${column.tasks.length}',
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(color: c.textMuted),
                        ),
                      ),
                      if (onDeleteSection != null) ...<Widget>[
                        const SizedBox(width: 4),
                        AppIconButton(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Удалить секцию',
                          size: isDesktop ? 28 : AppSpacing.touchTargetMobile,
                          iconSize: isDesktop ? 15 : 18,
                          onPressed: onDeleteSection,
                        ),
                      ],
                      const SizedBox(width: 4),
                      AppIconButton(
                        icon: canCreate
                            ? Icons.add_rounded
                            : Icons.lock_outline_rounded,
                        tooltip: addTooltip,
                        size: isDesktop
                            ? AppSpacing.controlHeightSm
                            : AppSpacing.touchTargetMobile,
                        iconSize: isDesktop ? 17 : 20,
                        onPressed: canCreate ? onQuickAdd : null,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(color: c.borderSubtle, height: 1),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: column.tasks.length + 1,
                  itemBuilder: (ctx, index) {
                    if (index == column.tasks.length) {
                      return _ColumnDropSlot(
                        height: column.tasks.isEmpty ? 64 : 20,
                        enabled: canEdit,
                        onAccept: (t) => onDropAt(t, column.tasks.length),
                      );
                    }
                    final task = column.tasks[index];
                    final subs = subtasksByTask[task.id] ?? const <Subtask>[];

                    final card = CompactTaskCard(
                      task: task,
                      project: task.projectId != null
                          ? projectById[task.projectId]
                          : null,
                      area: task.areaId != null ? areaById[task.areaId] : null,
                      tags: tagsByTask[task.id] ?? const <Tag>[],
                      subtaskDone: subs.where((s) => s.isDone).length,
                      subtaskTotal: subs.length,
                      today: today,
                      autoUrgentDays: autoUrgentDays,
                      selected: isDesktop && selectedTaskId == task.id,
                      onTap: () => onOpenTask(task.id),
                      onDoubleTap: onOpenTaskFullScreen != null
                          ? () => onOpenTaskFullScreen!(task.id)
                          : null,
                      onToggleComplete: () => onToggleComplete(task),
                    );

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _ColumnDropSlot(
                          height: 8,
                          enabled: canEdit,
                          onAccept: (t) => onDropAt(t, index),
                        ),
                        if (!canEdit)
                          card
                        else
                          TaskDraggableWrapper(
                            task: task,
                            feedbackWidth: 256,
                            onDragUpdate: onTaskDragUpdate,
                            onDragEnd: onTaskDragEnd,
                            child: card,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ColumnDropSlot extends StatelessWidget {
  final double height;
  final bool enabled;
  final ValueChanged<Task> onAccept;

  const _ColumnDropSlot({
    required this.height,
    required this.enabled,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => enabled,
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidateData, rejectedData) {
        final active = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: AppSpacing.anim(context),
          height: height,
          decoration: active
              ? BoxDecoration(
                  color: c.accentPrimary.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c.accentPrimary, width: 1.5),
                )
              : null,
        );
      },
    );
  }
}

/// Snaps smoothly to Kanban column boundaries on mobile swipes without jumping
/// multiple pages awkwardly like raw [PageScrollPhysics].
class _KanbanSnapScrollPhysics extends ScrollPhysics {
  final double itemExtent;

  const _KanbanSnapScrollPhysics({
    required this.itemExtent,
    super.parent,
  });

  @override
  _KanbanSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _KanbanSnapScrollPhysics(
      itemExtent: itemExtent,
      parent: buildParent(ancestor),
    );
  }

  double _targetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    final currentPage = position.pixels / itemExtent;
    double targetPage;
    if (velocity < -tolerance.velocity) {
      targetPage = currentPage.floorToDouble();
    } else if (velocity > tolerance.velocity) {
      targetPage = currentPage.ceilToDouble();
    } else {
      targetPage = currentPage.roundToDouble();
    }
    final target = targetPage * itemExtent;
    return target.clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _targetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity,
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}
