import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/ordering/fractional_index.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/sync/sync_providers.dart';
import '../../../habits/presentation/habits_providers.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../views/task_view_shared.dart';
import 'project_area_dialogs.dart';

/// Opens [TaskDetailPanel] in a full-screen Obsidian-style editorial view
/// (Title -> Compact Properties -> Full-page Markdown editor).
Future<void> openTaskDetailObsidian(
  BuildContext context, {
  required String taskId,
}) {
  final c = context.colors;
  var popped = false;
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (ctx) => Scaffold(
        backgroundColor: c.bgCanvas,
        body: SafeArea(
          child: TaskDetailPanel(
            taskId: taskId,
            fullPage: true,
            onClose: () {
              if (popped) return;
              popped = true;
              if (ctx.mounted && Navigator.of(ctx).canPop()) {
                Navigator.of(ctx).pop();
              }
            },
          ),
        ),
      ),
    ),
  );
}

/// Opens [TaskDetailPanel] in a bottom sheet on narrow viewports (< 840px).
Future<void> showTaskDetailBottomSheet(
  BuildContext context, {
  required String taskId,
}) {
  final c = context.colors;
  bool popped = false;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: c.isLight ? c.bgCanvas : c.bgSurface1,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => TaskDetailPanel(
        taskId: taskId,
        scrollController: controller,
        onClose: () {
          if (popped) return;
          popped = true;
          if (ctx.mounted && Navigator.of(ctx).canPop()) {
            Navigator.of(ctx).pop();
          }
        },
      ),
    ),
  );
}

/// Obsidian-style task & event inspector panel:
/// Side-panel mode: Title -> Description -> Subtasks -> Properties.
/// [fullPage] Obsidian mode: H1 Title -> Compact Properties -> Full-page Markdown.
class TaskDetailPanel extends ConsumerStatefulWidget {
  final String taskId;
  final VoidCallback onClose;
  final ScrollController? scrollController;
  final bool fullPage;
  final VoidCallback? onExpand;

  const TaskDetailPanel({
    super.key,
    required this.taskId,
    required this.onClose,
    this.scrollController,
    this.fullPage = false,
    this.onExpand,
  });

  @override
  ConsumerState<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends ConsumerState<TaskDetailPanel> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _descFocusNode = FocusNode();
  final _subtaskController = TextEditingController();
  final _newTagController = TextEditingController();
  final _customReminderController = TextEditingController();
  bool _previewMarkdown = false;
  bool _propertiesExpanded = true;
  bool _recurrenceExpanded = false;
  bool _remindersExpanded = false;
  bool _tagsExpanded = false;
  bool _showExtraProperties = false;
  bool _submittingSubtask = false;
  String? _subtaskError;
  int _customReminderUnitFactor = 1440; // 1 = min, 60 = hour, 1440 = day
  bool _autoClosed = false;
  String? _loadedTaskId;
  String _lastSyncedTitle = '';
  String _lastSyncedDesc = '';
  int _descRevision = 0;
  String? _descSaveError;
  Timer? _descSaveTimer;
  String? _pendingDescTaskId;

