import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/date/local_date.dart';
import '../../core/parser/russian_quick_capture_parser.dart';
import '../../core/widgets/color_dot.dart';
import '../../core/widgets/quick_capture_input.dart';
import '../../data/db/app_database.dart';
import '../../data/sync/sync_providers.dart';
import '../../features/goals/domain/goal_models.dart';
import '../../features/goals/presentation/goals_providers.dart';
import '../../features/goals/presentation/widgets/goal_detail_panel.dart';
import '../../features/habits/domain/habit_engine.dart';
import '../../features/habits/domain/habit_models.dart';
import '../../features/habits/presentation/analytics/habit_detail_panel.dart';
import '../../features/habits/presentation/habits_providers.dart';
import '../../features/health/presentation/health_providers.dart';
import '../../features/tasks/domain/task_models.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/task_detail_panel.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Opens the Raycast-style Command Palette (`Ctrl+K`).
Future<void> showCommandPalette(
  BuildContext context, {
  required ValueChanged<int> onSelectBranch,
}) {
  final isLight = context.colors.isLight;
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: isLight ? 0.35 : 0.72),
    builder: (ctx) => _CommandPaletteDialog(
      onSelectBranch: onSelectBranch,
      hostContext: context,
    ),
  );
}

class _PaletteEntry {
  final String group;
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? iconColor;
  final String? shortcut;
  final bool closeOnActivate;
  final Future<void> Function() onActivate;
  final VoidCallback? onSecondaryAction;
  final String? secondaryTooltip;

  const _PaletteEntry({
    required this.group,
    required this.title,
    required this.icon,
    required this.onActivate,
    this.subtitle,
    this.iconColor,
    this.shortcut,
    this.closeOnActivate = true,
    this.onSecondaryAction,
    this.secondaryTooltip,
  });
}

class _CommandPaletteDialog extends ConsumerStatefulWidget {
  final ValueChanged<int> onSelectBranch;
  final BuildContext hostContext;

  const _CommandPaletteDialog({
    required this.onSelectBranch,
    required this.hostContext,
  });

