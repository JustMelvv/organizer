import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/shell/app_shell.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/date/local_date.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/db/trash_service.dart';
import '../../data/sync/sync_providers.dart';
import '../../platform/platform_info.dart';
import '../goals/presentation/goals_providers.dart';
import '../habits/domain/habit_engine.dart';
import '../habits/domain/habit_models.dart';
import '../habits/presentation/habits_providers.dart';
import '../health/presentation/health_providers.dart';
import '../health/presentation/widgets/daily_note_editor_screen.dart';
import '../tasks/domain/task_models.dart';
import '../tasks/presentation/tasks_providers.dart';
import '../tasks/presentation/widgets/project_area_dialogs.dart';
import '../tasks/presentation/widgets/task_detail_panel.dart';

/// Unified tabular archive of completed/cancelled tasks, archived habits, daily notes, and Trash ("Корзина").
class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({super.key});

  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<ArchiveScreen> {
  int _tabIndex = 0; // 0 = Tasks, 1 = Habits, 2 = Notes, 3 = Trash
  String _searchQuery = '';
  String? _selectedTaskId;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final today = LocalDate.today();

    final allTasks =
        ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final archivedHabits =
        ref.watch(archivedHabitsProvider).asData?.value ?? const <Habit>[];
    final deletedTasks =
        ref.watch(deletedTasksProvider).asData?.value ?? const <Task>[];
    final deletedHabits =
        ref.watch(deletedHabitsProvider).asData?.value ?? const <Habit>[];
    final deletedGoals =
        ref.watch(deletedGoalsProvider).asData?.value ?? const <Goal>[];
    final logsByHabit = ref.watch(habitLogsMapProvider);
    final healthLogsMap = ref.watch(healthLogsMapProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];

    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};

    final query = _searchQuery.trim().toLowerCase();

    final allClosedTasks = allTasks
        .where(
          (t) => t.deletedAt == null && TaskStatus.fromValue(t.status).isClosed,
        )
        .toList();
    final completedTasks = allClosedTasks.where((t) {
      if (query.isEmpty) return true;
      final projName =
          t.projectId != null ? (projectById[t.projectId]?.name ?? '') : '';
      final areaName =
          t.areaId != null ? (areaById[t.areaId]?.name ?? '') : '';
      return t.title.toLowerCase().contains(query) ||
          projName.toLowerCase().contains(query) ||
          areaName.toLowerCase().contains(query);
    }).toList()
      ..sort(
        (a, b) => (b.completedAt ?? b.updatedAt)
            .compareTo(a.completedAt ?? a.updatedAt),
      );

    final filteredHabits = archivedHabits.where((h) {
      if (query.isEmpty) return true;
      final areaName =
          h.areaId != null ? (areaById[h.areaId]?.name ?? '') : '';
      return h.name.toLowerCase().contains(query) ||
          areaName.toLowerCase().contains(query);
    }).toList();

    final allDailyNotes = healthLogsMap.entries
        .where((e) {
          final log = e.value;
          if (log.deletedAt != null) return false;
          final text = log.notesMd?.trim() ?? '';
          return text.isNotEmpty;
        })
        .map((e) => (date: e.key, log: e.value))
        .toList();
    final dailyNotes = allDailyNotes.where((e) {
      if (query.isEmpty) return true;
      final text = e.log.notesMd?.trim() ?? '';
      return text.toLowerCase().contains(query) ||
          e.date.formatFullRussian().toLowerCase().contains(query) ||
          e.date.toIsoString().contains(query);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final totalTrashCount =
        deletedTasks.length + deletedHabits.length + deletedGoals.length;
    final trashItems = <_TrashEntry>[
      for (final t in deletedTasks)
        if (query.isEmpty || t.title.toLowerCase().contains(query))
          _TrashEntry.task(t),
      for (final h in deletedHabits)
        if (query.isEmpty || h.name.toLowerCase().contains(query))
          _TrashEntry.habit(h),
      for (final g in deletedGoals)
        if (query.isEmpty || g.title.toLowerCase().contains(query))
          _TrashEntry.goal(g),
    ]..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));

    final taskRepo = ref.read(taskRepositoryProvider);
    final habitRepo = ref.read(habitRepositoryProvider);
    final goalRepo = ref.read(goalRepositoryProvider);
    final trashService = ref.read(trashServiceProvider);

    final subtitleText = query.isNotEmpty
        ? 'Найдено: задач ${completedTasks.length} из ${allClosedTasks.length} · привычек ${filteredHabits.length} из ${archivedHabits.length} · заметок ${dailyNotes.length} из ${allDailyNotes.length} · корзина ${trashItems.length} из $totalTrashCount'
        : 'Задачи: ${allClosedTasks.length} · Привычки: ${archivedHabits.length} · Заметки: ${allDailyNotes.length} · Корзина: $totalTrashCount';

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScreenHeader(
          title: 'Архив',
          subtitle: subtitleText,
          onBack: isDesktop
              ? null
              : () {
                  final back =
                      ref.read(appShellActionsProvider).returnToLastMainBranch;
                  if (back != null) {
                    back();
                  } else {
                    context.go('/today');
                  }
                },
        ),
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
          child: isDesktop
              ? Row(
                  children: <Widget>[
                    _ArchiveTabBar(
                      selectedIndex: _tabIndex,
                      tasksCount: completedTasks.length,
                      habitsCount: filteredHabits.length,
                      notesCount: dailyNotes.length,
                      trashCount: trashItems.length,
                      onSelect: (idx) => setState(() => _tabIndex = idx),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 260,
                      child: AppInput(
                        controller: _searchController,
                        compact: true,
                        showClearButton: true,
                        hintText: 'Поиск по архиву...',
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 16,
                          color: c.textMuted,
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _ArchiveTabBar(
                      selectedIndex: _tabIndex,
                      tasksCount: completedTasks.length,
                      habitsCount: filteredHabits.length,
                      notesCount: dailyNotes.length,
                      trashCount: trashItems.length,
                      expanded: true,
                      onSelect: (idx) => setState(() => _tabIndex = idx),
                    ),
                    const SizedBox(height: 8),
                    AppInput(
                      controller: _searchController,
                      compact: true,
                      showClearButton: true,
                      hintText: 'Поиск по архиву...',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: c.textMuted,
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ],
                ),
        ),
        Expanded(
          child: switch (_tabIndex) {
            0 => _buildTasksTable(
                context: context,
                c: c,
                isDesktop: isDesktop,
                tasks: completedTasks,
                projectById: projectById,
                areaById: areaById,
                onOpenTask: (t) {
                  if (isDesktop) {
                    setState(() => _selectedTaskId = t.id);
                  } else if (PlatformInfo.isWindows) {
                    ref.read(fullWindowTaskIdProvider.notifier).select(t.id);
                  } else {
                    openTaskDetailObsidian(context, taskId: t.id);
                  }
                },
                onOpenTaskFullScreen: (isDesktop || PlatformInfo.isWindows)
                    ? (t) {
                        setState(() => _selectedTaskId = t.id);
                        ref
                            .read(fullWindowTaskIdProvider.notifier)
                            .select(t.id);
                      }
                    : null,
                onRestoreTask: (t) => taskRepo.patchTask(
                  t.id,
                  const <String, Object?>{
                    'status': 'todo',
                    'completedAt': null,
                  },
                ),
                onDeleteTask: (t) async {
                  final messenger = ScaffoldMessenger.maybeOf(context);
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: 'Переместить задачу «${t.title}» в корзину?',
                    message:
                        'Задача останется в корзине ${TrashService.defaultRetentionDays} дней, затем удалится автоматически.',
                    confirmLabel: 'В корзину',
                  );
                  if (!confirmed || !mounted) return;
                  if (_selectedTaskId == t.id) {
                    setState(() => _selectedTaskId = null);
                  }
                  await taskRepo.deleteTask(t.id);
                  if (!mounted) return;
                  messenger?.hideCurrentSnackBar();
                  messenger?.showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 4),
                      persist: false,
                      content: const Text('Перемещено в корзину на 7 дней'),
                      action: SnackBarAction(
                        label: 'Отменить',
                        onPressed: () => taskRepo.restoreDeletedTask(t.id),
                      ),
                    ),
                  );
                },
              ),
            1 => _buildHabitsTable(
                context: context,
                c: c,
                isDesktop: isDesktop,
                today: today,
                habits: filteredHabits,
                logsByHabit: logsByHabit,
                areaById: areaById,
                onRestoreHabit: (h) => habitRepo.restoreHabit(h),
                onDeleteHabit: (h) async {
                  final messenger = ScaffoldMessenger.maybeOf(context);
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: 'Переместить привычку «${h.name}» в корзину?',
                    message:
                        'Привычка и её история останутся в корзине ${TrashService.defaultRetentionDays} дней.',
                    confirmLabel: 'В корзину',
                  );
                  if (!confirmed || !mounted) return;
                  await habitRepo.deleteHabit(h.id);
                  if (!mounted) return;
                  messenger?.hideCurrentSnackBar();
                  messenger?.showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 4),
                      persist: false,
                      content: const Text('Перемещено в корзину на 7 дней'),
                      action: SnackBarAction(
                        label: 'Отменить',
                        onPressed: () => habitRepo.restoreDeletedHabit(h.id),
                      ),
                    ),
                  );
                },
              ),
            2 => _buildDailyNotesList(
                context: context,
                c: c,
                isDesktop: isDesktop,
                notes: dailyNotes,
              ),
            _ => _buildTrashList(
                context: context,
                c: c,
                isDesktop: isDesktop,
                items: trashItems,
                totalTrashCount: totalTrashCount,
                hasSearchFilter: query.isNotEmpty,
                onRestore: (entry) async {
                  switch (entry.kind) {
                    case _TrashKind.task:
                      await taskRepo.restoreDeletedTask(entry.id);
                    case _TrashKind.habit:
                      await habitRepo.restoreDeletedHabit(entry.id);
                    case _TrashKind.goal:
                      await goalRepo.restoreDeletedGoal(entry.id);
                  }
                },
                onDeleteForever: (entry) async {
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: 'Удалить «${entry.title}» навсегда?',
                    message: 'Элемент будет удалён безвозвратно.',
                  );
                  if (!confirmed || !mounted) return;
                  switch (entry.kind) {
                    case _TrashKind.task:
                      await trashService.permanentlyDeleteTask(entry.id);
                    case _TrashKind.habit:
                      await trashService.permanentlyDeleteHabit(entry.id);
                    case _TrashKind.goal:
                      await trashService.permanentlyDeleteGoal(entry.id);
                  }
                },
                onEmptyTrash: () async {
                  final scopeMessage = query.isNotEmpty
                      ? 'Показанные по фильтру элементы (${trashItems.length} из $totalTrashCount) будут удалены безвозвратно. Остальные останутся в корзине.'
                      : 'Все элементы в корзине ($totalTrashCount) будут удалены безвозвратно.';
                  final confirmed = await showConfirmDeleteDialog(
                    context,
                    title: query.isNotEmpty
                        ? 'Удалить показанные элементы?'
                        : 'Очистить всю корзину?',
                    message: scopeMessage,
                  );
                  if (!confirmed || !mounted) return;
                  for (final entry in trashItems) {
                    switch (entry.kind) {
                      case _TrashKind.task:
                        await trashService.permanentlyDeleteTask(entry.id);
                      case _TrashKind.habit:
                        await trashService.permanentlyDeleteHabit(entry.id);
                      case _TrashKind.goal:
                        await trashService.permanentlyDeleteGoal(entry.id);
                    }
                  }
                },
              ),
          },
        ),
      ],
    );

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: <Widget>[
            Expanded(child: mainColumn),
            if (_tabIndex == 0 &&
                isDesktop &&
                _selectedTaskId != null &&
                allTasks.any((t) => t.id == _selectedTaskId))
              SizedBox(
                width: AppSpacing.detailPanelWidth,
                child: TaskDetailPanel(
                  taskId: _selectedTaskId!,
                  onClose: () => setState(() => _selectedTaskId = null),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksTable({
    required BuildContext context,
    required AppColors c,
    required bool isDesktop,
    required List<Task> tasks,
    required Map<String, Project> projectById,
    required Map<String, Area> areaById,
    required ValueChanged<Task> onOpenTask,
    ValueChanged<Task>? onOpenTaskFullScreen,
    required ValueChanged<Task> onRestoreTask,
    required ValueChanged<Task> onDeleteTask,
  }) {
    if (tasks.isEmpty) {
      return EmptyState(
        icon: Icons.archive_outlined,
        title: _searchQuery.trim().isNotEmpty
            ? 'Ничего не найдено'
            : 'Нет завершённых задач',
        description:
            'Завершённые и отменённые задачи можно просмотреть или вернуть в работу.',
      );
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final minTableWidth = 740.0;
        if (constraints.maxWidth < minTableWidth) {
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final t = tasks[idx];
              final status = TaskStatus.fromValue(t.status);
              final proj = t.projectId != null ? projectById[t.projectId] : null;
              final area = t.areaId != null ? areaById[t.areaId] : null;
              final contextName = proj?.name ?? area?.name;
              final completedEpoch = t.completedAt ?? t.updatedAt;
              final completedDate = LocalDate.fromDateTime(
                DateTime.fromMillisecondsSinceEpoch(completedEpoch),
              );
              return AppSurface(
                level: AppSurfaceLevel.surface1,
                padding: const EdgeInsets.all(12),
                onTap: () => onOpenTask(t),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          status == TaskStatus.done
                              ? Icons.check_circle_rounded
                              : Icons.cancel_outlined,
                          size: 16,
                          color: status == TaskStatus.done
                              ? c.semanticSuccess
                              : c.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyDesktop(c),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _StatusBadge(
                          label: status.label,
                          color: status == TaskStatus.done
                              ? c.semanticSuccess
                              : c.textMuted,
                        ),
                        if (contextName != null)
                          Text(contextName, style: AppTypography.meta(c)),
                        Text(
                          completedDate.formatShortRussian(),
                          style: AppTypography.meta(c),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        AppButton(
                          label: 'Вернуть',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.ghost,
                          onPressed: () => onRestoreTask(t),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'В корзину',
                          onPressed: () => onDeleteTask(t),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        }
        final tableWidth = constraints.maxWidth > minTableWidth
            ? constraints.maxWidth
            : minTableWidth;

        return Scrollbar(
          controller: _horizontalScrollController,
          thumbVisibility: isDesktop && tableWidth > constraints.maxWidth + 1,
          child: SingleChildScrollView(
            controller: _horizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    height: 36,
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 28 : 16,
                    ),
                    decoration: BoxDecoration(
                      color: c.bgSurface1,
                      border: Border(
                        bottom: BorderSide(color: c.borderSubtle, width: 1),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: 4,
                          child: _TableHeaderCell('ЗАДАЧА'),
                        ),
                        const SizedBox(
                          width: 112,
                          child: _TableHeaderCell('СТАТУС'),
                        ),
                        const SizedBox(
                          width: 150,
                          child: _TableHeaderCell('ПРОЕКТ / СФЕРА'),
                        ),
                        const SizedBox(
                          width: 118,
                          child: _TableHeaderCell('ЗАВЕРШЕНО'),
                        ),
                        const SizedBox(
                          width: 172,
                          child: _TableHeaderCell('ДЕЙСТВИЯ'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: tasks.length,
                      itemBuilder: (_, index) {
                        final t = tasks[index];
                        final status = TaskStatus.fromValue(t.status);
                        final proj = t.projectId != null
                            ? projectById[t.projectId]
                            : null;
                        final area =
                            t.areaId != null ? areaById[t.areaId] : null;
                        final contextName = proj?.name ?? area?.name ?? '—';
                        final contextColor =
                            proj?.colorToken ?? area?.colorToken;
                        final completedEpoch = t.completedAt ?? t.updatedAt;
                        final completedDate = LocalDate.fromDateTime(
                          DateTime.fromMillisecondsSinceEpoch(completedEpoch),
                        );
                        final isSelected =
                            isDesktop && _selectedTaskId == t.id;

                        return Container(
                          height: 46,
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop ? 28 : 16,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? c.selectedSurface : c.bgCanvas,
                            border: Border(
                              bottom: BorderSide(
                                color: c.borderSubtle,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                flex: 4,
                                child: InstantDoubleTapDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onOpenTask(t),
                                  onDoubleTap: onOpenTaskFullScreen != null
                                      ? () => onOpenTaskFullScreen(t)
                                      : null,
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        status == TaskStatus.done
                                            ? Icons.check_circle_rounded
                                            : Icons.cancel_outlined,
                                        size: 16,
                                        color: status == TaskStatus.done
                                            ? c.semanticSuccess
                                            : c.textMuted,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          t.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              AppTypography.bodyDesktop(c)
                                                  .copyWith(
                                            fontSize: 13.5,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 112,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _StatusBadge(
                                    label: status.label,
                                    color: status == TaskStatus.done
                                        ? c.semanticSuccess
                                        : c.textMuted,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 150,
                                child: Row(
                                  children: <Widget>[
                                    if (contextColor != null) ...<Widget>[
                                      ColorDot(token: contextColor, size: 6),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        contextName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.meta(c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 118,
                                child: Text(
                                  completedDate.formatShortRussian(),
                                  style: AppTypography.tabular(
                                    AppTypography.meta(c),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 172,
                                child: Row(
                                  children: <Widget>[
                                    Flexible(
                                      child: AppButton(
                                        label: 'Вернуть',
                                        size: AppButtonSize.sm,
                                        variant: AppButtonVariant.ghost,
                                        onPressed: () => onRestoreTask(t),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Удалить',
                                      onPressed: () => onDeleteTask(t),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                        color: c.textMuted,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 30,
                                        minHeight: 30,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
      },
    );
  }

  Widget _buildHabitsTable({
    required BuildContext context,
    required AppColors c,
    required bool isDesktop,
    required LocalDate today,
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required Map<String, Area> areaById,
    required ValueChanged<Habit> onRestoreHabit,
    required ValueChanged<Habit> onDeleteHabit,
  }) {
    if (habits.isEmpty) {
      return EmptyState(
        icon: Icons.medication_outlined,
        title: _searchQuery.trim().isNotEmpty
            ? 'Ничего не найдено'
            : 'Архив привычек пуст',
        description:
            'Сюда попадают архивированные привычки и завершённые курсы лекарств.',
      );
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        if (constraints.maxWidth < 740.0) {
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: habits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final h = habits[idx];
              final type = HabitType.fromValue(h.habitType);
              final area = h.areaId != null ? areaById[h.areaId] : null;
              final doneCount = (logsByHabit[h.id]?.values ?? const <HabitLog>[])
                  .where((l) => HabitEngine.isDayCompleted(h, l))
                  .length;
              final isExpiredMed = HabitEngine.isMedicationExpired(h, today);
              return AppSurface(
                level: AppSurfaceLevel.surface1,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      h.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyDesktop(c),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _StatusBadge(
                          label: type.label,
                          color: c.textSecondary,
                        ),
                        if (area != null)
                          Text(area.name, style: AppTypography.meta(c)),
                        Text('Отметок: $doneCount', style: AppTypography.meta(c)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        AppButton(
                          label: isExpiredMed ? 'Повторить' : 'Восстановить',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.ghost,
                          onPressed: () => onRestoreHabit(h),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'В корзину',
                          onPressed: () => onDeleteHabit(h),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        }
        final minTableWidth = 820.0;
        final tableWidth = constraints.maxWidth > minTableWidth
            ? constraints.maxWidth
            : minTableWidth;

        return Scrollbar(
          controller: _horizontalScrollController,
          thumbVisibility: isDesktop && tableWidth > constraints.maxWidth + 1,
          child: SingleChildScrollView(
            controller: _horizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    height: 36,
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 28 : 16,
                    ),
                    decoration: BoxDecoration(
                      color: c.bgSurface1,
                      border: Border(
                        bottom: BorderSide(color: c.borderSubtle, width: 1),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          flex: 3,
                          child: _TableHeaderCell('ПРИВЫЧКА'),
                        ),
                        const SizedBox(
                          width: 118,
                          child: _TableHeaderCell('ТИП'),
                        ),
                        const SizedBox(
                          width: 130,
                          child: _TableHeaderCell('СФЕРА'),
                        ),
                        const SizedBox(
                          width: 185,
                          child: _TableHeaderCell('КУРС / РАСПИСАНИЕ'),
                        ),
                        const SizedBox(
                          width: 82,
                          child: _TableHeaderCell('ОТМЕТОК'),
                        ),
                        const SizedBox(
                          width: 188,
                          child: _TableHeaderCell('ДЕЙСТВИЯ'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: habits.length,
                      itemBuilder: (_, index) {
                        final h = habits[index];
                        final type = HabitType.fromValue(h.habitType);
                        final area =
                            h.areaId != null ? areaById[h.areaId] : null;
                        final habitColor = c.dotColor(h.colorToken);
                        final logs = logsByHabit[h.id] ??
                            const <LocalDate, HabitLog>{};
                        final doneCount = logs.values
                            .where((l) => HabitEngine.isDayCompleted(h, l))
                            .length;
                        final medInfo =
                            HabitEngine.medicationCourseInfo(h, today);
                        final isExpiredMed =
                            HabitEngine.isMedicationExpired(h, today);
                        final String scheduleLabel;
                        if (type == HabitType.medication && medInfo != null) {
                          scheduleLabel = medInfo.totalDays != null
                              ? '${medInfo.start.formatShortRussian()} – ${medInfo.end!.formatShortRussian()} (${medInfo.totalDays} дн.)'
                              : 'с ${medInfo.start.formatShortRussian()} · без срока';
                        } else {
                          scheduleLabel =
                              HabitScheduleType.fromValue(h.scheduleType).label;
                        }

                        return Container(
                          height: 48,
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop ? 28 : 16,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgCanvas,
                            border: Border(
                              bottom: BorderSide(
                                color: c.borderSubtle,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                flex: 3,
                                child: Row(
                                  children: <Widget>[
                                    if (type == HabitType.medication)
                                      Icon(
                                        Icons.medication_outlined,
                                        size: 16,
                                        color: habitColor,
                                      )
                                    else
                                      ColorDot(color: habitColor, size: 7),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        h.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodyDesktop(c)
                                            .copyWith(fontSize: 13.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 118,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _StatusBadge(
                                    label: type.label,
                                    color: type == HabitType.medication
                                        ? habitColor
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 130,
                                child: Row(
                                  children: <Widget>[
                                    if (area != null) ...<Widget>[
                                      ColorDot(
                                        token: area.colorToken,
                                        size: 6,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        area?.name ?? '—',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.meta(c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 185,
                                child: Text(
                                  scheduleLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c),
                                ),
                              ),
                              SizedBox(
                                width: 82,
                                child: Text(
                                  '$doneCount',
                                  style: AppTypography.tabular(
                                    AppTypography.meta(c).copyWith(
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 188,
                                child: Row(
                                  children: <Widget>[
                                    Flexible(
                                      child: AppButton(
                                        label: isExpiredMed
                                            ? 'Повторить'
                                            : 'Восстановить',
                                        size: AppButtonSize.sm,
                                        variant: AppButtonVariant.ghost,
                                        onPressed: () => onRestoreHabit(h),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Удалить',
                                      onPressed: () => onDeleteHabit(h),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                        color: c.textMuted,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 30,
                                        minHeight: 30,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
      },
    );
  }

  Widget _buildDailyNotesList({
    required BuildContext context,
    required AppColors c,
    required bool isDesktop,
    required List<({LocalDate date, HealthDailyLog log})> notes,
  }) {
    if (notes.isEmpty) {
      return EmptyState(
        icon: Icons.edit_note_rounded,
        title: _searchQuery.trim().isNotEmpty
            ? 'Ничего не найдено'
            : 'Нет ежедневных заметок',
        description:
            'Ежедневные заметки появляются после записи на вкладках «Сегодня» или «Здоровье».',
      );
    }
    return ListView.separated(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(isDesktop),
        vertical: AppSpacing.lg,
      ),
      itemCount: notes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final entry = notes[i];
        final text = entry.log.notesMd!.trim();
        return AppSurface(
          level: AppSurfaceLevel.surface1,
          padding: const EdgeInsets.all(AppSpacing.lg),
          onTap: () => openDailyNoteEditor(context, entry.date),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    entry.date.formatFullRussian(),
                    style: AppTypography.sectionTitle(c)
                        .copyWith(color: c.textPrimary),
                  ),
                  const Spacer(),
                  if (entry.log.sleepHours != null)
                    Text(
                      'Сон ${entry.log.sleepHours!.toStringAsFixed(1)} ч',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: c.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyDesktop(c).copyWith(
                  fontSize: 13.5,
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
  Widget _buildTrashList({
    required BuildContext context,
    required AppColors c,
    required bool isDesktop,
    required List<_TrashEntry> items,
    required int totalTrashCount,
    required bool hasSearchFilter,
    required Future<void> Function(_TrashEntry) onRestore,
    required Future<void> Function(_TrashEntry) onDeleteForever,
    required Future<void> Function() onEmptyTrash,
  }) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.delete_outline_rounded,
        title: _searchQuery.trim().isNotEmpty
            ? 'Ничего не найдено'
            : 'Корзина пуста',
        description:
            'Удалённые задачи, привычки и цели хранятся здесь 7 дней, затем удаляются автоматически.',
      );
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.pagePadding(isDesktop),
            10,
            AppSpacing.pagePadding(isDesktop),
            4,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  hasSearchFilter
                      ? 'Показано ${items.length} из $totalTrashCount · автоудаление через ${TrashService.defaultRetentionDays} дн.'
                      : 'Удаляются автоматически через ${TrashService.defaultRetentionDays} дн.',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
              AppButton(
                label: hasSearchFilter
                    ? 'Удалить показанные (${items.length})'
                    : 'Очистить корзину ($totalTrashCount)',
                size: AppButtonSize.sm,
                variant: AppButtonVariant.ghost,
                onPressed: onEmptyTrash,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.pagePadding(isDesktop),
              vertical: 8,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) {
              final item = items[i];
              final ageDays =
                  ((nowMs - item.deletedAt) ~/ Duration.millisecondsPerDay)
                      .clamp(0, TrashService.defaultRetentionDays);
              final daysLeft =
                  (TrashService.defaultRetentionDays - ageDays).clamp(0, 7);
              final ttlLabel = daysLeft <= 0
                  ? 'Удалится сегодня'
                  : 'Осталось $daysLeft дн.';
              return AppSurface(
                level: AppSurfaceLevel.surface1,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyDesktop(c).copyWith(
                              fontWeight: FontWeight.w500,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              _StatusBadge(
                                label: item.kind.label,
                                color: c.accentPrimary,
                              ),
                              Text(
                                ttlLabel,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 11.5,
                                  color: daysLeft <= 1
                                      ? c.semanticDanger
                                      : c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: 'Восстановить',
                      size: AppButtonSize.sm,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => onRestore(item),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Удалить навсегда',
                      onPressed: () => onDeleteForever(item),
                      icon: Icon(
                        Icons.delete_forever_outlined,
                        size: 18,
                        color: c.semanticDanger,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

enum _TrashKind {
  task('Задача'),
  habit('Привычка'),
  goal('Цель');

  final String label;
  const _TrashKind(this.label);
}

class _TrashEntry {
  final String id;
  final String title;
  final _TrashKind kind;
  final int deletedAt;

  const _TrashEntry({
    required this.id,
    required this.title,
    required this.kind,
    required this.deletedAt,
  });

  factory _TrashEntry.task(Task t) => _TrashEntry(
        id: t.id,
        title: t.title,
        kind: _TrashKind.task,
        deletedAt: t.deletedAt ?? t.updatedAt,
      );

  factory _TrashEntry.habit(Habit h) => _TrashEntry(
        id: h.id,
        title: h.name,
        kind: _TrashKind.habit,
        deletedAt: h.deletedAt ?? h.updatedAt,
      );

  factory _TrashEntry.goal(Goal g) => _TrashEntry(
        id: g.id,
        title: g.title,
        kind: _TrashKind.goal,
        deletedAt: g.deletedAt ?? g.updatedAt,
      );
}

class _ArchiveTabBar extends StatelessWidget {
  final int selectedIndex;
  final int tasksCount;
  final int habitsCount;
  final int notesCount;
  final int trashCount;
  final bool expanded;
  final ValueChanged<int> onSelect;

  const _ArchiveTabBar({
    required this.selectedIndex,
    required this.tasksCount,
    required this.habitsCount,
    required this.notesCount,
    required this.trashCount,
    this.expanded = false,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final control = AppSegmentedControl<int>(
      items: <({int value, String label})>[
        (value: 0, label: 'Задачи ($tasksCount)'),
        (value: 1, label: 'Привычки ($habitsCount)'),
        (value: 2, label: 'Заметки ($notesCount)'),
        (value: 3, label: 'Корзина ($trashCount)'),
      ],
      selected: selectedIndex,
      expanded: false,
      onChanged: onSelect,
    );
    if (!expanded) return control;
    return HorizontalWheelScrollView(child: control);
  }
}

class _TableHeaderCell extends StatelessWidget {
  final String label;
  const _TableHeaderCell(this.label);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.meta(c).copyWith(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: c.textMuted,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.meta(c).copyWith(
          fontSize: 11,
          color: color,
        ),
      ),
    );
  }
}
