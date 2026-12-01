import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../widgets/project_area_dialogs.dart';
import 'task_view_shared.dart';

enum _KanbanGrouping { byStatus, bySection }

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
/// cross-column and intra-column FractionalIndex drag-and-drop, and inline add.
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
  late _KanbanGrouping _grouping;
  final ScrollController _horizontalController = ScrollController();
  final GlobalKey _boardKey = GlobalKey();
  Timer? _edgeScrollTimer;
  double _edgeScrollVelocity = 0.0;
  String? _addingColumnKey;
  final _inlineController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final saved = ref.read(uiPrefsProvider).kanbanGrouping;
    _grouping = (saved == 'bySection' &&
            widget.scope.kind == TaskScopeKind.project)
        ? _KanbanGrouping.bySection
        : _KanbanGrouping.byStatus;
  }

  @override
  void didUpdateWidget(covariant TaskKanbanView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scope.kind != TaskScopeKind.project &&
        _grouping == _KanbanGrouping.bySection) {
      _grouping = _KanbanGrouping.byStatus;
    }
  }

  void _setGrouping(_KanbanGrouping next) {
    setState(() => _grouping = next);
    ref.read(uiPrefsProvider.notifier).setKanbanGrouping(
          next == _KanbanGrouping.bySection ? 'bySection' : 'byStatus',
        );
  }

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
    _inlineController.dispose();
    super.dispose();
  }

  List<_KanbanColumnModel> _buildColumns(AppColors c) {
    final sorted = List<Task>.from(widget.tasks)
      ..sort(TaskKanbanView.compareByNearestDate);

    if (_grouping == _KanbanGrouping.bySection &&
        widget.scope.kind == TaskScopeKind.project) {
      return <_KanbanColumnModel>[
        _KanbanColumnModel(
          key: 'sec:none',
          title: 'Без секции',
          accent: c.textSecondary,
          clearSectionId: true,
          tasks: sorted.where((t) => t.sectionId == null).toList(),
        ),
        for (final sec in widget.projectSections)
          _KanbanColumnModel(
            key: 'sec:${sec.id}',
            title: sec.name,
            accent: c.accentPrimary,
            targetSectionId: sec.id,
            tasks: sorted.where((t) => t.sectionId == sec.id).toList(),
          ),
      ];
    }

    final activeStatuses = widget.visibleStatuses ??
        const <TaskStatus>[
          TaskStatus.todo,
          TaskStatus.inProgress,
          TaskStatus.done,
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

  Future<void> _dropTaskIntoColumn({
    required Task dragged,
    required _KanbanColumnModel column,
    required int targetIndex,
  }) async {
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
    if (column.clearSectionId) {
      extra['sectionId'] = null;
    } else if (column.targetSectionId != null) {
      extra['sectionId'] = column.targetSectionId;
    }

    await repo.reorderTask(
      taskId: dragged.id,
      newSortOrder: newSortOrder,
      extraFields: extra,
    );
  }

  Future<void> _submitInlineAdd(_KanbanColumnModel column) async {
    final title = _inlineController.text.trim();
    if (title.isEmpty) {
      setState(() => _addingColumnKey = null);
      return;
    }
    _inlineController.clear();
    setState(() => _addingColumnKey = null);

    await ref.read(taskRepositoryProvider).createTask(
          title: title,
          areaId: widget.scope.kind == TaskScopeKind.area
              ? widget.scope.targetId
              : null,
          projectId: widget.scope.kind == TaskScopeKind.project
              ? widget.scope.targetId
              : null,
          sectionId: column.targetSectionId,
          status: column.targetStatus ?? TaskStatus.todo,
          scheduledDate: widget.scope.kind == TaskScopeKind.upcoming
              ? widget.today
              : null,
        );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isProject = widget.scope.kind == TaskScopeKind.project &&
        widget.scope.targetId != null;
    final columns = _buildColumns(c);
    final screenW = MediaQuery.sizeOf(context).width;
    final columnWidth = widget.isDesktop
        ? 292.0
        : (screenW - 44).clamp(260.0, 340.0).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding(widget.isDesktop),
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: Row(
            children: <Widget>[
              Text('Колонки:', style: AppTypography.meta(c)),
              const SizedBox(width: 8),
              ViewTogglePill(
                label: 'По статусам',
                selected: _grouping == _KanbanGrouping.byStatus,
                onTap: () => _setGrouping(_KanbanGrouping.byStatus),
              ),
              const SizedBox(width: 6),
              ViewTogglePill(
                label: 'По секциям',
                selected: _grouping == _KanbanGrouping.bySection,
                onTap: isProject
                    ? () => _setGrouping(_KanbanGrouping.bySection)
                    : null,
              ),
              if (isProject && _grouping == _KanbanGrouping.bySection) ...<Widget>[
                const Spacer(),
                AppButton(
                  label: '+ Секция',
                  size: AppButtonSize.sm,
                  onPressed: () => showCreateSectionDialog(
                    context,
                    onSubmit: (name) => ref
                        .read(taskRepositoryProvider)
                        .createSection(
                          projectId: widget.scope.targetId!,
                          name: name,
                        ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          key: _boardKey,
          child: GestureDetector(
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
                    horizontal: AppSpacing.pagePadding(widget.isDesktop),
                    vertical: 14,
                  ),
                  itemCount: columns.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, colIndex) {
                    final col = columns[colIndex];
                    return RepaintBoundary(
                      child: SizedBox(
                        width: columnWidth,
                        child: _KanbanColumnWidget(
                          column: col,
                          isAdding: _addingColumnKey == col.key,
                          inlineController: _inlineController,
                          selectedTaskId: widget.selectedTaskId,
                          isDesktop: widget.isDesktop,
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
                          ),
                          onStartInlineAdd: () {
                            _inlineController.clear();
                            setState(() => _addingColumnKey = col.key);
                          },
                          onCancelInlineAdd: () {
                            _inlineController.clear();
                            setState(() => _addingColumnKey = null);
                          },
                          onSubmitInlineAdd: () => _submitInlineAdd(col),
                          onOpenTask: widget.onOpenTask,
                          onToggleComplete: (task) => ref
                              .read(taskRepositoryProvider)
                              .toggleTaskCompletion(task, today: widget.today),
                          onPanBoard:
                              widget.isDesktop ? _panHorizontal : null,
                          onTaskDragUpdate: _handleTaskDragUpdate,
                          onTaskDragEnd: _stopEdgeScroll,
                          onDeleteSection:
                              _grouping == _KanbanGrouping.bySection &&
                                      col.targetSectionId != null
                                  ? () async {
                                      final secId = col.targetSectionId!;
                                      final confirmed =
                                          await showConfirmDeleteDialog(
                                        context,
                                        title:
                                            'Удалить секцию «${col.title}»?',
                                        message:
                                            'Секция будет удалена, задачи внутри неё останутся без секции.',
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
          ),
        ),
      ],
    );
  }
}

class _KanbanColumnWidget extends StatelessWidget {
  final _KanbanColumnModel column;
  final bool isAdding;
  final TextEditingController inlineController;
  final String? selectedTaskId;
  final bool isDesktop;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final Map<String, List<Subtask>> subtasksByTask;
  final Map<String, List<Tag>> tagsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final void Function(Task task, int targetIndex) onDropAt;
  final VoidCallback onStartInlineAdd;
  final VoidCallback onCancelInlineAdd;
  final VoidCallback onSubmitInlineAdd;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<double>? onPanBoard;
  final ValueChanged<DragUpdateDetails>? onTaskDragUpdate;
  final VoidCallback? onTaskDragEnd;
  final VoidCallback? onDeleteSection;

  const _KanbanColumnWidget({
    required this.column,
    required this.isAdding,
    required this.inlineController,
    required this.selectedTaskId,
    required this.isDesktop,
    required this.areaById,
    required this.projectById,
    required this.subtasksByTask,
    required this.tagsByTask,
    required this.today,
    required this.autoUrgentDays,
    required this.onDropAt,
    required this.onStartInlineAdd,
    required this.onCancelInlineAdd,
    required this.onSubmitInlineAdd,
    required this.onOpenTask,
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
      onWillAcceptWithDetails: (_) => true,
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
                  padding: const EdgeInsets.fromLTRB(12, 11, 10, 9),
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
                      Text(
                        '${column.tasks.length}',
                        style: AppTypography.meta(c).copyWith(color: c.textMuted),
                      ),
                      if (onDeleteSection != null) ...<Widget>[
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: onDeleteSection,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                          tooltip: 'Удалить секцию',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 24,
                            minHeight: 24,
                          ),
                        ),
                      ],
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
                        onAccept: (t) => onDropAt(t, column.tasks.length),
                      );
                    }
                    final task = column.tasks[index];
                    final subs = subtasksByTask[task.id] ?? const <Subtask>[];
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _ColumnDropSlot(
                          height: 8,
                          onAccept: (t) => onDropAt(t, index),
                        ),
                        TaskDraggableWrapper(
                          task: task,
                          feedbackWidth: 256,
                          onDragUpdate: onTaskDragUpdate,
                          onDragEnd: onTaskDragEnd,
                          child: CompactTaskCard(
                            task: task,
                            project: task.projectId != null
                                ? projectById[task.projectId]
                                : null,
                            area:
                                task.areaId != null ? areaById[task.areaId] : null,
                            tags: tagsByTask[task.id] ?? const <Tag>[],
                            subtaskDone: subs.where((s) => s.isDone).length,
                            subtaskTotal: subs.length,
                            today: today,
                            autoUrgentDays: autoUrgentDays,
                            selected: isDesktop && selectedTaskId == task.id,
                            onTap: () => onOpenTask(task.id),
                            onToggleComplete: () => onToggleComplete(task),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Divider(color: c.borderSubtle, height: 1),
              Padding(
                padding: const EdgeInsets.all(8),
                child: isAdding
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          AppInput(
                            controller: inlineController,
                            autofocus: true,
                            hintText: 'Название задачи...',
                            onSubmitted: (_) => onSubmitInlineAdd(),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: <Widget>[
                              AppButton(
                                label: 'Отмена',
                                variant: AppButtonVariant.ghost,
                                size: AppButtonSize.sm,
                                onPressed: onCancelInlineAdd,
                              ),
                              const SizedBox(width: 6),
                              AppButton(
                                label: 'Создать',
                                variant: AppButtonVariant.primary,
                                size: AppButtonSize.sm,
                                onPressed: onSubmitInlineAdd,
                              ),
                            ],
                          ),
                        ],
                      )
                    : AppButton(
                        label: '+ Задача',
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.sm,
                        expanded: true,
                        onPressed: onStartInlineAdd,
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
  final ValueChanged<Task> onAccept;

  const _ColumnDropSlot({
    required this.height,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidateData, rejectedData) {
        final active = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: AppSpacing.animFast,
          height: active ? 24 : height,
          margin: active ? const EdgeInsets.symmetric(vertical: 2) : null,
          decoration: active
              ? BoxDecoration(
                  color: c.accentPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c.accentPrimary, width: 1),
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