  @override
  ConsumerState<_CommandPaletteDialog> createState() =>
      _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<_CommandPaletteDialog> {
  final _queryController = TextEditingController();
  final _inputFocus = FocusNode();
  final _listScrollController = ScrollController();
  final Map<int, GlobalKey> _entryKeys = <int, GlobalKey>{};
  int _selectedIndex = 0;

  void _scrollToSelected(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _entryKeys[index];
      final ctx = key?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: AppSpacing.anim(context),
          curve: AppSpacing.animCurve,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _queryController.addListener(() {
      if (mounted) {
        setState(() => _selectedIndex = 0);
      }
    });
  }

  @override
  void dispose() {
    _queryController.dispose();
    _inputFocus.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  Future<void> _activateEntry(_PaletteEntry entry) async {
    await entry.onActivate();
    if (entry.closeOnActivate && mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  List<_PaletteEntry> _buildEntries(AppColors c) {
    final rawQuery = _queryController.text;
    final trimmed = rawQuery.trim();
    final isExplicitCreate = trimmed.startsWith('>');
    final createQuery =
        isExplicitCreate ? trimmed.substring(1).trim() : trimmed;
    final searchLower = trimmed.toLowerCase();

    final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final goals = ref.watch(goalsProvider).asData?.value ?? const <Goal>[];
    final logsByHabit = ref.watch(habitLogsMapProvider);
    final today = LocalDate.today();

    final entries = <_PaletteEntry>[];

    _PaletteEntry? buildCreateEntry() {
      if (createQuery.isEmpty) return null;
      final parsed = RussianQuickCaptureParser.parse(
        createQuery,
        relativeTo: today,
        knownProjectNames: projects.map((p) => p.name).toList(),
      );
      final summaryParts = <String>[
        if (parsed.isEvent) 'Событие',
        if (parsed.scheduledDate != null)
          parsed.scheduledDate!.formatRelativeRussian(relativeTo: today),
        if (parsed.scheduledTime != null) parsed.scheduledTime!,
        if (parsed.deadline != null)
          'До ${parsed.deadline!.formatRelativeRussian(relativeTo: today)}',
        if (parsed.isImportant) 'Важно',
        if (parsed.isUrgent) 'Срочно',
        if (parsed.projectName != null) '@${parsed.projectName}',
        for (final t in parsed.tags) '#$t',
      ];
      final titleToCreate =
          parsed.cleanTitle.isEmpty ? createQuery : parsed.cleanTitle;

      return _PaletteEntry(
        group: 'Создать задачу',
        title: isExplicitCreate
            ? 'Добавить: «$titleToCreate»'
            : 'Создать задачу: «$titleToCreate»',
        subtitle: summaryParts.isEmpty ? null : summaryParts.join(' · '),
        icon: Icons.add_circle_outline_rounded,
        iconColor: c.accentPrimary,
        shortcut: isExplicitCreate ? 'Enter' : null,
        onActivate: () async {
          final effective = parsed.cleanTitle.isEmpty
              ? QuickCaptureParseResult(
                  cleanTitle: createQuery,
                  scheduledDate: null,
                  scheduledTime: null,
                  deadline: null,
                  isImportant: false,
                  isUrgent: false,
                  tags: const <String>[],
                  projectName: null,
                  tokens: const <ParsedTokenSpan>[],
                )
              : parsed;
          await createTaskFromQuickCapture(
            repo: ref.read(taskRepositoryProvider),
            parsed: effective,
            projects: projects,
          );
        },
      );
    }

    if (isExplicitCreate) {
      final createEntry = buildCreateEntry();
      if (createEntry != null) {
        entries.add(createEntry);
      }
      return entries;
    }

    // 2. Quick habit check-in for today
    final matchingHabits = habits.where((h) {
      if (searchLower.isEmpty) return true;
      return h.name.toLowerCase().contains(searchLower);
    }).take(searchLower.isEmpty ? 4 : 6);

    for (final h in matchingHabits) {
      final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
      final done = HabitEngine.isDayCompleted(h, logs[today]);
      final type = HabitType.fromValue(h.habitType);
      String sub = done ? 'Выполнено сегодня' : 'Отметить на сегодня';
      if (type == HabitType.quantitative) {
        final v = logs[today]?.value ?? 0;
        final t = h.targetValue ?? 1;
        sub = '${v.toInt()}/${t.toInt()} ${h.unit ?? ''}'.trim();
      }
      entries.add(
        _PaletteEntry(
          group: 'ПРИВЫЧКИ НА СЕГОДНЯ',
          title: h.name,
          subtitle: sub,
          icon: done
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          iconColor: done ? c.semanticSuccess : c.dotColor(h.colorToken),
          closeOnActivate: false,
          onActivate: () async {
            final repo = ref.read(habitRepositoryProvider);
            switch (type) {
              case HabitType.binary:
              case HabitType.medication:
                await repo.toggleBinaryDay(h, today);
              case HabitType.quantitative:
                await repo.incrementQuantitativeDay(h, today);
              case HabitType.anti:
                await repo.toggleAntiCleanDay(h, today);
            }
          },
          secondaryTooltip: 'Открыть детали привычки',
          onSecondaryAction: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
            widget.onSelectBranch(2);
            final width = MediaQuery.sizeOf(widget.hostContext).width;
            final canSide = width >= AppSpacing.desktopBreakpoint &&
                AppSpacing.canShowSideInspector(
                  width - AppSpacing.sidebarWidth,
                );
            if (canSide) {
              ref.read(selectedHabitIdProvider.notifier).select(h.id);
            } else {
              final host = widget.hostContext;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (host.mounted) {
                  showHabitDetailBottomSheet(host, habitId: h.id);
                }
              });
            }
          },
        ),
      );
    }

    // 3. Task search (ranked: exact > prefix > contains)
    final matchingTasksList = tasks.where((t) {
      if (t.deletedAt != null) return false;
      if (searchLower.isEmpty) {
        return !TaskStatus.fromValue(t.status).isClosed;
      }
      return t.title.toLowerCase().contains(searchLower) ||
          (t.descriptionMd ?? '').toLowerCase().contains(searchLower);
    }).toList();
    if (searchLower.isNotEmpty) {
      int rankTitle(String title) {
        final low = title.toLowerCase();
        if (low == searchLower) return 0;
        if (low.startsWith(searchLower)) return 1;
        if (low.contains(searchLower)) return 2;
        return 3;
      }

      matchingTasksList.sort(
        (a, b) => rankTitle(a.title).compareTo(rankTitle(b.title)),
      );
    }
    final matchingTasks =
        matchingTasksList.take(searchLower.isEmpty ? 4 : 8);

    for (final t in matchingTasks) {
      final closed = TaskStatus.fromValue(t.status).isClosed;
      entries.add(
        _PaletteEntry(
          group: 'ЗАДАЧИ',
          title: t.title,
          subtitle: TaskStatus.fromValue(t.status).label,
          icon: closed
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded,
          iconColor: closed ? c.textMuted : c.textSecondary,
          onActivate: () async {
            ref
                .read(taskListScopeProvider.notifier)
                .setScope(const TaskListScope.all());
            ref.read(taskViewModeProvider.notifier).setMode(TaskViewMode.list);
            widget.onSelectBranch(1);
            final width = MediaQuery.sizeOf(widget.hostContext).width;
            final canSide = width >= AppSpacing.desktopBreakpoint &&
                AppSpacing.canShowSideInspector(
                  width - AppSpacing.sidebarWidth,
                );
            if (canSide) {
              ref.read(selectedTaskIdProvider.notifier).select(t.id);
            } else if (width >= AppSpacing.desktopBreakpoint ||
                WindowsDesktopService.isSupportedRuntime) {
              ref.read(fullWindowTaskIdProvider.notifier).select(t.id);
            } else {
              final host = widget.hostContext;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (host.mounted) {
                  openTaskDetailObsidian(host, taskId: t.id);
                }
              });
            }
          },
        ),
      );
    }