  @override
  void didUpdateWidget(covariant TaskDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) {
      unawaited(_flushDescriptionSave());
      _autoClosed = false;
    }
  }

  @override
  void dispose() {
    unawaited(_flushDescriptionSave());
    _descSaveTimer?.cancel();
    _titleController.dispose();
    _descController.dispose();
    _descFocusNode.dispose();
    _subtaskController.dispose();
    _newTagController.dispose();
    _customReminderController.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(Task task) {
    if (_loadedTaskId != task.id) {
      _loadedTaskId = task.id;
      _titleController.text = task.title;
      _descController.text = task.descriptionMd ?? '';
      _lastSyncedTitle = task.title;
      _lastSyncedDesc = task.descriptionMd ?? '';
      return;
    }
    if (task.title != _lastSyncedTitle &&
        _titleController.text == _lastSyncedTitle) {
      _titleController.text = task.title;
      _lastSyncedTitle = task.title;
    }
    final incomingDesc = task.descriptionMd ?? '';
    if (incomingDesc != _lastSyncedDesc &&
        _descController.text == _lastSyncedDesc) {
      _descController.text = incomingDesc;
      _lastSyncedDesc = incomingDesc;
    }
  }

  Future<void> _saveTitle(Task task) async {
    final next = _titleController.text.trim();
    if (next.isEmpty || next == task.title) return;
    _lastSyncedTitle = next;
    await ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      'title': next,
    });
  }

  void _scheduleDescriptionSave(Task task) {
    _pendingDescTaskId = task.id;
    _descRevision++;
    if (_descSaveError != null && mounted) {
      setState(() => _descSaveError = null);
    }
    _descSaveTimer?.cancel();
    _descSaveTimer = Timer(const Duration(milliseconds: 400), () {
      unawaited(_flushDescriptionSave());
    });
  }

  Future<void> _flushDescriptionSave() async {
    _descSaveTimer?.cancel();
    _descSaveTimer = null;
    final taskId = _pendingDescTaskId;
    if (taskId == null) return;
    _pendingDescTaskId = null;

    final rev = _descRevision;
    final raw = _descController.text;
    final next = raw.trim().isEmpty ? null : raw;
    final nextNormalized = next ?? '';
    if (nextNormalized == _lastSyncedDesc && _descSaveError == null) return;
    try {
      await ref.read(taskRepositoryProvider).patchTask(taskId, <String, Object?>{
        'descriptionMd': next,
      });
      _lastSyncedDesc = nextNormalized;
      if (mounted && _descSaveError != null) {
        setState(() => _descSaveError = null);
      }
      if (rev != _descRevision) {
        _pendingDescTaskId = taskId;
        _descSaveTimer?.cancel();
        _descSaveTimer = Timer(const Duration(milliseconds: 300), () {
          unawaited(_flushDescriptionSave());
        });
      }
    } catch (_) {
      _pendingDescTaskId = taskId;
      if (mounted) {
        setState(() => _descSaveError = 'Ошибка сохранения заметки');
      }
    }
  }

  Future<void> _saveDescription(Task task) async {
    _pendingDescTaskId = task.id;
    await _flushDescriptionSave();
  }

  Future<void> _pickDate(
    Task task, {
    required String field,
    required LocalDate? current,
  }) async {
    final picked = await TaskViewHelpers.pickLocalDate(
      context,
      initialDate: current ?? LocalDate.today(),
    );
    if (picked == null) return;
    await ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      field: picked.toIsoString(),
      if (field == 'deadline') 'suppressAutoUrgent': false,
    });
  }

  Future<void> _pickTime(Task task) async {
    final picked = await TaskViewHelpers.pickTimeString(
      context,
      initialTime: task.scheduledTime,
    );
    if (picked == null) return;
    await ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      'scheduledTime': picked,
    });
  }

  RecurrenceRule _buildMonthlyRule({
    required Task task,
    required RecurrenceDateAnchor anchor,
    int? explicitDayOfMonth,
    int? explicitDeadlineDay,
  }) {
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    final monthOffset = (sched != null && dead != null)
        ? ((dead.year - sched.year) * 12 + (dead.month - sched.month))
        : null;
    return RecurrenceRule(
      mode: RecurrenceMode.calendar,
      unit: RecurrenceUnit.monthly,
      dayOfMonth: explicitDayOfMonth ?? sched?.day,
      deadlineDayOfMonth: explicitDeadlineDay ?? dead?.day,
      deadlineMonthOffset: monthOffset,
      dateAnchor: anchor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final task = tasks.where((t) => t.id == widget.taskId).firstOrNull;

    if (task == null) {
      if (!_autoClosed) {
        _autoClosed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onClose();
        });
      }
      return const SizedBox.shrink();
    }

    _syncControllersIfNeeded(task);

    final repo = ref.read(taskRepositoryProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final sections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final allTaskTags =
        ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[];
    final allSubtasks =
        ref.watch(allSubtasksProvider).asData?.value ?? const <Subtask>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final linkedHabit = task.linkedHabitId != null
        ? habits.where((h) => h.id == task.linkedHabitId).firstOrNull
        : null;
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final autoUrgentDays = settings?.autoUrgentDays ?? 2;
    final defaultReminderOffsets = TaskReminderHelper.parseDefaultOffsets(
      settings?.defaultTaskRemindersJson,
    );
    final taskCustomReminders =
        TaskReminderHelper.parseOffsets(task.reminderOffsetsJson);
    final effectiveReminders = taskCustomReminders ?? defaultReminderOffsets;

    final today = LocalDate.today();
    final taskStatus = TaskStatus.fromValue(task.status);
    final autoUrgent = TaskUrgencyHelper.isAutoUrgent(
      task,
      today,
      thresholdDays: autoUrgentDays,
    );
    final attachedTagIds = allTaskTags
        .where((tt) => tt.taskId == task.id)
        .map((tt) => tt.tagId)
        .toSet();
    final taskSubtasks =
        allSubtasks.where((s) => s.taskId == task.id).toList();
    final projectSections = task.projectId == null
        ? const <Section>[]
        : sections.where((s) => s.projectId == task.projectId).toList();

    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    final recurrence = RecurrenceRule.tryParse(task.recurrenceJson);
    final project = task.projectId != null
        ? projects.where((p) => p.id == task.projectId).firstOrNull
        : null;
    final area = task.areaId != null
        ? areas.where((a) => a.id == task.areaId).firstOrNull
        : null;
    final section = task.sectionId != null
        ? projectSections.where((s) => s.id == task.sectionId).firstOrNull
        : null;

    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;

    return Container(
      decoration: BoxDecoration(
        color: widget.fullPage ? c.bgCanvas : c.bgSurface1,
        border: widget.fullPage
            ? null
            : Border(
                left: BorderSide(color: c.borderSubtle, width: 1),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Compact Obsidian-style header
          Container(
            height: 44,
            padding: EdgeInsets.symmetric(
              horizontal: widget.fullPage ? (isDesktop ? 24 : 10) : 14,
            ),
            child: Row(
              children: <Widget>[
                if (widget.fullPage) ...<Widget>[
                  IconButton(
                    tooltip: isDesktop ? 'Свернуть панель' : 'Назад',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: Icon(
                      isDesktop
                          ? Icons.close_fullscreen_rounded
                          : Icons.arrow_back_rounded,
                      size: 17,
                      color: c.textSecondary,
                    ),
                    onPressed: widget.onClose,
                  ),
                  const SizedBox(width: 4),
                ],
                if (task.isEvent)
                  Icon(Icons.event_rounded, size: 17, color: c.accentPrimary)
                else
                  AppCheckbox(
                    value: taskStatus.isClosed,
                    onChanged: (_) =>
                        repo.toggleTaskCompletion(task, today: today),
                  ),
                const SizedBox(width: 8),
                if (task.isEvent)
                  Text(
                    'Событие',
                    style: AppTypography.meta(c).copyWith(
                      color: c.accentPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                else
                  PopupMenuButton<TaskStatus>(
                    color: c.cardSurface,
                    onSelected: (s) {
                      if (s == TaskStatus.done) {
                        repo.toggleTaskCompletion(task, today: today);
                      } else {
                        repo.patchTask(task.id, <String, Object?>{
                          'status': s.value,
                          'completedAt': s.isClosed
                              ? DateTime.now().millisecondsSinceEpoch
                              : null,
                        });
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<TaskStatus>>[
                      for (final s in TaskStatus.values)
                        PopupMenuItem<TaskStatus>(
                          value: s,
                          child: Text(s.label, style: AppTypography.bodyDesktop(c)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.isLight ? c.bgCanvas : c.bgSurface2,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            taskStatus.label,
                            style: AppTypography.meta(c).copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                if (!widget.fullPage && (isDesktop || widget.onExpand != null))
                  IconButton(
                    tooltip: 'Открыть во всё окно',
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(28, 28),
                      fixedSize: const Size(28, 28),
                      padding: EdgeInsets.zero,
                    ),
                    icon: Icon(
                      Icons.open_in_full_rounded,
                      size: 15,
                      color: c.textSecondary,
                    ),
                    onPressed: () async {
                      await _saveDescription(task);
                      if (!mounted) return;
                      if (widget.onExpand != null) {
                        widget.onExpand!();
                      } else {
                        ref
                            .read(fullWindowTaskIdProvider.notifier)
                            .select(task.id);
                      }
                    },
                  ),
                PopupMenuButton<String>(
                  color: c.bgSurface2,
                  tooltip: 'Ещё',
                  onSelected: (action) async {
                    if (action == 'toggle_event') {
                      await repo.patchTask(task.id, <String, Object?>{
                        'isEvent': !task.isEvent,
                        if (!task.isEvent &&
                            task.scheduledDate == null &&
                            task.deadline != null) ...<String, Object?>{
                          'scheduledDate': task.deadline,
                          'deadline': null,
                        },
                        if (!task.isEvent) 'suppressAutoUrgent': false,
                      });
                    } else if (action == 'delete') {
                      final confirmed = await showConfirmDeleteDialog(
                        context,
                        title: task.isEvent
                            ? 'Удалить событие «${task.title}»?'
                            : 'Удалить задачу «${task.title}»?',
                        message: 'Это действие нельзя отменить.',
                      );
                      if (!confirmed || !mounted) return;
                      _autoClosed = true;
                      await repo.deleteTask(task.id);
                      if (mounted) {
                        widget.onClose();
                      }
                    }
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'toggle_event',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            task.isEvent
                                ? Icons.check_box_outlined
                                : Icons.event_outlined,
                            size: 16,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            task.isEvent
                                ? 'Сделать задачей'
                                : 'Сделать событием',
                            style: AppTypography.bodyDesktop(c),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: c.semanticDanger,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Удалить',
                            style: AppTypography.bodyDesktop(c)
                                .copyWith(color: c.semanticDanger),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: Semantics(
                    button: true,
                    label: 'Ещё',
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: 17,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (!widget.fullPage)
                  IconButton(
                    tooltip: 'Закрыть',
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(28, 28),
                      fixedSize: const Size(28, 28),
                      padding: EdgeInsets.zero,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: c.textSecondary,
                    ),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
          Divider(color: c.borderSubtle, height: 1),
          Expanded(
            child: Builder(
              builder: (ctx) {
                final titleField = TextField(
                  controller: _titleController,
                  maxLines: null,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: widget.fullPage ? (isDesktop ? 26 : 22) : 18,
                    fontWeight:
                        widget.fullPage ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: widget.fullPage ? -0.5 : -0.3,
                    height: widget.fullPage ? 1.25 : 1.3,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText:
                        task.isEvent ? 'Название события' : 'Название задачи',
                    hintStyle: TextStyle(color: c.textMuted),
                  ),
                  onEditingComplete: () => _saveTitle(task),
                  onTapOutside: (_) => _saveTitle(task),
                );

                final subtasksBlock = (!task.isEvent)
                    ? <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              'Подзадачи',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11.5,
                                color: c.textMuted,
                              ),
                            ),
                            if (taskSubtasks.isNotEmpty) ...<Widget>[
                              const SizedBox(width: 6),
                              Text(
                                '${taskSubtasks.where((s) => s.isDone).length}/${taskSubtasks.length}',
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 11,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        if (taskSubtasks.isNotEmpty)
                          ReorderableListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            buildDefaultDragHandles: false,
                            itemCount: taskSubtasks.length,
                            onReorderItem: (oldIndex, newIndex) async {
                              final list = List<Subtask>.from(taskSubtasks);
                              if (oldIndex == newIndex ||
                                  oldIndex < 0 ||
                                  oldIndex >= list.length ||
                                  newIndex < 0 ||
                                  newIndex >= list.length) {
                                return;
                              }
                              final moved = list.removeAt(oldIndex);
                              list.insert(newIndex, moved);
                              final prevKey = newIndex > 0
                                  ? list[newIndex - 1].sortOrder
                                  : null;
                              final nextKey = newIndex < list.length - 1
                                  ? list[newIndex + 1].sortOrder
                                  : null;
                              final newKey =
                                  FractionalIndex.between(prevKey, nextKey);
                              await repo.reorderSubtask(
                                subtaskId: moved.id,
                                newSortOrder: newKey,
                              );
                            },
                            itemBuilder: (context, index) {
                              final sub = taskSubtasks[index];
                              return Padding(
                                key: Key('subtask_${sub.id}'),
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: <Widget>[
                                    ReorderableDragStartListener(
                                      index: index,
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.grab,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            right: 4,
                                            top: 2,
                                            bottom: 2,
                                          ),
                                          child: Icon(
                                            Icons.drag_indicator_rounded,
                                            size: 14,
                                            color: c.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                    AppCheckbox(
                                      value: sub.isDone,
                                      size: 16,
                                      onChanged: (_) => repo.toggleSubtask(sub),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        sub.title,
                                        style: AppTypography.bodyDesktop(c)
                                            .copyWith(
                                          fontSize: 13.5,
                                          color: sub.isDone
                                              ? c.textMuted
                                              : c.textPrimary,
                                          decoration: sub.isDone
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () async {
                                        final confirmed =
                                            await showConfirmDeleteDialog(
                                          context,
                                          title:
                                              'Удалить подзадачу «${sub.title}»?',
                                          message:
                                              'Это действие нельзя отменить.',
                                        );
                                        if (!confirmed) return;
                                        await repo.deleteSubtask(sub.id);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: c.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        AppInput(
                          controller: _subtaskController,
                          compact: true,
                          errorText: _subtaskError,
                          hintText: '+ Добавить подзадачу',
                          onChanged: (_) {
                            if (_subtaskError != null) {
                              setState(() => _subtaskError = null);
                            }
                          },
                          onSubmitted: (value) async {
                            final clean = value.trim();
                            if (clean.isEmpty || _submittingSubtask) return;
                            setState(() {
                              _submittingSubtask = true;
                              _subtaskError = null;
                            });
                            try {
                              await repo.addSubtask(
                                taskId: task.id,
                                title: clean,
                              );
                              if (!mounted) return;
                              _subtaskController.clear();
                            } catch (_) {
                              if (!mounted) return;
                              setState(
                                () => _subtaskError = 'Не удалось добавить',
                              );
                            } finally {
                              if (mounted) {
                                setState(() => _submittingSubtask = false);
                              }
                            }
                          },
                        ),
                      ]
                    : const <Widget>[];

                final propertiesSummaryParts = <String>[
                  if (scheduled != null)
                    scheduled.formatRelativeRussian(relativeTo: today),
                  if (!task.isEvent && deadline != null)
                    'Дедлайн ${deadline.formatShortRussian()}',
                  if (project != null) project.name,
                  if (project == null && area != null) area.name,
                  if (attachedTagIds.isNotEmpty) '#${attachedTagIds.length}',
                ];

                Widget buildPropertiesContainer(
                  List<Widget> rows, {
                  int columns = 1,
                }) {
                  if (columns <= 1) {
                    return Container(
                      decoration: BoxDecoration(
                        color: c.cardSurface,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusCard),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: rows,
                      ),
                    );
                  }

                  final items = <({Widget row, List<Widget> extras})>[];
                  for (final w in rows) {
                    if (w is Divider) continue;
                    if (w is _PropertyRow) {
                      items.add((row: w, extras: <Widget>[]));
                    } else if (items.isNotEmpty) {
                      items.last.extras.add(w);
                    }
                  }

                  final gridRows = <Widget>[];
                  for (var i = 0; i < items.length; i += columns) {
                    if (gridRows.isNotEmpty) {
                      gridRows.add(Divider(color: c.borderSubtle, height: 1));
                    }
                    final end = math.min(i + columns, items.length);
                    final chunk = items.sublist(i, end);
                    final chunkExtras = <Widget>[
                      for (final entry in chunk) ...entry.extras,
                    ];

                    gridRows.add(
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (var j = 0; j < columns; j++) ...<Widget>[
                              if (j > 0)
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color: c.borderSubtle,
                                ),
                              Expanded(
                                child: j < chunk.length
                                    ? Align(
                                        alignment: Alignment.centerLeft,
                                        child: chunk[j].row,
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                    for (final extra in chunkExtras) {
                      gridRows.add(extra);
                    }
                  }

                  return Container(
                    decoration: BoxDecoration(
                      color: c.cardSurface,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusCard),
                      border: Border.all(color: c.borderSubtle, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: gridRows,
                    ),
                  );
                }

                final propertyRows = <Widget>[
                      if (!task.isEvent) ...<Widget>[
                        _PropertyRow(
                          icon: Icons.timer_outlined,
                          label: 'Дедлайн',
                          child: _DateInlineValue(
                            date: deadline,
                            today: today,
                            emptyLabel: '—',
                            accentColor: deadline != null &&
                                    deadline <= today &&
                                    !taskStatus.isClosed
                                ? c.semanticDanger
                                : null,
                            onPick: () => _pickDate(
                              task,
                              field: 'deadline',
                              current: deadline,
                            ),
                            onToday: () => repo.patchTask(
                              task.id,
                              <String, Object?>{
                                'deadline': today.toIsoString(),
                                'suppressAutoUrgent': false,
                              },
                            ),
                            onTomorrow: () => repo.patchTask(
                              task.id,
                              <String, Object?>{
                                'deadline': today.addDays(1).toIsoString(),
                                'suppressAutoUrgent': false,
                              },
                            ),
                            onClear: deadline == null
                                ? null
                                : () => repo.patchTask(
                                      task.id,
                                      const <String, Object?>{
                                        'deadline': null,
                                        'suppressAutoUrgent': false,
                                      },
                                    ),
                          ),
                        ),
                        Divider(color: c.borderSubtle, height: 1),
                      ],
                      _PropertyRow(
                        icon: Icons.event_outlined,
                        label: task.isEvent ? 'Дата' : 'План',
                        child: _DateInlineValue(
                          date: scheduled,
                          today: today,
                          emptyLabel: '—',
                          onPick: () => _pickDate(
                            task,
                            field: 'scheduledDate',
                            current: scheduled,
                          ),
                          onToday: () => repo.patchTask(
                            task.id,
                            <String, Object?>{'scheduledDate': today.toIsoString()},
                          ),
                          onTomorrow: () => repo.patchTask(
                            task.id,
                            <String, Object?>{
                              'scheduledDate': today.addDays(1).toIsoString(),
                            },
                          ),
                          onClear: scheduled == null
                              ? null
                              : () => repo.patchTask(
                                    task.id,
                                    const <String, Object?>{
                                      'scheduledDate': null,
                                    },
                                  ),
                        ),
                      ),
                      Divider(color: c.borderSubtle, height: 1),
                      _PropertyRow(
                        icon: Icons.access_time_rounded,
                        label: 'Время',
                        child: PopupMenuButton<String>(
                          color: c.cardSurface,
                          onSelected: (choice) {
                            if (choice == 'pick') {
                              _pickTime(task);
                            } else if (choice == 'clear') {
                              repo.patchTask(
                                task.id,
                                const <String, Object?>{'scheduledTime': null},
                              );
                            } else {
                              repo.patchTask(
                                task.id,
                                <String, Object?>{'scheduledTime': choice},
                              );
                            }
                          },
                          itemBuilder: (_) => <PopupMenuEntry<String>>[
                            for (final preset in const <String>[
                              '09:00',
                              '12:00',
                              '15:00',
                              '18:00',
                            ])
                              PopupMenuItem<String>(
                                value: preset,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      task.scheduledTime == preset
                                          ? Icons.check_rounded
                                          : Icons.access_time_rounded,
                                      size: 15,
                                      color: task.scheduledTime == preset
                                          ? c.accentPrimary
                                          : c.textMuted,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      preset,
                                      style: AppTypography.bodyDesktop(c),
                                    ),
                                  ],
                                ),
                              ),
                            const PopupMenuDivider(),
                            PopupMenuItem<String>(
                              value: 'pick',
                              child: Text(
                                'Выбрать время…',
                                style: AppTypography.bodyDesktop(c),
                              ),
                            ),
                            if (task.scheduledTime != null)
                              PopupMenuItem<String>(
                                value: 'clear',
                                child: Text(
                                  'Очистить',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(color: c.semanticDanger),
                                ),
                              ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                task.scheduledTime ?? '—',
                                style: AppTypography.meta(c).copyWith(
                                  color: task.scheduledTime != null
                                      ? c.textPrimary
                                      : c.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 14,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (taskCustomReminders != null ||
                          _remindersExpanded ||
                          _showExtraProperties) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.notifications_none_rounded,
                          label: 'Напоминания',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(
                              () => _remindersExpanded = !_remindersExpanded,
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    taskCustomReminders == null
                                        ? 'По умолч.: ${TaskReminderHelper.formatSummary(defaultReminderOffsets)}'
                                        : TaskReminderHelper.formatSummary(
                                            effectiveReminders,
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta(c).copyWith(
                                      color: effectiveReminders.isNotEmpty
                                        ? c.accentPrimary
                                        : c.textMuted,
                                  ),
                                ),
                              ),
                              Icon(
                                _remindersExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_remindersExpanded &&
                          (taskCustomReminders != null ||
                              _remindersExpanded ||
                              _showExtraProperties))
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                          decoration: BoxDecoration(
                            color: c.isLight
                                ? c.bgSurface2
                                : c.bgSurface1.withValues(alpha: 0.65),
                            border: Border(
                              top: BorderSide(color: c.borderSubtle, width: 1),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _MiniChoiceChip(
                                    label: 'По умолчанию',
                                    selected: taskCustomReminders == null,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      const <String, Object?>{
                                        'reminderOffsetsJson': null,
                                      },
                                    ),
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Выкл',
                                    selected: taskCustomReminders != null &&
                                        taskCustomReminders.isEmpty,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      const <String, Object?>{
                                        'reminderOffsetsJson': '[]',
                                      },
                                    ),
                                  ),
                                  for (final offset in <int>{
                                    ...TaskReminderHelper.presets,
                                    ...effectiveReminders,
                                  }.toList()
                                    ..sort())
                                    _MiniChoiceChip(
                                      label:
                                          TaskReminderHelper.formatOffsetLabel(
                                        offset,
                                      ),
                                      selected:
                                          effectiveReminders.contains(offset),
                                      onTap: () {
                                        final next = Set<int>.from(
                                          effectiveReminders,
                                        );
                                        if (!next.add(offset)) {
                                          next.remove(offset);
                                        }
                                        repo.patchTask(
                                          task.id,
                                          <String, Object?>{
                                            'reminderOffsetsJson':
                                                TaskReminderHelper.encodeOffsets(
                                              next,
                                            ),
                                          },
                                        );
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: AppInput(
                                      controller: _customReminderController,
                                      compact: true,
                                      keyboardType: TextInputType.number,
                                      hintText: 'За N...',
                                      onSubmitted: (_) {
                                        final val = int.tryParse(
                                          _customReminderController.text.trim(),
                                        );
                                        if (val == null || val < 0) return;
                                        final mins =
                                            val * _customReminderUnitFactor;
                                        if (mins > 525600) return;
                                        _customReminderController.clear();
                                        final next = <int>{
                                          ...effectiveReminders,
                                          mins,
                                        };
                                        repo.patchTask(
                                          task.id,
                                          <String, Object?>{
                                            'reminderOffsetsJson':
                                                TaskReminderHelper.encodeOffsets(
                                              next,
                                            ),
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  for (final unit in const <(int, String)>[
                                    (1, 'мин'),
                                    (60, 'ч'),
                                    (1440, 'дн'),
                                  ]) ...<Widget>[
                                    _MiniChoiceChip(
                                      label: unit.$2,
                                      selected:
                                          _customReminderUnitFactor == unit.$1,
                                      onTap: () => setState(
                                        () =>
                                            _customReminderUnitFactor = unit.$1,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  AppButton(
                                    label: '+',
                                    size: AppButtonSize.sm,
                                    onPressed: () {
                                      final val = int.tryParse(
                                        _customReminderController.text.trim(),
                                      );
                                      if (val == null || val < 0) return;
                                      final mins =
                                          val * _customReminderUnitFactor;
                                      if (mins > 525600) return;
                                      _customReminderController.clear();
                                      final next = <int>{
                                        ...effectiveReminders,
                                        mins,
                                      };
                                      repo.patchTask(
                                        task.id,
                                        <String, Object?>{
                                          'reminderOffsetsJson':
                                              TaskReminderHelper.encodeOffsets(
                                            next,
                                          ),
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                              if (task.scheduledTime == null &&
                                  (scheduled != null ||
                                      deadline != null)) ...<Widget>[
                                const SizedBox(height: 6),
                                Text(
                                  'Время не задано — напоминание сработает от 09:00',
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: c.textMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      Divider(color: c.borderSubtle, height: 1),
                      _PropertyRow(
                        icon: Icons.flag_outlined,
                        label: 'Приоритет',
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            _FlagToggleChip(
                              icon: Icons.flag_rounded,
                              label: 'Важно',
                              active: task.isImportant,
                              activeColor: c.semanticImportant,
                              onTap: () => repo.patchTask(
                                task.id,
                                <String, Object?>{
                                  'isImportant': !task.isImportant,
                                },
                              ),
                            ),
                            if (!task.isEvent)
                              _FlagToggleChip(
                                icon: Icons.bolt_rounded,
                                label: autoUrgent && !task.isUrgent
                                    ? 'Срочно (авто)'
                                    : 'Срочно',
                                active: task.isUrgent || autoUrgent,
                                activeColor: c.semanticDanger,
                                trailingIcon: autoUrgent && !task.isUrgent
                                    ? Icons.schedule_rounded
                                    : null,
                                onTap: () {
                                  if (task.isUrgent) {
                                    repo.patchTask(task.id, <String, Object?>{
                                      'isUrgent': false,
                                      if (autoUrgent) 'suppressAutoUrgent': true,
                                    });
                                  } else if (autoUrgent) {
                                    repo.patchTask(task.id, <String, Object?>{
                                      'suppressAutoUrgent': true,
                                    });
                                  } else {
                                    repo.patchTask(task.id, <String, Object?>{
                                      'isUrgent': true,
                                    });
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                      if (recurrence != null ||
                          _recurrenceExpanded ||
                          _showExtraProperties) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.repeat_rounded,
                          label: 'Повтор',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(
                              () => _recurrenceExpanded = !_recurrenceExpanded,
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    recurrence?.formatRussian() ?? 'Нет',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta(c).copyWith(
                                      color: recurrence != null
                                          ? c.accentPrimary
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  _recurrenceExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 15,
                                  color: c.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_recurrenceExpanded)
                          Container(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                          decoration: BoxDecoration(
                            color: c.isLight
                                ? c.bgSurface2
                                : c.bgSurface1.withValues(alpha: 0.65),
                            border: Border(
                              top: BorderSide(color: c.borderSubtle, width: 1),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _MiniChoiceChip(
                                    label: 'Нет',
                                    selected: recurrence == null,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      const <String, Object?>{
                                        'recurrenceJson': null,
                                      },
                                    ),
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Ежедневно',
                                    selected: recurrence?.mode ==
                                            RecurrenceMode.calendar &&
                                        recurrence?.unit ==
                                            RecurrenceUnit.daily,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      <String, Object?>{
                                        'recurrenceJson': const RecurrenceRule(
                                          mode: RecurrenceMode.calendar,
                                          unit: RecurrenceUnit.daily,
                                        ).toJsonString(),
                                      },
                                    ),
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Еженедельно',
                                    selected: recurrence?.mode ==
                                            RecurrenceMode.calendar &&
                                        recurrence?.unit ==
                                            RecurrenceUnit.weekly,
                                    onTap: () {
                                      final anchorWd =
                                          (scheduled ?? deadline ?? today)
                                              .weekday;
                                      repo.patchTask(
                                        task.id,
                                        <String, Object?>{
                                          'recurrenceJson': RecurrenceRule(
                                            mode: RecurrenceMode.calendar,
                                            unit: RecurrenceUnit.weekly,
                                            weekdays: <int>[anchorWd],
                                          ).toJsonString(),
                                        },
                                      );
                                    },
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Ежемесячно',
                                    selected: recurrence?.mode ==
                                            RecurrenceMode.calendar &&
                                        recurrence?.unit ==
                                            RecurrenceUnit.monthly,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      <String, Object?>{
                                        'recurrenceJson': _buildMonthlyRule(
                                          task: task,
                                          anchor: RecurrenceDateAnchor.fixed,
                                        ).toJsonString(),
                                      },
                                    ),
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Ежегодно',
                                    selected: recurrence?.mode ==
                                            RecurrenceMode.calendar &&
                                        recurrence?.unit ==
                                            RecurrenceUnit.yearly,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      <String, Object?>{
                                        'recurrenceJson': const RecurrenceRule(
                                          mode: RecurrenceMode.calendar,
                                          unit: RecurrenceUnit.yearly,
                                        ).toJsonString(),
                                      },
                                    ),
                                  ),
                                  _MiniChoiceChip(
                                    label: 'Через 3 дн. после',
                                    selected: recurrence?.mode ==
                                            RecurrenceMode.afterCompletion &&
                                        recurrence?.interval == 3,
                                    onTap: () => repo.patchTask(
                                      task.id,
                                      <String, Object?>{
                                        'recurrenceJson': const RecurrenceRule(
                                          mode: RecurrenceMode.afterCompletion,
                                          unit: RecurrenceUnit.daily,
                                          interval: 3,
                                        ).toJsonString(),
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              if (recurrence != null &&
                                  recurrence.mode == RecurrenceMode.calendar &&
                                  recurrence.unit ==
                                      RecurrenceUnit.weekly) ...<Widget>[
                                const SizedBox(height: 8),
                                Text(
                                  'Дни недели',
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: c.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: <Widget>[
                                    for (var wd = 1; wd <= 7; wd++)
                                      _MiniChoiceChip(
                                        label: LocalDate
                                            .shortWeekdayNames[wd - 1],
                                        selected:
                                            recurrence.weekdays.contains(wd),
                                        onTap: () {
                                          final nextDays = Set<int>.from(
                                            recurrence.weekdays,
                                          );
                                          if (!nextDays.add(wd)) {
                                            nextDays.remove(wd);
                                          }
                                          final sorted = nextDays.toList()
                                            ..sort();
                                          repo.patchTask(
                                            task.id,
                                            <String, Object?>{
                                              'recurrenceJson': RecurrenceRule(
                                                mode: RecurrenceMode.calendar,
                                                unit: RecurrenceUnit.weekly,
                                                interval: recurrence.interval,
                                                weekdays: sorted,
                                              ).toJsonString(),
                                            },
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ],
                              if (recurrence != null &&
                                  recurrence.mode == RecurrenceMode.calendar &&
                                  recurrence.unit ==
                                      RecurrenceUnit.monthly) ...<Widget>[
                                const SizedBox(height: 8),
                                Text(
                                  'Режим дат месяца',
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: c.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: <Widget>[
                                    for (final anchor
                                        in RecurrenceDateAnchor.values)
                                      _MiniChoiceChip(
                                        label: anchor.label,
                                        selected:
                                            recurrence.dateAnchor == anchor,
                                        onTap: () => repo.patchTask(
                                          task.id,
                                          <String, Object?>{
                                            'recurrenceJson': _buildMonthlyRule(
                                              task: task,
                                              anchor: anchor,
                                              explicitDayOfMonth:
                                                  anchor ==
                                                          RecurrenceDateAnchor
                                                              .relative
                                                      ? scheduled?.day
                                                      : recurrence.dayOfMonth,
                                              explicitDeadlineDay:
                                                  anchor ==
                                                          RecurrenceDateAnchor
                                                              .relative
                                                      ? deadline?.day
                                                      : recurrence
                                                          .deadlineDayOfMonth,
                                            ).toJsonString(),
                                          },
                                        ),
                                      ),
                                    _MiniChoiceChip(
                                      label: '1-й день',
                                      selected: recurrence.dayOfMonth == 1 ||
                                          recurrence.deadlineDayOfMonth == 1,
                                      onTap: () {
                                        final isFirst =
                                            recurrence.dayOfMonth == 1 ||
                                                recurrence.deadlineDayOfMonth ==
                                                    1;
                                        repo.patchTask(
                                          task.id,
                                          <String, Object?>{
                                            'recurrenceJson': _buildMonthlyRule(
                                              task: task,
                                              anchor: RecurrenceDateAnchor.fixed,
                                              explicitDayOfMonth: isFirst
                                                  ? scheduled?.day
                                                  : ((scheduled != null ||
                                                          deadline == null)
                                                      ? 1
                                                      : null),
                                              explicitDeadlineDay: isFirst
                                                  ? deadline?.day
                                                  : (deadline != null
                                                      ? 1
                                                      : null),
                                            ).toJsonString(),
                                          },
                                        );
                                      },
                                    ),
                                    _MiniChoiceChip(
                                      label: 'Последний день',
                                      selected: recurrence.dayOfMonth == -1 ||
                                          recurrence.deadlineDayOfMonth == -1,
                                      onTap: () {
                                        final isLast =
                                            recurrence.dayOfMonth == -1 ||
                                                recurrence.deadlineDayOfMonth ==
                                                    -1;
                                        repo.patchTask(
                                          task.id,
                                          <String, Object?>{
                                            'recurrenceJson': _buildMonthlyRule(
                                              task: task,
                                              anchor: RecurrenceDateAnchor.fixed,
                                              explicitDayOfMonth: isLast
                                                  ? scheduled?.day
                                                  : ((scheduled != null ||
                                                          deadline == null)
                                                      ? -1
                                                      : null),
                                              explicitDeadlineDay: isLast
                                                  ? deadline?.day
                                                  : (deadline != null
                                                      ? -1
                                                      : null),
                                            ).toJsonString(),
                                          },
                                        );
                                      },
                                    ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.folder_outlined,
                        label: 'Проект',
                        child: PopupMenuButton<String>(
                          color: c.cardSurface,
                          onSelected: (val) {
                            if (val == 'none') {
                              repo.patchTask(task.id, const <String, Object?>{
                                'projectId': null,
                                'sectionId': null,
                              });
                            } else {
                              final pr = projects
                                  .where((p) => p.id == val)
                                  .firstOrNull;
                              repo.patchTask(task.id, <String, Object?>{
                                'projectId': val,
                                'sectionId': null,
                                if (pr?.areaId != null) 'areaId': pr!.areaId,
                              });
                            }
                          },
                          itemBuilder: (_) => <PopupMenuEntry<String>>[
                            PopupMenuItem<String>(
                              value: 'none',
                              child: Text(
                                'Без проекта',
                                style: AppTypography.bodyDesktop(c),
                              ),
                            ),
                            for (final pr in projects)
                              PopupMenuItem<String>(
                                value: pr.id,
                                child: Row(
                                  children: <Widget>[
                                    ColorDot(token: pr.colorToken, size: 6),
                                    const SizedBox(width: 8),
                                    Text(
                                      pr.name,
                                      style: AppTypography.bodyDesktop(c),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (project != null) ...<Widget>[
                                ColorDot(token: project.colorToken, size: 6),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: Text(
                                  project?.name ?? 'Без проекта',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c).copyWith(
                                    color: project != null
                                        ? c.textPrimary
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (projectSections.isNotEmpty) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.view_stream_outlined,
                          label: 'Секция',
                          child: PopupMenuButton<String>(
                            color: c.cardSurface,
                            onSelected: (val) => repo.patchTask(
                              task.id,
                              <String, Object?>{
                                'sectionId': val == 'none' ? null : val,
                              },
                            ),
                            itemBuilder: (_) => <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'none',
                                child: Text(
                                  'Без секции',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ),
                              for (final sec in projectSections)
                                PopupMenuItem<String>(
                                  value: sec.id,
                                  child: Text(
                                    sec.name,
                                    style: AppTypography.bodyDesktop(c),
                                  ),
                                ),
                            ],
                            child: Text(
                              section?.name ?? 'Без секции',
                              style: AppTypography.meta(c).copyWith(
                                color: section != null
                                    ? c.textPrimary
                                    : c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (areas.isNotEmpty) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.workspaces_outlined,
                          label: 'Сфера',
                          child: PopupMenuButton<String>(
                            color: c.cardSurface,
                            onSelected: (val) => repo.patchTask(
                              task.id,
                              <String, Object?>{
                                'areaId': val == 'none' ? null : val,
                              },
                            ),
                            itemBuilder: (_) => <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'none',
                                child: Text(
                                  'Без сферы',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ),
                              for (final a in areas)
                                PopupMenuItem<String>(
                                  value: a.id,
                                  child: Row(
                                    children: <Widget>[
                                      ColorDot(token: a.colorToken, size: 6),
                                      const SizedBox(width: 8),
                                      Text(
                                        a.name,
                                        style: AppTypography.bodyDesktop(c),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (area != null) ...<Widget>[
                                  ColorDot(token: area.colorToken, size: 6),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    area?.name ?? 'Без сферы',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta(c).copyWith(
                                      color: area != null
                                          ? c.textPrimary
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (!task.isEvent &&
                          (linkedHabit != null || _showExtraProperties)) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.loop_rounded,
                          label: 'Привычка',
                          child: PopupMenuButton<String>(
                            color: c.cardSurface,
                            onSelected: (val) => repo.patchTask(
                              task.id,
                              <String, Object?>{
                                'linkedHabitId': val == 'none' ? null : val,
                              },
                            ),
                            itemBuilder: (_) => <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'none',
                                child: Text(
                                  'Не связана',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ),
                              for (final h in habits)
                                PopupMenuItem<String>(
                                  value: h.id,
                                  child: Row(
                                    children: <Widget>[
                                      ColorDot(token: h.colorToken, size: 6),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          h.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodyDesktop(c),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    if (linkedHabit != null) ...<Widget>[
                                      ColorDot(
                                        token: linkedHabit.colorToken,
                                        size: 6,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        linkedHabit?.name ?? 'Не связана',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.meta(c).copyWith(
                                          color: linkedHabit != null
                                              ? c.textPrimary
                                              : c.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (linkedHabit != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      'Выполнение задачи отметит привычку',
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 10.5,
                                        color: c.textMuted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (attachedTagIds.isNotEmpty ||
                          _tagsExpanded ||
                          _showExtraProperties) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        _PropertyRow(
                          icon: Icons.tag_rounded,
                          label: 'Теги',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                setState(() => _tagsExpanded = !_tagsExpanded),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: attachedTagIds.isEmpty
                                      ? Text(
                                          'Добавить тег',
                                          style: AppTypography.meta(c)
                                              .copyWith(color: c.textMuted),
                                        )
                                      : Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: <Widget>[
                                            for (final t in tags.where(
                                              (tg) =>
                                                  attachedTagIds.contains(tg.id),
                                            ))
                                              Text(
                                                '#${t.name}',
                                                style: AppTypography.meta(c)
                                                    .copyWith(
                                                  color: c.dotTextColor(
                                                    t.colorToken,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                ),
                                Icon(
                                  _tagsExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 15,
                                  color: c.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_tagsExpanded)
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                            decoration: BoxDecoration(
                              color: c.isLight
                                  ? c.bgSurface2
                                  : c.bgSurface1.withValues(alpha: 0.65),
                              border: Border(
                                top: BorderSide(color: c.borderSubtle, width: 1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                if (tags.isNotEmpty) ...<Widget>[
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: <Widget>[
                                      for (final tag in tags)
                                        _MiniChoiceChip(
                                          label: '#${tag.name}',
                                          colorToken: tag.colorToken,
                                          selected:
                                              attachedTagIds.contains(tag.id),
                                          onTap: () => repo.setTaskTag(
                                            taskId: task.id,
                                            tagId: tag.id,
                                            attached:
                                                !attachedTagIds.contains(tag.id),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                AppInput(
                                  controller: _newTagController,
                                  compact: true,
                                  hintText: '+ Новый тег и Enter',
                                  onSubmitted: (value) async {
                                    final clean = value
                                        .trim()
                                        .replaceFirst(RegExp(r'^#'), '');
                                    if (clean.isEmpty) return;
                                    _newTagController.clear();
                                    final tagId = await repo.ensureTag(clean);
                                    await repo.setTaskTag(
                                      taskId: task.id,
                                      tagId: tagId,
                                      attached: true,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (taskCustomReminders == null ||
                          recurrence == null ||
                          (!task.isEvent && linkedHabit == null) ||
                          attachedTagIds.isEmpty) ...<Widget>[
                        Divider(color: c.borderSubtle, height: 1),
                        InkWell(
                          onTap: () => setState(
                            () => _showExtraProperties = !_showExtraProperties,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  _showExtraProperties
                                      ? Icons.expand_less_rounded
                                      : Icons.tune_rounded,
                                  size: 14,
                                  color: c.textMuted,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  _showExtraProperties
                                      ? 'Скрыть пустые свойства'
                                      : 'Ещё свойства',
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 12,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                ];

                final propertiesSection = buildPropertiesContainer(propertyRows);

                Widget buildDescriptionHeader() => Row(
                      children: <Widget>[
                        Text(
                          'Описание',
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11.5,
                            color: c.textMuted,
                          ),
                        ),
                        if (_descSaveError != null) ...<Widget>[
                          const SizedBox(width: 8),
                          Text(
                            _descSaveError!,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.semanticDanger,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _flushDescriptionSave,
                            child: Text(
                              'Повторить',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            if (!_previewMarkdown) {
                              await _saveDescription(task);
                            }
                            if (mounted) {
                              setState(
                                  () => _previewMarkdown = !_previewMarkdown);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              _previewMarkdown ? 'Редактор' : 'Markdown',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );

                final markdownStyleSheet = MarkdownStyleSheet(
                  p: AppTypography.bodyDesktop(c).copyWith(
                    fontSize: widget.fullPage ? 15 : 13.5,
                    height: widget.fullPage ? 1.6 : 1.45,
                  ),
                  h1: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    height: 1.3,
                  ),
                  h2: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                    height: 1.35,
                  ),
                  h3: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                  blockquoteDecoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: c.accentPrimary, width: 2.5),
                    ),
                  ),
                  blockquotePadding: const EdgeInsets.only(left: 12),
                  a: AppTypography.bodyDesktop(c).copyWith(
                    color: c.accentPrimary,
                    decoration: TextDecoration.underline,
                  ),
                  code: AppTypography.meta(c).copyWith(
                    color: c.textPrimary,
                    backgroundColor: c.isLight ? c.bgSurface2 : c.bgSurface3,
                  ),
                );

                if (widget.fullPage) {
                  return LayoutBuilder(
                    builder: (layoutCtx, viewport) {
                      final hPad = viewport.maxWidth >= 900
                          ? 40.0
                          : (viewport.maxWidth >= 600 ? 24.0 : 16.0);
                      final maxContentWidth = math.min(
                        math.max(240.0, viewport.maxWidth - hPad * 2),
                        1140.0,
                      );
                      final propColumns = maxContentWidth >= 980
                          ? 3
                          : (maxContentWidth >= 660 ? 2 : 1);
                      final responsivePropertiesSection =
                          buildPropertiesContainer(
                        propertyRows,
                        columns: propColumns,
                      );

                      return SingleChildScrollView(
                        controller: widget.scrollController,
                        padding: EdgeInsets.fromLTRB(hPad, 22, hPad, 32),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: maxContentWidth,
                              minHeight: math.max(0.0, viewport.maxHeight - 54),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                // 1. Seamless H1 Title
                                titleField,
                                const SizedBox(height: 16),

                                // 2. Compact Obsidian Properties Block
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(
                                    () => _propertiesExpanded =
                                        !_propertiesExpanded,
                                  ),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          _propertiesExpanded
                                              ? Icons.keyboard_arrow_down_rounded
                                              : Icons
                                                  .keyboard_arrow_right_rounded,
                                          size: 16,
                                          color: c.textMuted,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Свойства',
                                          style: AppTypography.meta(c).copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                        if (!_propertiesExpanded &&
                                            propertiesSummaryParts
                                                .isNotEmpty) ...<Widget>[
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              propertiesSummaryParts
                                                  .join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.meta(c)
                                                  .copyWith(
                                                fontSize: 11.5,
                                                color: c.textMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                if (_propertiesExpanded) ...<Widget>[
                                  const SizedBox(height: 6),
                                  responsivePropertiesSection,
                                ],
                                if (subtasksBlock.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 14),
                                  ...subtasksBlock,
                                ],
                                const SizedBox(height: 18),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 12),
                                buildDescriptionHeader(),
                                const SizedBox(height: 6),
                                if (_previewMarkdown)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: _descController.text.trim().isEmpty
                                        ? Text(
                                            'Нет описания',
                                            style: AppTypography.meta(c),
                                          )
                                        : MarkdownBody(
                                            data: _descController.text,
                                            selectable: true,
                                            onTapLink: (_, href, _) {
                                              if (href == null) return;
                                              final uri = Uri.tryParse(href);
                                              if (uri != null) launchUrl(uri);
                                            },
                                            styleSheet: markdownStyleSheet,
                                          ),
                                  )
                                else
                                  GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onTap: () => _descFocusNode.requestFocus(),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: math.max(
                                          240.0,
                                          viewport.maxHeight * 0.45,
                                        ),
                                      ),
                                      child: TextField(
                                        controller: _descController,
                                        focusNode: _descFocusNode,
                                        maxLines: null,
                                        minLines: 12,
                                        style: TextStyle(
                                          fontFamily: AppTypography.fontFamily,
                                          fontSize: 15,
                                          height: 1.6,
                                          color: c.textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: const EdgeInsets.only(
                                            top: 4,
                                            bottom: 48,
                                          ),
                                          hintText:
                                              'Начните писать заметку в Markdown...',
                                          hintStyle: TextStyle(
                                            color: c.textMuted,
                                          ),
                                        ),
                                        onChanged: (_) =>
                                            _scheduleDescriptionSave(task),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }

                // Side-panel / bottom-sheet compact layout (Title -> Properties -> Subtasks -> Description)
                return ListView(
                  controller: widget.scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  children: <Widget>[
                    titleField,
                    const SizedBox(height: 12),
                    Text(
                      'Свойства',
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 11.5,
                        color: c.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    propertiesSection,
                    if (subtasksBlock.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      ...subtasksBlock,
                    ],
                    const SizedBox(height: 14),
                    buildDescriptionHeader(),
                    const SizedBox(height: 5),
                    if (_previewMarkdown)
                      AppSurface(
                        level: AppSurfaceLevel.surface2,
                        padding: const EdgeInsets.all(10),
                        child: _descController.text.trim().isEmpty
                            ? Text('Нет описания', style: AppTypography.meta(c))
                            : MarkdownBody(
                                data: _descController.text,
                                selectable: true,
                                onTapLink: (_, href, _) {
                                  if (href == null) return;
                                  final uri = Uri.tryParse(href);
                                  if (uri != null) launchUrl(uri);
                                },
                                styleSheet: markdownStyleSheet,
                              ),
                      )
                    else
                      AppInput(
                        controller: _descController,
                        maxLines: 3,
                        hintText: 'Заметки, ссылки, контекст...',
                        onChanged: (_) => _scheduleDescriptionSave(task),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PropertyRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget child;

  const _PropertyRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 102,
            child: Row(
              children: <Widget>[
                Icon(icon, size: 14, color: c.textMuted),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      fontSize: 12,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _DateInlineValue extends StatelessWidget {
  final LocalDate? date;
  final LocalDate today;
  final String emptyLabel;
  final Color? accentColor;
  final VoidCallback onPick;
  final VoidCallback onToday;
  final VoidCallback onTomorrow;
  final VoidCallback? onClear;

  const _DateInlineValue({
    required this.date,
    required this.today,
    required this.emptyLabel,
    required this.onPick,
    required this.onToday,
    required this.onTomorrow,
    this.accentColor,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = date == null
        ? emptyLabel
        : date!.formatRelativeRussian(relativeTo: today);
    return PopupMenuButton<String>(
      color: c.cardSurface,
      onSelected: (choice) {
        switch (choice) {
          case 'today':
            onToday();
          case 'tomorrow':
            onTomorrow();
          case 'pick':
            onPick();
          case 'clear':
            onClear?.call();
        }
      },
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'today',
          child: Text('Сегодня', style: AppTypography.bodyDesktop(c)),
        ),
        PopupMenuItem<String>(
          value: 'tomorrow',
          child: Text('Завтра', style: AppTypography.bodyDesktop(c)),
        ),
        PopupMenuItem<String>(
          value: 'pick',
          child: Text('Выбрать дату…', style: AppTypography.bodyDesktop(c)),
        ),
        if (onClear != null) ...<PopupMenuEntry<String>>[
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'clear',
            child: Text(
              'Очистить',
              style:
                  AppTypography.bodyDesktop(c).copyWith(color: c.semanticDanger),
            ),
          ),
        ],
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: AppTypography.meta(c).copyWith(
              color: accentColor ??
                  (date != null ? c.textPrimary : c.textSecondary),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 14,
            color: c.textMuted,
          ),
        ],
      ),
    );
  }
}

class _FlagToggleChip extends StatelessWidget {
  final IconData icon;
  final IconData? trailingIcon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  const _FlagToggleChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: active ? activeColor.withValues(alpha: 0.14) : c.bgSurface1,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color:
                  active ? activeColor.withValues(alpha: 0.55) : c.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13, color: active ? activeColor : c.textMuted),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11.5,
                  color: active ? c.textPrimary : c.textSecondary,
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: 4),
                Icon(trailingIcon, size: 12, color: c.semanticWarning),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChoiceChip extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool selected;
  final VoidCallback onTap;

  const _MiniChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? (c.isLight ? c.activeFill : c.bgSurface3)
                : (c.isLight ? c.bgCanvas : c.bgSurface1),
            borderRadius: BorderRadius.circular(6),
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
      ),
    );
  }
}