    // 4. Projects & Areas
    for (final p in projects) {
      if (searchLower.isNotEmpty &&
          !p.name.toLowerCase().contains(searchLower)) {
        continue;
      }
      entries.add(
        _PaletteEntry(
          group: 'ПРОЕКТЫ И СФЕРЫ',
          title: p.name,
          subtitle: 'Проект',
          icon: Icons.folder_outlined,
          iconColor: c.dotColor(p.colorToken),
          onActivate: () async {
            ref
                .read(taskListScopeProvider.notifier)
                .setScope(TaskListScope.project(p.id));
            widget.onSelectBranch(1);
          },
        ),
      );
    }
    for (final a in areas) {
      if (searchLower.isNotEmpty &&
          !a.name.toLowerCase().contains(searchLower)) {
        continue;
      }
      entries.add(
        _PaletteEntry(
          group: 'ПРОЕКТЫ И СФЕРЫ',
          title: a.name,
          subtitle: 'Сфера жизни',
          icon: Icons.workspaces_outlined,
          iconColor: c.dotColor(a.colorToken),
          onActivate: () async {
            ref
                .read(taskListScopeProvider.notifier)
                .setScope(TaskListScope.area(a.id));
            widget.onSelectBranch(1);
          },
        ),
      );
    }

    // 4.5 Goals search
    if (searchLower.isNotEmpty) {
      final matchingGoals = goals
          .where((g) => g.title.toLowerCase().contains(searchLower))
          .take(5);
      for (final g in matchingGoals) {
        final bounds = GoalPeriodHelper.resolveGoalBounds(
          startDate: g.startDate,
          targetDate: g.targetDate,
          horizon: g.horizon,
          periodKey: g.periodKey,
          createdAt: g.createdAt,
          fallbackToday: today,
        );
        final rangeLabel = GoalPeriodHelper.formatGoalRangeRussian(
          start: bounds.start,
          end: bounds.end,
          today: today,
        );
        final goalArea = g.areaId != null
            ? areas.where((a) => a.id == g.areaId).firstOrNull
            : null;
        entries.add(
          _PaletteEntry(
            group: 'ЦЕЛИ',
            title: g.title,
            subtitle:
                '$rangeLabel · ${GoalStatus.fromValue(g.status).label}',
            icon: Icons.flag_outlined,
            iconColor: goalArea != null
                ? c.dotColor(goalArea.colorToken)
                : c.textSecondary,
            onActivate: () async {
              ref
                  .read(goalScreenModeProvider.notifier)
                  .setMode(GoalScreenMode.goals);
              ref.read(selectedGoalIdProvider.notifier).select(g.id);
              widget.onSelectBranch(4);
              final width = MediaQuery.sizeOf(widget.hostContext).width;
              final canSide = width >= AppSpacing.desktopBreakpoint &&
                  AppSpacing.canShowSideInspector(
                    width - AppSpacing.sidebarWidth,
                  );
              if (!canSide) {
                final host = widget.hostContext;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (host.mounted) {
                    showGoalDetailBottomSheet(host, goalId: g.id);
                  }
                });
              }
            },
          ),
        );
      }
    }

    // 5. Navigation & Actions
    final navCommands = <_PaletteEntry>[
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Сегодня',
        icon: Icons.today_outlined,
        shortcut: 'g t',
        onActivate: () async => widget.onSelectBranch(0),
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Задачи',
        icon: Icons.check_box_outlined,
        shortcut: 'g z',
        onActivate: () async => widget.onSelectBranch(1),
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Привычки',
        icon: Icons.grid_view_outlined,
        shortcut: 'g h',
        onActivate: () async => widget.onSelectBranch(2),
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Цели и ревью',
        icon: Icons.flag_outlined,
        shortcut: 'g g',
        onActivate: () async {
          ref
              .read(goalScreenModeProvider.notifier)
              .setMode(GoalScreenMode.goals);
          widget.onSelectBranch(4);
        },
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Начать недельный обзор',
        icon: Icons.rate_review_outlined,
        onActivate: () async {
          ref
              .read(goalScreenModeProvider.notifier)
              .setMode(GoalScreenMode.reviews);
          ref
              .read(selectedReviewTypeProvider.notifier)
              .setType(ReviewType.weekly);
          ref.read(selectedReviewAnchorProvider.notifier).resetToToday();
          widget.onSelectBranch(4);
        },
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Здоровье и состояние',
        icon: Icons.monitor_heart_outlined,
        shortcut: 'g e',
        onActivate: () async => widget.onSelectBranch(5),
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Отметить тренировку сегодня',
        icon: Icons.fitness_center_outlined,
        onActivate: () async {
          await ref
              .read(healthRepositoryProvider)
              .setWorkout(today, workoutFlag: true);
        },
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Архив',
        icon: Icons.archive_outlined,
        shortcut: 'g a',
        onActivate: () async => widget.onSelectBranch(6),
      ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Перейти: Настройки',
        icon: Icons.settings_outlined,
        shortcut: 'g s',
        onActivate: () async => widget.onSelectBranch(3),
      ),
      for (var i = 0; i < TaskViewMode.values.length; i++)
        _PaletteEntry(
          group: 'НАВИГАЦИЯ И КОМАНДЫ',
          title: 'Вид задач: ${TaskViewMode.values[i].label}',
          icon: Icons.view_quilt_outlined,
          shortcut: '${i + 1}',
          onActivate: () async {
            ref
                .read(taskViewModeProvider.notifier)
                .setMode(TaskViewMode.values[i]);
            widget.onSelectBranch(1);
          },
        ),
      _PaletteEntry(
        group: 'НАВИГАЦИЯ И КОМАНДЫ',
        title: 'Синхронизировать Syncthing сейчас',
        icon: Icons.sync_rounded,
        onActivate: () async => ref.read(syncCoordinatorProvider).syncNow(),
      ),
    ];

    for (final cmd in navCommands) {
      if (searchLower.isEmpty ||
          cmd.title.toLowerCase().contains(searchLower)) {
        entries.add(cmd);
      }
    }

    final fallbackCreate = buildCreateEntry();
    if (fallbackCreate != null) {
      entries.add(fallbackCreate);
    }

    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entries = _buildEntries(c);
    final safeIdx =
        entries.isEmpty ? 0 : _selectedIndex.clamp(0, entries.length - 1);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          if (entries.isNotEmpty) {
            final nextIdx = (safeIdx + 1) % entries.length;
            setState(() => _selectedIndex = nextIdx);
            _scrollToSelected(nextIdx);
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          if (entries.isNotEmpty) {
            final prevIdx = (safeIdx - 1 + entries.length) % entries.length;
            setState(() => _selectedIndex = prevIdx);
            _scrollToSelected(prevIdx);
          }
        },
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        alignment: Alignment.topCenter,
        insetPadding: const EdgeInsets.fromLTRB(20, 72, 20, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 520),
          child: Container(
            decoration: BoxDecoration(
              color: c.bgSurface1,
              borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
              border: Border.all(color: c.borderStrong, width: 1),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isLight ? 0.14 : 0.65),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.search_rounded, size: 18, color: c.textMuted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3.0),
                            child: TextField(
                              controller: _queryController,
                              focusNode: _inputFocus,
                              autofocus: true,
                              maxLines: 1,
                              textAlignVertical: TextAlignVertical.center,
                              cursorColor: c.accentPrimary,
                              style: AppTypography.bodyDesktop(c).copyWith(
                                fontSize: 15,
                                height: 1.25,
                                leadingDistribution: TextLeadingDistribution.even,
                              ),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText:
                                    'Поиск задач, привычек или «> новая задача завтра !важно»...',
                                hintStyle: AppTypography.bodyDesktop(c).copyWith(
                                  height: 1.25,
                                  leadingDistribution:
                                      TextLeadingDistribution.even,
                                  color: c.textMuted,
                                ),
                              ),
                              onSubmitted: (_) {
                                if (entries.isNotEmpty) {
                                  _activateEntry(entries[safeIdx]);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      if (MediaQuery.sizeOf(context).width >=
                          AppSpacing.desktopBreakpoint)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSurface2,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: c.borderSubtle, width: 1),
                          ),
                          child: Text(
                            'Esc',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 10.5,
                              color: c.textMuted,
                            ),
                          ),
                        )
                      else
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: c.textMuted,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(color: c.borderSubtle, height: 1),
                Flexible(
                  child: entries.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Ничего не найдено',
                            style: AppTypography.meta(c),
                          ),
                        )
                      : ListView.builder(
                          controller: _listScrollController,
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: entries.length,
                          itemBuilder: (ctx, index) {
                            final item = entries[index];
                            final showGroup = index == 0 ||
                                entries[index - 1].group != item.group;
                            final isSelected = index == safeIdx;
                            final entryKey = _entryKeys.putIfAbsent(
                              index,
                              GlobalKey.new,
                            );

                            return Column(
                              key: entryKey,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                if (showGroup)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      8,
                                      14,
                                      4,
                                    ),
                                    child: Text(
                                      item.group,
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 10.5,
                                        letterSpacing: 0.6,
                                        color: c.textMuted,
                                      ),
                                    ),
                                  ),
                                InkWell(
                                  onTap: () => _activateEntry(item),
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 1,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Color.alphaBlend(
                                              c.accentPrimary
                                                  .withValues(alpha: 0.12),
                                              c.bgSurface2,
                                            )
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusControl,
                                      ),
                                      border: Border.all(
                                        color: isSelected
                                            ? c.accentPrimary
                                                .withValues(alpha: 0.38)
                                            : Colors.transparent,
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        if (item.group == 'ПРОЕКТЫ И СФЕРЫ' &&
                                            item.iconColor != null)
                                          ColorDot(
                                            color: item.iconColor,
                                            size: 8,
                                          )
                                        else
                                          Icon(
                                            item.icon,
                                            size: 16,
                                            color: item.iconColor ??
                                                c.textSecondary,
                                          ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.bodyDesktop(
                                                  c,
                                                ),
                                              ),
                                              if (item.subtitle != null)
                                                Text(
                                                  item.subtitle!,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTypography.meta(c)
                                                      .copyWith(
                                                    fontSize: 11,
                                                    color: c.textMuted,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (item.onSecondaryAction != null) ...<Widget>[
                                          const SizedBox(width: 6),
                                          Tooltip(
                                            message: item.secondaryTooltip ??
                                                'Открыть',
                                            child: InkWell(
                                              onTap: item.onSecondaryAction,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(6),
                                                child: Icon(
                                                  Icons.open_in_new_rounded,
                                                  size: 15,
                                                  color: c.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (item.shortcut != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.bgSurface1,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: c.borderSubtle,
                                                width: 1,
                                              ),
                                            ),
                                            child: Text(
                                              item.shortcut!,
                                              style: AppTypography.meta(c)
                                                  .copyWith(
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
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
