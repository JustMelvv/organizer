import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../domain/task_filter_config.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../widgets/project_area_dialogs.dart';
import '../widgets/task_selection_region.dart';
import 'task_view_shared.dart';

/// Linear-style dense Task Table with inline cell editing, combinable filters,
/// grouping, sorting, multi-selection, and CRDT-synced saved filter presets.
class TaskTableView extends ConsumerStatefulWidget {
  final List<Task> allTasks;
  final List<Area> areas;
  final List<Project> projects;
  final List<Tag> tags;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final Map<String, List<Tag>> tagsByTask;
  final Map<String, Set<String>> tagIdsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final String? selectedTaskId;
  final String? projectScopeId;
  final String? areaScopeId;
  final List<Section> sections;
  final bool preserveSectionOrder;
  final bool isDesktop;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<String>? onOpenTaskFullScreen;

  const TaskTableView({
    super.key,
    required this.allTasks,
    required this.areas,
    required this.projects,
    required this.tags,
    required this.areaById,
    required this.projectById,
    required this.tagsByTask,
    required this.tagIdsByTask,
    required this.today,
    required this.autoUrgentDays,
    required this.selectedTaskId,
    this.projectScopeId,
    this.areaScopeId,
    this.sections = const <Section>[],
    this.preserveSectionOrder = false,
    required this.isDesktop,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
  });

  @override
  ConsumerState<TaskTableView> createState() => _TaskTableViewState();
}

class _TaskTableViewState extends ConsumerState<TaskTableView> {
  late TaskFilterConfig _config;
  String? _activeSavedFilterId;
  bool _filtersExpanded = false;
  final _searchController = TextEditingController();
  final _horizontalController = ScrollController();
  final _filterScrollController = ScrollController();
  List<String> _lastReportedVisibleIds = const <String>[];

  void _reportVisibleIds(List<(String, List<Task>)> grouped) {
    final ids = <String>[
      for (final (_, groupTasks) in grouped)
        for (final t in groupTasks)
          if (!t.isEvent) t.id,
    ];
    if (listEquals(ids, _lastReportedVisibleIds)) return;
    _lastReportedVisibleIds = ids;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(taskSelectionControllerProvider.notifier).setVisibleOrderedIds(
            ids,
          );
    });
  }

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(uiPrefsProvider);
    _config = prefs.tableFilterConfig;
    _activeSavedFilterId = prefs.activeSavedFilterId;
    _filtersExpanded = prefs.tableFiltersExpanded;
    _searchController.text = _config.searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _horizontalController.dispose();
    _filterScrollController.dispose();
    super.dispose();
  }

  void _updateConfig(TaskFilterConfig next) {
    setState(() {
      _config = next;
      _activeSavedFilterId = null;
    });
    ref.read(uiPrefsProvider.notifier).setTableFilterState(
          config: next,
          activeSavedFilterId: null,
          filtersExpanded: _filtersExpanded,
        );
  }

  Future<void> _saveFilterPresetDialog() async {
    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Сохранить фильтр',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ctx.colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                AppInput(
                  controller: nameController,
                  autofocus: true,
                  hintText: 'Например: Важные на этой неделе',
                  onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    AppButton(
                      label: 'Отмена',
                      variant: AppButtonVariant.ghost,
                      size: AppButtonSize.sm,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: 'Сохранить',
                      variant: AppButtonVariant.primary,
                      size: AppButtonSize.sm,
                      onPressed: () =>
                          Navigator.of(ctx).pop(nameController.text.trim()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameController.dispose();
    if (name == null || name.isEmpty) return;

    final id = await ref
        .read(taskRepositoryProvider)
        .createSavedFilter(name: name, config: _config);
    if (mounted) {
      setState(() => _activeSavedFilterId = id);
      ref.read(uiPrefsProvider.notifier).setTableFilterState(
            config: _config,
            activeSavedFilterId: id,
            filtersExpanded: _filtersExpanded,
          );
    }
  }

  Future<void> _openMobileFilterSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.bgSurface2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final dc = ctx.colors;
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  14,
                  16,
                  16 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'Фильтры таблицы',
                            style: AppTypography.sectionTitle(dc)
                                .copyWith(fontSize: 16),
                          ),
                          const Spacer(),
                          if (_config.hasActiveFilters)
                            AppButton(
                              label: 'Сбросить',
                              variant: AppButtonVariant.ghost,
                              size: AppButtonSize.sm,
                              onPressed: () {
                                _searchController.clear();
                                _updateConfig(const TaskFilterConfig());
                                setSheetState(() {});
                              },
                            ),
                          const SizedBox(width: 6),
                          AppButton(
                            label: 'Готово',
                            size: AppButtonSize.sm,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: SingleChildScrollView(
                          child: _FilterBuilderPanel(
                            config: _config,
                            areas: widget.areas,
                            projects: widget.projects,
                            tags: widget.tags,
                            onChanged: (next) {
                              _updateConfig(next);
                              setSheetState(() {});
                            },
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
      },
    );
  }

  List<(String, List<Task>)> _groupTasks(
    List<Task> items, {
    required TaskGroupBy effectiveGroupBy,
    required ProjectFilterConfig? scopeFilter,
  }) {
    if (effectiveGroupBy == TaskGroupBy.none) {
      return <(String, List<Task>)>[('', items)];
    }
    if (effectiveGroupBy == TaskGroupBy.section) {
      final isAreaScope = widget.areaScopeId != null;
      final orderedSections = widget.preserveSectionOrder
          ? widget.sections
          : (List<Section>.from(widget.sections)
            ..sort((a, b) {
              final cmp = a.sortOrder.compareTo(b.sortOrder);
              return cmp != 0 ? cmp : a.id.compareTo(b.id);
            }));

      final validSectionIds = orderedSections.map((s) => s.id).toSet();
      final validProjectIds = isAreaScope
          ? <String>{
              for (final s in orderedSections)
                if (AreaSectionHelper.isProjectSectionId(s.id))
                  AreaSectionHelper.projectIdFromSectionId(s.id)!,
            }
          : const <String>{};
      final validCustomSectionIds = isAreaScope
          ? <String>{
              for (final s in orderedSections)
                if (!AreaSectionHelper.isProjectSectionId(s.id)) s.id,
            }
          : const <String>{};

      String? resolveSectionId(Task t) {
        if (isAreaScope) {
          return AreaSectionHelper.resolveTaskSectionId(
            t,
            validProjectIds: validProjectIds,
            validCustomSectionIds: validCustomSectionIds,
          );
        }
        return (t.sectionId != null && validSectionIds.contains(t.sectionId))
            ? t.sectionId
            : null;
      }

      List<Task> sortBucket(List<Task> bucket) {
        if (_config.sortBy == TaskSortBy.sortOrder) {
          final copy = List<Task>.from(bucket)
            ..sort((a, b) {
              final cmp = TaskDateSorter.compareByNearestDate(a, b);
              return _config.sortAscending ? cmp : -cmp;
            });
          return copy;
        }
        return bucket;
      }

      final buckets = <String?, List<Task>>{};
      for (final t in items) {
        final secId = resolveSectionId(t);
        buckets.putIfAbsent(secId, () => <Task>[]).add(t);
      }

      final result = <(String, List<Task>)>[];
      // Unsectioned tasks FIRST with empty header (never "Без секции").
      final showUnsectioned = scopeFilter == null ||
          !scopeFilter.hasSectionFamily ||
          scopeFilter.includeUnassignedSection;
      final unsecTasks = buckets[null] ?? const <Task>[];
      if (showUnsectioned && unsecTasks.isNotEmpty) {
        result.add(('', sortBucket(unsecTasks)));
      }

      final showEmpty = scopeFilter?.showEmptySections ?? false;
      for (final sec in orderedSections) {
        if (scopeFilter != null &&
            scopeFilter.hasSectionFamily &&
            !scopeFilter.sectionIds.contains(sec.id)) {
          continue;
        }
        final secTasks = buckets[sec.id] ?? const <Task>[];
        if (!showEmpty && secTasks.isEmpty) continue;
        result.add((sec.name, sortBucket(secTasks)));
      }

      return result;
    }
    if (effectiveGroupBy == TaskGroupBy.scheduledDate) {
      final dateGroups = <LocalDate?, List<Task>>{};
      for (final t in items) {
        final effectiveDate = LocalDate.tryParse(t.scheduledDate) ??
            LocalDate.tryParse(t.deadline);
        dateGroups.putIfAbsent(effectiveDate, () => <Task>[]).add(t);
      }
      final sortedDates = dateGroups.keys.toList()
        ..sort((a, b) {
          if (a == null && b == null) return 0;
          if (a == null) return 1;
          if (b == null) return -1;
          return a.compareTo(b);
        });
      return <(String, List<Task>)>[
        for (final date in sortedDates)
          (
            date?.formatRelativeRussian(relativeTo: widget.today) ?? 'Без даты',
            dateGroups[date]!,
          ),
      ];
    }
    final groups = <String, List<Task>>{};
    for (final t in items) {
      final key = switch (effectiveGroupBy) {
        TaskGroupBy.none ||
        TaskGroupBy.section ||
        TaskGroupBy.scheduledDate =>
          '',
        TaskGroupBy.status => TaskStatus.fromValue(t.status).label,
        TaskGroupBy.project => t.projectId != null
            ? (widget.projectById[t.projectId]?.name ?? 'Без проекта')
            : 'Без проекта',
        TaskGroupBy.area => t.areaId != null
            ? (widget.areaById[t.areaId]?.name ?? 'Без сферы')
            : 'Без сферы',
      };
      groups.putIfAbsent(key, () => <Task>[]).add(t);
    }
    return <(String, List<Task>)>[
      for (final entry in groups.entries) (entry.key, entry.value),
    ];
  }

  void _handleGroupByChanged(TaskGroupBy nextGroupBy) {
    final projectScopeId = widget.projectScopeId;
    final areaScopeId = widget.areaScopeId;
    if (projectScopeId != null &&
        (nextGroupBy == TaskGroupBy.section ||
            nextGroupBy == TaskGroupBy.none)) {
      final current = ref.read(projectFilterForProvider(projectScopeId));
      ref.read(projectFiltersProvider.notifier).setFor(
            projectScopeId,
            current.copyWith(
              groupBySections: nextGroupBy == TaskGroupBy.section,
            ),
          );
    } else if (areaScopeId != null &&
        (nextGroupBy == TaskGroupBy.section ||
            nextGroupBy == TaskGroupBy.none)) {
      final current = ref.read(areaFilterForProvider(areaScopeId));
      ref.read(areaFiltersProvider.notifier).setFor(
            areaScopeId,
            current.copyWith(
              groupBySections: nextGroupBy == TaskGroupBy.section,
            ),
          );
    }
    _updateConfig(_config.copyWith(groupBy: nextGroupBy));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final savedFilters =
        ref.watch(savedFiltersProvider).asData?.value ?? const <SavedFilter>[];
    final showCompleted = ref.watch(
      uiPrefsProvider.select((prefs) => prefs.showCompletedTasks),
    );
    final selectionState = ref.watch(taskSelectionControllerProvider);
    final selectionActive = selectionState.isActive;

    // Unified filtering: in project/area scopes, the scope's ProjectFilterConfig
    // is the single source of truth (no divergent table filter facets stacked on top).
    final projectScopeId = widget.projectScopeId;
    final areaScopeId = widget.areaScopeId;
    final isUnifiedScope = projectScopeId != null || areaScopeId != null;

    final baseTasks = projectScopeId != null
        ? ref.watch(authorizedFilteredProjectTasksProvider(projectScopeId))
        : (areaScopeId != null
            ? ref.watch(filteredAreaTasksProvider(areaScopeId))
            : widget.allTasks);
    final ProjectFilterConfig? scopeFilter = projectScopeId != null
        ? ref.watch(projectFilterForProvider(projectScopeId))
        : (areaScopeId != null
            ? ref.watch(areaFilterForProvider(areaScopeId))
            : null);

    final effectiveShowCompleted = (scopeFilter?.hasStatusFamily ?? false)
        ? true
        : showCompleted;
    final effectiveConfig = isUnifiedScope
        ? TaskFilterConfig(
            searchQuery: _config.searchQuery,
            groupBy: _config.groupBy,
            sortBy: _config.sortBy,
            sortAscending: _config.sortAscending,
            showCompleted: effectiveShowCompleted,
          )
        : _config.copyWith(
            showCompleted: effectiveShowCompleted,
          );

    final filteredTasks = effectiveConfig.apply(
      baseTasks,
      tagIdsByTask: widget.tagIdsByTask,
      today: widget.today,
      autoUrgentDays: widget.autoUrgentDays,
    );

    final effectiveGroupBy = isUnifiedScope &&
            (_config.groupBy == TaskGroupBy.none ||
                _config.groupBy == TaskGroupBy.section)
        ? (scopeFilter!.groupBySections
            ? TaskGroupBy.section
            : TaskGroupBy.none)
        : _config.groupBy;

    final grouped = _groupTasks(
      filteredTasks,
      effectiveGroupBy: effectiveGroupBy,
      scopeFilter: scopeFilter,
    );
    _reportVisibleIds(grouped);

    final hasSearchQuery = _config.searchQuery.trim().isNotEmpty;
    final canResetToolbar = isUnifiedScope
        ? hasSearchQuery
        : _config.hasActiveFilters;

    final bottomPadding = selectionActive
        ? (widget.isDesktop ? 84.0 : 124.0)
        : (widget.isDesktop ? 24.0 : 88.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Top filter & preset toolbar
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding(widget.isDesktop),
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppInput(
                      controller: _searchController,
                      compact: true,
                      showClearButton: true,
                      hintText: 'Поиск по таблице...',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 15,
                        color: c.textMuted,
                      ),
                      onChanged: (v) =>
                          _updateConfig(_config.copyWith(searchQuery: v)),
                    ),
                  ),
                  if (!isUnifiedScope) ...<Widget>[
                    const SizedBox(width: 6),
                    _CompactToolbarIconButton(
                      icon: Icons.filter_list_rounded,
                      tooltip: widget.isDesktop
                          ? (_filtersExpanded
                              ? 'Скрыть фильтры'
                              : 'Показать фильтры')
                          : 'Фильтры таблицы',
                      active: (widget.isDesktop && _filtersExpanded) ||
                          _config.hasActiveFilters,
                      showDot: _config.hasActiveFilters,
                      onTap: () {
                        if (!widget.isDesktop) {
                          _openMobileFilterSheet();
                          return;
                        }
                        final nextExpanded = !_filtersExpanded;
                        setState(() => _filtersExpanded = nextExpanded);
                        ref.read(uiPrefsProvider.notifier).setTableFilterState(
                              config: _config,
                              activeSavedFilterId: _activeSavedFilterId,
                              filtersExpanded: nextExpanded,
                            );
                      },
                    ),
                  ],
                  const SizedBox(width: 4),
                  _GroupingSortMenu(
                    config: _config.copyWith(groupBy: effectiveGroupBy),
                    onChanged: _updateConfig,
                    onGroupByChanged: _handleGroupByChanged,
                  ),
                  const SizedBox(width: 4),
                  Builder(
                    builder: (_) {
                      final activeFilter = savedFilters
                          .where((sf) => sf.id == _activeSavedFilterId)
                          .firstOrNull;
                      final iconSize = widget.isDesktop ? 16.0 : 18.0;
                      final btnHeight = widget.isDesktop ? 32.0 : 36.0;
                      return AppPopupMenuButton<String>(
                        color: c.bgSurface3,
                        tooltip: 'Сохранённые виды',
                        onSelected: (choice) async {
                          if (choice == 'save') {
                            await _saveFilterPresetDialog();
                            return;
                          }
                          if (choice.startsWith('apply:')) {
                            final id = choice.substring(6);
                            final sf = savedFilters
                                .where((f) => f.id == id)
                                .firstOrNull;
                            if (sf == null) return;
                            final parsed = TaskFilterConfig.fromJsonString(
                              sf.filterConfigJson,
                            );
                            _searchController.text = parsed.searchQuery;
                            setState(() {
                              _config = parsed;
                              _activeSavedFilterId = sf.id;
                            });
                            ref
                                .read(uiPrefsProvider.notifier)
                                .setTableFilterState(
                                  config: parsed,
                                  activeSavedFilterId: sf.id,
                                  filtersExpanded: _filtersExpanded,
                                );
                          } else if (choice.startsWith('delete:')) {
                            final id = choice.substring(7);
                            final sf = savedFilters
                                .where((f) => f.id == id)
                                .firstOrNull;
                            if (sf == null) return;
                            final confirmed = await showConfirmDeleteDialog(
                              context,
                              title: 'Удалить сохранённый вид «${sf.name}»?',
                              message:
                                  'Сохранённый вид будет удалён. Задачи останутся нетронутыми.',
                            );
                            if (!confirmed) return;
                            if (_activeSavedFilterId == sf.id && mounted) {
                              setState(() => _activeSavedFilterId = null);
                            }
                            await ref
                                .read(taskRepositoryProvider)
                                .deleteSavedFilter(sf.id);
                          }
                        },
                        itemBuilder: (_) => <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'save',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.bookmark_add_outlined,
                                  size: 16,
                                  color: c.accentPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Сохранить текущий вид…',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ],
                            ),
                          ),
                          if (savedFilters
                              .isNotEmpty) ...<PopupMenuEntry<String>>[
                            const PopupMenuDivider(),
                            for (final sf in savedFilters)
                              PopupMenuItem<String>(
                                value: 'apply:${sf.id}',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      _activeSavedFilterId == sf.id
                                          ? Icons.check_rounded
                                          : Icons.bookmarks_outlined,
                                      size: 15,
                                      color: _activeSavedFilterId == sf.id
                                          ? c.accentPrimary
                                          : c.textMuted,
                                    ),
                                    const SizedBox(width: 8),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 180),
                                      child: Text(
                                        sf.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodyDesktop(c),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (activeFilter !=
                                null) ...<PopupMenuEntry<String>>[
                              const PopupMenuDivider(),
                              PopupMenuItem<String>(
                                value: 'delete:${activeFilter.id}',
                                child: Text(
                                  'Удалить «${activeFilter.name}»',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(color: c.semanticDanger),
                                ),
                              ),
                            ],
                          ],
                        ],
                        child: Container(
                          height: btnHeight,
                          padding: EdgeInsets.symmetric(
                            horizontal: activeFilter != null ? 10 : 8,
                          ),
                          decoration: BoxDecoration(
                            color: activeFilter != null
                                ? (c.isLight ? c.activeFill : c.bgSurface3)
                                : (c.isLight ? c.bgCanvas : c.bgSurface1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: activeFilter != null
                                  ? c.accentPrimary
                                  : c.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.bookmarks_outlined,
                                size: iconSize,
                                color: activeFilter != null
                                    ? c.accentPrimary
                                    : c.textSecondary,
                              ),
                              if (widget.isDesktop ||
                                  activeFilter != null) ...<Widget>[
                                const SizedBox(width: 6),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 110),
                                  child: Text(
                                    activeFilter?.name ?? 'Сохранённые виды',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta(c).copyWith(
                                      color: activeFilter != null
                                          ? c.textPrimary
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  if (canResetToolbar) ...<Widget>[
                    const SizedBox(width: 4),
                    _CompactToolbarIconButton(
                      icon: Icons.restart_alt_rounded,
                      tooltip: isUnifiedScope
                          ? 'Очистить поиск'
                          : 'Сбросить фильтры',
                      active: true,
                      onTap: () {
                        _searchController.clear();
                        _updateConfig(
                          isUnifiedScope
                              ? _config.copyWith(searchQuery: '')
                              : const TaskFilterConfig(),
                        );
                      },
                    ),
                  ],
                ],
              ),
              if (!isUnifiedScope &&
                  widget.isDesktop &&
                  _filtersExpanded) ...<Widget>[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (MediaQuery.sizeOf(context).height *
                            (widget.isDesktop ? 0.42 : 0.46))
                        .clamp(170.0, 420.0),
                  ),
                  child: Scrollbar(
                    controller: _filterScrollController,
                    thumbVisibility: !widget.isDesktop,
                    child: SingleChildScrollView(
                      controller: _filterScrollController,
                      primary: false,
                      child: _FilterBuilderPanel(
                        config: _config,
                        areas: widget.areas,
                        projects: widget.projects,
                        tags: widget.tags,
                        onChanged: _updateConfig,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: filteredTasks.isEmpty
              ? EmptyState(
                  icon: Icons.table_rows_outlined,
                  title: 'Нет задач по выбранным фильтрам',
                  description:
                      'Измените критерии фильтрации или сбросьте параметры.',
                  action: !isUnifiedScope && _config.hasActiveFilters
                      ? AppButton(
                          label: 'Сбросить фильтры таблицы',
                          onPressed: () {
                            _searchController.clear();
                            _updateConfig(const TaskFilterConfig());
                          },
                        )
                      : (hasSearchQuery
                          ? AppButton(
                              label: 'Сбросить поиск',
                              onPressed: () {
                                _searchController.clear();
                                _updateConfig(
                                  _config.copyWith(searchQuery: ''),
                                );
                              },
                            )
                          : (isUnifiedScope &&
                                  (scopeFilter?.hasActiveFilters ?? false)
                              ? AppButton(
                                  label: projectScopeId != null
                                      ? 'Сбросить фильтры проекта'
                                      : 'Сбросить фильтры сферы',
                                  onPressed: () {
                                    if (projectScopeId != null) {
                                      ref
                                          .read(projectFiltersProvider.notifier)
                                          .resetFor(projectScopeId);
                                    } else if (areaScopeId != null) {
                                      ref
                                          .read(areaFiltersProvider.notifier)
                                          .resetFor(areaScopeId);
                                    }
                                  },
                                )
                              : null)),
                )
              : widget.isDesktop
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final viewportWidth = constraints.maxWidth.isFinite
                            ? constraints.maxWidth
                            : MediaQuery.sizeOf(context).width;
                        final colWidths =
                            _TableColumnWidths.forViewport(viewportWidth);
                        final needsHScroll =
                            colWidths.tableWidth > viewportWidth + 1;

                        return Scrollbar(
                          controller: _horizontalController,
                          thumbVisibility: needsHScroll,
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(
                              dragDevices: const <PointerDeviceKind>{
                                PointerDeviceKind.touch,
                                PointerDeviceKind.mouse,
                                PointerDeviceKind.trackpad,
                              },
                            ),
                            child: SingleChildScrollView(
                              controller: _horizontalController,
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: colWidths.tableWidth,
                                child: Column(
                                  children: <Widget>[
                                    _TableHeaderRow(
                                      widths: colWidths,
                                      sortBy: _config.sortBy,
                                      ascending: _config.sortAscending,
                                      allSelected:
                                          selectionState.allVisibleSelected,
                                      someSelected: selectionActive &&
                                          !selectionState.allVisibleSelected,
                                      hasSelectableTasks: selectionState
                                          .visibleOrderedIds.isNotEmpty,
                                      onToggleSelectAll: () {
                                        final ctrl = ref.read(
                                          taskSelectionControllerProvider
                                              .notifier,
                                        );
                                        if (selectionState.allVisibleSelected) {
                                          ctrl.clear();
                                        } else {
                                          ctrl.selectAll();
                                        }
                                      },
                                      onSort: (col) {
                                        if (_config.sortBy == col) {
                                          _updateConfig(_config.copyWith(
                                            sortAscending:
                                                !_config.sortAscending,
                                          ));
                                        } else {
                                          _updateConfig(_config.copyWith(
                                            sortBy: col,
                                            sortAscending: true,
                                          ));
                                        }
                                      },
                                    ),
                                    Expanded(
                                      child: ListView(
                                        padding: EdgeInsets.only(
                                          bottom: bottomPadding,
                                        ),
                                        children: <Widget>[
                                          for (final (groupName, groupTasks)
                                              in grouped) ...<Widget>[
                                            if (groupName.isNotEmpty)
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: colWidths.hPad,
                                                  vertical: 7,
                                                ),
                                                color: c.bgSurface1,
                                                child: Text(
                                                  '$groupName · ${groupTasks.length}',
                                                  style: AppTypography.tabular(
                                                    AppTypography.meta(c)
                                                        .copyWith(
                                                      color: c.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            for (final task in groupTasks)
                                              _TaskTableRow(
                                                task: task,
                                                widths: colWidths,
                                                areas: widget.areas,
                                                projects: widget.projects,
                                                allTags: widget.tags,
                                                project: task.projectId != null
                                                    ? widget.projectById[
                                                        task.projectId]
                                                    : null,
                                                area: task.areaId != null
                                                    ? widget
                                                        .areaById[task.areaId]
                                                    : null,
                                                attachedTags: widget
                                                        .tagsByTask[task.id] ??
                                                    const <Tag>[],
                                                attachedTagIds:
                                                    widget.tagIdsByTask[
                                                            task.id] ??
                                                        const <String>{},
                                                today: widget.today,
                                                autoUrgentDays:
                                                    widget.autoUrgentDays,
                                                selected: !selectionActive &&
                                                    widget.selectedTaskId ==
                                                        task.id,
                                                selectionActive:
                                                    selectionActive,
                                                isMultiSelected: selectionState
                                                    .isSelected(task.id),
                                                onOpenTask: () =>
                                                    widget.onOpenTask(task.id),
                                                onOpenTaskFullScreen: widget
                                                            .onOpenTaskFullScreen !=
                                                        null
                                                    ? () => widget
                                                            .onOpenTaskFullScreen!(
                                                          task.id,
                                                        )
                                                    : null,
                                              ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Column(
                      children: <Widget>[
                        _MobileSortBar(
                          sortBy: _config.sortBy,
                          ascending: _config.sortAscending,
                          count: filteredTasks.length,
                          onSelectSort: (col) => _updateConfig(
                            _config.copyWith(sortBy: col, sortAscending: true),
                          ),
                          onToggleOrder: () => _updateConfig(
                            _config.copyWith(
                              sortAscending: !_config.sortAscending,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            padding: EdgeInsets.only(bottom: bottomPadding),
                            children: <Widget>[
                              for (final (groupName, groupTasks)
                                  in grouped) ...<Widget>[
                                if (groupName.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    color: c.bgSurface1,
                                    child: Text(
                                      '$groupName · ${groupTasks.length}',
                                      style: AppTypography.tabular(
                                        AppTypography.meta(c).copyWith(
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                for (final task in groupTasks)
                                  _MobileTaskTableRow(
                                    task: task,
                                    areas: widget.areas,
                                    projects: widget.projects,
                                    allTags: widget.tags,
                                    project: task.projectId != null
                                        ? widget.projectById[task.projectId]
                                        : null,
                                    area: task.areaId != null
                                        ? widget.areaById[task.areaId]
                                        : null,
                                    attachedTags: widget.tagsByTask[task.id] ??
                                        const <Tag>[],
                                    attachedTagIds:
                                        widget.tagIdsByTask[task.id] ??
                                            const <String>{},
                                    today: widget.today,
                                    autoUrgentDays: widget.autoUrgentDays,
                                    selectionActive: selectionActive,
                                    isMultiSelected:
                                        selectionState.isSelected(task.id),
                                    onOpenTask: () =>
                                        widget.onOpenTask(task.id),
                                    onOpenTaskFullScreen:
                                        widget.onOpenTaskFullScreen != null
                                            ? () =>
                                                widget.onOpenTaskFullScreen!(
                                                  task.id,
                                                )
                                            : null,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
        ),
      ],
    );
  }
}

class _TableColumnWidths {
  static const double minTableWidth = 832.0;
  static const double selectionGutter = 32.0;

  final double tableWidth;
  final double hPad;
  final double status;
  final double title;
  final double project;
  final double flags;
  final double scheduled;
  final double deadline;
  final double tags;

  const _TableColumnWidths({
    required this.tableWidth,
    required this.hPad,
    required this.status,
    required this.title,
    required this.project,
    required this.flags,
    required this.scheduled,
    required this.deadline,
    required this.tags,
  });

  factory _TableColumnWidths.forViewport(double viewportWidth) {
    final tableWidth = math.max(viewportWidth, minTableWidth);
    final hPad = tableWidth >= 1100 ? 24.0 : 16.0;
    final usable = tableWidth - hPad * 2 - selectionGutter;
    final status = (usable * 0.11).clamp(96.0, 128.0);
    final flags = (usable * 0.075).clamp(68.0, 88.0);
    final scheduled = (usable * 0.105).clamp(92.0, 128.0);
    final deadline = (usable * 0.105).clamp(92.0, 128.0);
    final project = (usable * 0.165).clamp(132.0, 220.0);
    final tags = (usable * 0.13).clamp(100.0, 200.0);
    final title =
        usable - (status + flags + scheduled + deadline + project + tags);
    return _TableColumnWidths(
      tableWidth: tableWidth,
      hPad: hPad,
      status: status,
      title: title,
      project: project,
      flags: flags,
      scheduled: scheduled,
      deadline: deadline,
      tags: tags,
    );
  }
}

class _TableHeaderRow extends StatelessWidget {
  final _TableColumnWidths widths;
  final TaskSortBy sortBy;
  final bool ascending;
  final bool allSelected;
  final bool someSelected;
  final bool hasSelectableTasks;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<TaskSortBy> onSort;

  const _TableHeaderRow({
    required this.widths,
    required this.sortBy,
    required this.ascending,
    required this.allSelected,
    required this.someSelected,
    required this.hasSelectableTasks,
    required this.onToggleSelectAll,
    required this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget headerCell(String label, double width, {TaskSortBy? sort}) {
      final active = sort != null && sort == sortBy;
      return SizedBox(
        width: width,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: sort == null ? null : () => onSort(sort),
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      color: active ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
                if (active) ...<Widget>[
                  const SizedBox(width: 4),
                  Icon(
                    ascending
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 12,
                    color: c.accentPrimary,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 36,
      padding: EdgeInsets.symmetric(horizontal: widths.hPad),
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: _TableColumnWidths.selectionGutter,
            child: Center(
              child: hasSelectableTasks
                  ? Tooltip(
                      message: 'Выбрать все видимые задачи, кроме событий',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggleSelectAll,
                        child: Container(
                          width: 16,
                          height: 16,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: allSelected
                                ? c.accentPrimary
                                : (someSelected
                                    ? c.selectedSurface
                                    : Colors.transparent),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: allSelected
                                  ? c.accentPrimary
                                  : c.borderStrong,
                              width: 1,
                            ),
                          ),
                          child: allSelected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 12,
                                  color: c.accentForeground,
                                )
                              : (someSelected
                                  ? Container(
                                      width: 8,
                                      height: 1.8,
                                      color: c.textPrimary,
                                    )
                                  : null),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          headerCell('Статус', widths.status, sort: TaskSortBy.status),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSort(TaskSortBy.title),
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Название',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c).copyWith(
                          color: sortBy == TaskSortBy.title
                              ? c.textPrimary
                              : c.textMuted,
                        ),
                      ),
                    ),
                    if (sortBy == TaskSortBy.title) ...<Widget>[
                      const SizedBox(width: 4),
                      Icon(
                        ascending
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 12,
                        color: c.accentPrimary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          headerCell('Проект / Сфера', widths.project),
          headerCell('Флаги', widths.flags),
          headerCell('План', widths.scheduled, sort: TaskSortBy.scheduledDate),
          headerCell('Дедлайн', widths.deadline, sort: TaskSortBy.deadline),
          headerCell('Теги', widths.tags),
        ],
      ),
    );
  }
}

class _TaskTableRow extends ConsumerStatefulWidget {
  final Task task;
  final _TableColumnWidths widths;
  final List<Area> areas;
  final List<Project> projects;
  final List<Tag> allTags;
  final Project? project;
  final Area? area;
  final List<Tag> attachedTags;
  final Set<String> attachedTagIds;
  final LocalDate today;
  final int autoUrgentDays;
  final bool selected;
  final bool selectionActive;
  final bool isMultiSelected;
  final VoidCallback onOpenTask;
  final VoidCallback? onOpenTaskFullScreen;

  const _TaskTableRow({
    required this.task,
    required this.widths,
    required this.areas,
    required this.projects,
    required this.allTags,
    required this.project,
    required this.area,
    required this.attachedTags,
    required this.attachedTagIds,
    required this.today,
    required this.autoUrgentDays,
    required this.selected,
    required this.selectionActive,
    required this.isMultiSelected,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
  });

  @override
  ConsumerState<_TaskTableRow> createState() => _TaskTableRowState();
}

class _TaskTableRowState extends ConsumerState<_TaskTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final repo = ref.read(taskRepositoryProvider);
    final task = widget.task;
    final widths = widget.widths;
    final areas = widget.areas;
    final projects = widget.projects;
    final allTags = widget.allTags;
    final project = widget.project;
    final area = widget.area;
    final attachedTags = widget.attachedTags;
    final attachedTagIds = widget.attachedTagIds;
    final today = widget.today;
    final autoUrgentDays = widget.autoUrgentDays;

    final status = TaskStatus.fromValue(task.status);
    final autoUrgent = TaskUrgencyHelper.isAutoUrgent(
      task,
      today,
      thresholdDays: autoUrgentDays,
    );
    final effectiveUrgent = task.isUrgent || autoUrgent;
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);

    final rowCells = Row(
      children: <Widget>[
        // Status inline picker or Event badge
        SizedBox(
          width: widths.status,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: task.isEvent
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.accentPrimary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: c.accentPrimary.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.event_rounded,
                            size: 11,
                            color: c.accentPrimary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Событие',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : IgnorePointer(
                      ignoring: widget.selectionActive,
                      child: AppPopupMenuButton<TaskStatus>(
                        color: c.bgSurface3,
                        padding: EdgeInsets.zero,
                        borderRadius: BorderRadius.circular(5),
                        onSelected: (next) {
                          if (next == TaskStatus.done && !status.isClosed) {
                            repo.toggleTaskCompletion(task, today: today);
                          } else {
                            repo.patchTask(task.id, <String, Object?>{
                              'status': next.value,
                              'completedAt': next.isClosed
                                  ? DateTime.now().millisecondsSinceEpoch
                                  : null,
                            });
                          }
                        },
                        itemBuilder: (_) => <PopupMenuEntry<TaskStatus>>[
                          for (final s in TaskStatus.values)
                            PopupMenuItem<TaskStatus>(
                              value: s,
                              child: Text(s.label,
                                  style: AppTypography.bodyDesktop(c)),
                            ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.bgSurface2,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: c.borderSubtle, width: 1),
                          ),
                          child: Text(
                            status.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: widget.isMultiSelected
                                  ? c.textPrimary
                                  : (status.isClosed
                                      ? c.textMuted
                                      : c.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        // Title -> opens inspector (Expanded absorbs 0-4px selection/focus border cleanly)
        Expanded(
          child: widget.selectionActive
              ? Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyDesktop(c).copyWith(
                            color: widget.isMultiSelected
                                ? c.textPrimary
                                : ((!task.isEvent && status.isClosed)
                                    ? c.textMuted
                                    : c.textPrimary),
                            decoration: (!task.isEvent && status.isClosed)
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      if (task.scheduledTime != null &&
                          task.scheduledTime!.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          task.scheduledTime!,
                          style: AppTypography.tabular(
                            AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.accentPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : InstantDoubleTapDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onOpenTask,
                  onDoubleTap: widget.onOpenTaskFullScreen,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyDesktop(c).copyWith(
                              color: (!task.isEvent && status.isClosed)
                                  ? c.textMuted
                                  : c.textPrimary,
                              decoration: (!task.isEvent && status.isClosed)
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (task.scheduledTime != null &&
                            task.scheduledTime!.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            task.scheduledTime!,
                            style: AppTypography.tabular(
                              AppTypography.meta(c).copyWith(
                                fontSize: 11,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
        // Project / Area inline picker
        SizedBox(
          width: widths.project,
          child: IgnorePointer(
            ignoring: widget.selectionActive,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppPopupMenuButton<String>(
                color: c.bgSurface3,
                onSelected: (val) {
                  if (val == 'none') {
                    repo.patchTask(task.id, <String, Object?>{
                      'projectId': null,
                      'sectionId': null,
                    });
                  } else if (val.startsWith('proj:')) {
                    final id = val.substring(5);
                    final pr = projects.where((p) => p.id == id).firstOrNull;
                    repo.patchTask(task.id, <String, Object?>{
                      'projectId': id,
                      'sectionId': null,
                      if (pr?.areaId != null) 'areaId': pr!.areaId,
                    });
                  } else if (val.startsWith('area:')) {
                    repo.patchTask(task.id, <String, Object?>{
                      'areaId': val.substring(5),
                    });
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'none',
                    child: Text('Без проекта',
                        style: AppTypography.bodyDesktop(c)),
                  ),
                  for (final p in projects)
                    PopupMenuItem<String>(
                      value: 'proj:${p.id}',
                      child: Text(p.name, style: AppTypography.bodyDesktop(c)),
                    ),
                  if (areas.isNotEmpty) const PopupMenuDivider(),
                  for (final a in areas)
                    PopupMenuItem<String>(
                      value: 'area:${a.id}',
                      child: Text(a.name, style: AppTypography.bodyDesktop(c)),
                    ),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        project?.name ?? area?.name ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Flags inline toggles
        SizedBox(
          width: widths.flags,
          child: IgnorePointer(
            ignoring: widget.selectionActive,
            child: Row(
              children: <Widget>[
                GestureDetector(
                  onTap: () => repo.patchTask(task.id, <String, Object?>{
                    'isImportant': !task.isImportant,
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.flag_rounded,
                      size: 15,
                      color: task.isImportant
                          ? c.semanticImportant
                          : c.textMuted.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () => repo.moveTaskToMatrixQuadrant(
                    task: task,
                    targetImportant: task.isImportant,
                    targetUrgent: !effectiveUrgent,
                    today: today,
                    autoUrgentDays: autoUrgentDays,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.bolt_rounded,
                      size: 15,
                      color: effectiveUrgent
                          ? c.semanticDanger
                          : c.textMuted.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Scheduled date inline picker
        SizedBox(
          width: widths.scheduled,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: IgnorePointer(
                ignoring: widget.selectionActive,
                child: _InlineDateCell(
                  date: scheduled,
                  today: today,
                  emptyText: '—',
                  highlightColor: scheduled != null &&
                          scheduled < today &&
                          !status.isClosed
                      ? c.semanticDanger
                      : null,
                  onSelectDate: (d) =>
                      repo.patchTask(task.id, <String, Object?>{
                    'scheduledDate': d?.toIsoString(),
                  }),
                ),
              ),
            ),
          ),
        ),
        // Deadline inline picker
        SizedBox(
          width: widths.deadline,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: IgnorePointer(
                ignoring: widget.selectionActive,
                child: _InlineDateCell(
                  date: deadline,
                  today: today,
                  emptyText: '—',
                  leadingIcon: Icons.flag_rounded,
                  highlightColor: TaskUrgencyHelper.isDeadlineNear(task, today,
                          thresholdDays: autoUrgentDays)
                      ? c.semanticDanger
                      : null,
                  onSelectDate: (d) =>
                      repo.patchTask(task.id, <String, Object?>{
                    'deadline': d?.toIsoString(),
                    'suppressAutoUrgent': false,
                  }),
                ),
              ),
            ),
          ),
        ),
        // Tags inline picker
        SizedBox(
          width: widths.tags,
          child: IgnorePointer(
            ignoring: widget.selectionActive,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppPopupMenuButton<String>(
                color: c.bgSurface3,
                onSelected: (tagId) => repo.setTaskTag(
                  taskId: task.id,
                  tagId: tagId,
                  attached: !attachedTagIds.contains(tagId),
                ),
                itemBuilder: (_) => allTags.isEmpty
                    ? <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          enabled: false,
                          child:
                              Text('Нет тегов', style: AppTypography.meta(c)),
                        ),
                      ]
                    : <PopupMenuEntry<String>>[
                        for (final tag in allTags)
                          PopupMenuItem<String>(
                            value: tag.id,
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  attachedTagIds.contains(tag.id)
                                      ? Icons.check_box_rounded
                                      : Icons.check_box_outline_blank_rounded,
                                  size: 15,
                                  color: c.accentPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '#${tag.name}',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ],
                            ),
                          ),
                      ],
                child: Text(
                  attachedTags.isEmpty
                      ? '—'
                      : attachedTags.map((t) => '#${t.name}').join(' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta(c),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final rowContainer = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: widths.hPad),
        decoration: BoxDecoration(
          color: (!task.isEvent && (widget.isMultiSelected || widget.selected))
              ? c.bgCanvas
              : (_hovered && !widget.selectionActive
                  ? c.bgSurface1
                  : c.bgCanvas),
          border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
        ),
        child: task.isEvent
            ? Row(
                children: <Widget>[
                  const SizedBox(width: _TableColumnWidths.selectionGutter),
                  Expanded(child: rowCells),
                ],
              )
            : TaskSelectionRegion(
                task: task,
                isSelectedVisual: widget.selected,
                borderRadius: 0,
                reserveGutterDesktop: true,
                showMobileLeadingSlot: false,
                onOpenDetail: widget.onOpenTask,
                child: rowCells,
              ),
      ),
    );
    return rowContainer;
  }
}

class _InlineDateCell extends StatelessWidget {
  final LocalDate? date;
  final LocalDate today;
  final String emptyText;
  final IconData? leadingIcon;
  final Color? highlightColor;
  final ValueChanged<LocalDate?> onSelectDate;

  const _InlineDateCell({
    required this.date,
    required this.today,
    required this.emptyText,
    required this.onSelectDate,
    this.leadingIcon,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppPopupMenuButton<String>(
      color: c.bgSurface3,
      onSelected: (choice) async {
        switch (choice) {
          case 'today':
            onSelectDate(today);
          case 'tomorrow':
            onSelectDate(today.addDays(1));
          case 'next_week':
            onSelectDate(today.addDays(7));
          case 'pick':
            final picked = await TaskViewHelpers.pickLocalDate(
              context,
              initialDate: date ?? today,
            );
            if (picked != null) onSelectDate(picked);
          case 'clear':
            onSelectDate(null);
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
          value: 'next_week',
          child: Text('Через неделю', style: AppTypography.bodyDesktop(c)),
        ),
        PopupMenuItem<String>(
          value: 'pick',
          child: Text('Выбрать дату...', style: AppTypography.bodyDesktop(c)),
        ),
        if (date != null)
          PopupMenuItem<String>(
            value: 'clear',
            child: Text('Очистить', style: AppTypography.bodyDesktop(c)),
          ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leadingIcon != null && date != null) ...<Widget>[
            Icon(
              leadingIcon,
              size: 12,
              color: highlightColor ?? c.textSecondary,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              date?.formatRelativeRussian(relativeTo: today) ?? emptyText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabular(
                AppTypography.meta(c).copyWith(
                  color: highlightColor ??
                      (date == null ? c.textMuted : c.textSecondary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final bool showDot;

  const _CompactToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final size = isMobile ? 36.0 : 32.0;

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active
                ? (c.isLight ? c.activeFill : c.bgSurface3)
                : (c.isLight ? c.bgCanvas : c.bgSurface1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? c.accentPrimary : c.borderSubtle,
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: isMobile ? 18 : 16,
                color: active ? c.accentPrimary : c.textSecondary,
              ),
              if (showDot)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.accentPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupingSortMenu extends StatelessWidget {
  final TaskFilterConfig config;
  final ValueChanged<TaskFilterConfig> onChanged;
  final ValueChanged<TaskGroupBy> onGroupByChanged;

  const _GroupingSortMenu({
    required this.config,
    required this.onChanged,
    required this.onGroupByChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final size = isMobile ? 36.0 : 32.0;

    Widget buildIconBox(IconData icon, bool active) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active
                ? (c.isLight ? c.activeFill : c.bgSurface3)
                : (c.isLight ? c.bgCanvas : c.bgSurface1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? c.accentPrimary : c.borderSubtle,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: isMobile ? 18 : 16,
            color: active ? c.accentPrimary : c.textSecondary,
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppPopupMenuButton<TaskGroupBy>(
          color: c.bgSurface3,
          tooltip: 'Группировка: ${config.groupBy.label}',
          onSelected: onGroupByChanged,
          itemBuilder: (_) => <PopupMenuEntry<TaskGroupBy>>[
            for (final g in TaskGroupBy.values)
              PopupMenuItem<TaskGroupBy>(
                value: g,
                child: Row(
                  children: <Widget>[
                    Icon(
                      config.groupBy == g
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 14,
                      color:
                          config.groupBy == g ? c.accentPrimary : c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(g.label, style: AppTypography.bodyDesktop(c)),
                  ],
                ),
              ),
          ],
          child: buildIconBox(
            Icons.workspaces_outlined,
            config.groupBy != TaskGroupBy.none,
          ),
        ),
        const SizedBox(width: 4),
        AppPopupMenuButton<TaskSortBy>(
          color: c.bgSurface3,
          tooltip: 'Сортировка: ${config.sortBy.label}',
          onSelected: (s) => onChanged(config.copyWith(sortBy: s)),
          itemBuilder: (_) => <PopupMenuEntry<TaskSortBy>>[
            for (final s in TaskSortBy.values)
              PopupMenuItem<TaskSortBy>(
                value: s,
                child: Row(
                  children: <Widget>[
                    Icon(
                      config.sortBy == s
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 14,
                      color: config.sortBy == s ? c.accentPrimary : c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(s.label, style: AppTypography.bodyDesktop(c)),
                  ],
                ),
              ),
          ],
          child: buildIconBox(
            Icons.sort_rounded,
            config.sortBy != TaskSortBy.sortOrder,
          ),
        ),
      ],
    );
  }
}

class _FilterBuilderPanel extends StatelessWidget {
  final TaskFilterConfig config;
  final List<Area> areas;
  final List<Project> projects;
  final List<Tag> tags;
  final ValueChanged<TaskFilterConfig> onChanged;

  const _FilterBuilderPanel({
    required this.config,
    required this.areas,
    required this.projects,
    required this.tags,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sectionLabelStyle = AppTypography.meta(c).copyWith(
      fontSize: 11,
      color: c.textMuted,
    );
    return AppSurface(
      level: AppSurfaceLevel.surface1,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('Статусы:', style: sectionLabelStyle),
              for (final s in TaskStatus.values)
                ViewTogglePill(
                  compact: true,
                  label: s.label,
                  selected: config.statuses.contains(s),
                  onTap: () {
                    final next = Set<TaskStatus>.from(config.statuses);
                    if (!next.add(s)) next.remove(s);
                    onChanged(config.copyWith(statuses: next));
                  },
                ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('Флаги:', style: sectionLabelStyle),
              ViewTogglePill(
                compact: true,
                label: 'Важно',
                selected: config.isImportant == true,
                onTap: () => onChanged(
                  config.isImportant == true
                      ? config.copyWith(clearIsImportant: true)
                      : config.copyWith(isImportant: true),
                ),
              ),
              ViewTogglePill(
                compact: true,
                label: 'Срочно',
                selected: config.isEffectiveUrgent == true,
                onTap: () => onChanged(
                  config.isEffectiveUrgent == true
                      ? config.copyWith(clearIsEffectiveUrgent: true)
                      : config.copyWith(isEffectiveUrgent: true),
                ),
              ),
              const SizedBox(width: 4),
              Text('Даты:', style: sectionLabelStyle),
              ViewTogglePill(
                compact: true,
                label: config.dateFrom == null
                    ? 'От: любая'
                    : 'От: ${config.dateFrom!.formatShortRussian()}',
                selected: config.dateFrom != null,
                onTap: () async {
                  if (config.dateFrom != null) {
                    onChanged(config.copyWith(clearDateFrom: true));
                    return;
                  }
                  final picked = await TaskViewHelpers.pickLocalDate(context);
                  if (picked != null) {
                    onChanged(config.copyWith(dateFrom: picked));
                  }
                },
              ),
              ViewTogglePill(
                compact: true,
                label: config.dateTo == null
                    ? 'До: любая'
                    : 'До: ${config.dateTo!.formatShortRussian()}',
                selected: config.dateTo != null,
                onTap: () async {
                  if (config.dateTo != null) {
                    onChanged(config.copyWith(clearDateTo: true));
                    return;
                  }
                  final picked = await TaskViewHelpers.pickLocalDate(context);
                  if (picked != null) {
                    onChanged(config.copyWith(dateTo: picked));
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 5),
          // Spec §4: ALWAYS show `Сферы:` with `Без сферы` pill FIRST, even when 0 areas exist!
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('Сферы:', style: sectionLabelStyle),
              ViewTogglePill(
                compact: true,
                label: 'Без сферы',
                selected: config.includeUnassignedArea,
                onTap: () => onChanged(
                  config.copyWith(
                    includeUnassignedArea: !config.includeUnassignedArea,
                  ),
                ),
              ),
              for (final a in areas)
                ViewTogglePill(
                  compact: true,
                  label: a.name,
                  selected: config.areaIds.contains(a.id),
                  onTap: () {
                    final next = Set<String>.from(config.areaIds);
                    if (!next.add(a.id)) next.remove(a.id);
                    onChanged(config.copyWith(areaIds: next));
                  },
                ),
            ],
          ),
          if (projects.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text('Проекты:', style: sectionLabelStyle),
                for (final p in projects)
                  ViewTogglePill(
                    compact: true,
                    label: p.name,
                    selected: config.projectIds.contains(p.id),
                    onTap: () {
                      final next = Set<String>.from(config.projectIds);
                      if (!next.add(p.id)) next.remove(p.id);
                      onChanged(config.copyWith(projectIds: next));
                    },
                  ),
              ],
            ),
          ],
          if (tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text('Теги:', style: sectionLabelStyle),
                for (final tag in tags)
                  ViewTogglePill(
                    compact: true,
                    label: '#${tag.name}',
                    selected: config.tagIds.contains(tag.id),
                    onTap: () {
                      final next = Set<String>.from(config.tagIds);
                      if (!next.add(tag.id)) next.remove(tag.id);
                      onChanged(config.copyWith(tagIds: next));
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MobileSortBar extends StatelessWidget {
  final TaskSortBy sortBy;
  final bool ascending;
  final int count;
  final ValueChanged<TaskSortBy> onSelectSort;
  final VoidCallback onToggleOrder;

  const _MobileSortBar({
    required this.sortBy,
    required this.ascending,
    required this.count,
    required this.onSelectSort,
    required this.onToggleOrder,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          AppPopupMenuButton<TaskSortBy>(
            color: c.bgSurface3,
            onSelected: onSelectSort,
            itemBuilder: (_) => <PopupMenuEntry<TaskSortBy>>[
              for (final s in TaskSortBy.values)
                PopupMenuItem<TaskSortBy>(
                  value: s,
                  child: Text(s.label, style: AppTypography.bodyDesktop(c)),
                ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.sort_rounded, size: 14, color: c.textMuted),
                const SizedBox(width: 5),
                Text(
                  sortBy.label,
                  style: AppTypography.meta(c).copyWith(color: c.textSecondary),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 14,
                  color: c.textMuted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggleOrder,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 13,
                color: c.accentPrimary,
              ),
            ),
          ),
          const Spacer(),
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

class _MobileTaskTableRow extends ConsumerWidget {
  final Task task;
  final List<Area> areas;
  final List<Project> projects;
  final List<Tag> allTags;
  final Project? project;
  final Area? area;
  final List<Tag> attachedTags;
  final Set<String> attachedTagIds;
  final LocalDate today;
  final int autoUrgentDays;
  final bool selectionActive;
  final bool isMultiSelected;
  final VoidCallback onOpenTask;
  final VoidCallback? onOpenTaskFullScreen;

  const _MobileTaskTableRow({
    required this.task,
    required this.areas,
    required this.projects,
    required this.allTags,
    required this.project,
    required this.area,
    required this.attachedTags,
    required this.attachedTagIds,
    required this.today,
    required this.autoUrgentDays,
    required this.selectionActive,
    required this.isMultiSelected,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final repo = ref.read(taskRepositoryProvider);
    final status = TaskStatus.fromValue(task.status);
    final autoUrgent = TaskUrgencyHelper.isAutoUrgent(
      task,
      today,
      thresholdDays: autoUrgentDays,
    );
    final effectiveUrgent = task.isUrgent || autoUrgent;
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);

    final rowContent = Container(
      padding: EdgeInsets.symmetric(
        horizontal: selectionActive ? 8 : 14,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: IgnorePointer(
        ignoring: selectionActive,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Line 1: Status/Event pill + Title + Time + Importance/Urgency toggles
            Row(
              children: <Widget>[
                if (task.isEvent)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentPrimary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: c.accentPrimary.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      Icons.event_rounded,
                      size: 12,
                      color: c.accentPrimary,
                    ),
                  )
                else
                  AppPopupMenuButton<TaskStatus>(
                    color: c.bgSurface3,
                    padding: EdgeInsets.zero,
                    borderRadius: BorderRadius.circular(5),
                    onSelected: (next) {
                      if (next == TaskStatus.done && !status.isClosed) {
                        repo.toggleTaskCompletion(task, today: today);
                      } else {
                        repo.patchTask(task.id, <String, Object?>{
                          'status': next.value,
                          'completedAt': next.isClosed
                              ? DateTime.now().millisecondsSinceEpoch
                              : null,
                        });
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<TaskStatus>>[
                      for (final s in TaskStatus.values)
                        PopupMenuItem<TaskStatus>(
                          value: s,
                          child:
                              Text(s.label, style: AppTypography.bodyDesktop(c)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSurface2,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Text(
                        status.label,
                        maxLines: 1,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 10.5,
                          color: isMultiSelected
                              ? c.textPrimary
                              : (status.isClosed ? c.textMuted : c.textPrimary),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: selectionActive
                      ? Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontSize: 13.5,
                                  color: isMultiSelected
                                      ? c.textPrimary
                                      : ((!task.isEvent && status.isClosed)
                                          ? c.textMuted
                                          : c.textPrimary),
                                  decoration: (!task.isEvent && status.isClosed)
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            if (task.scheduledTime != null &&
                                task.scheduledTime!.isNotEmpty) ...<Widget>[
                              const SizedBox(width: 6),
                              Text(
                                task.scheduledTime!,
                                style: AppTypography.tabular(
                                  AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: c.accentPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      : InstantDoubleTapDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onOpenTask,
                          onDoubleTap: onOpenTaskFullScreen,
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyDesktop(c).copyWith(
                                    fontSize: 13.5,
                                    color: (!task.isEvent && status.isClosed)
                                        ? c.textMuted
                                        : c.textPrimary,
                                    decoration:
                                        (!task.isEvent && status.isClosed)
                                            ? TextDecoration.lineThrough
                                            : null,
                                  ),
                                ),
                              ),
                              if (task.scheduledTime != null &&
                                  task.scheduledTime!.isNotEmpty) ...<Widget>[
                                const SizedBox(width: 6),
                                Text(
                                  task.scheduledTime!,
                                  style: AppTypography.tabular(
                                    AppTypography.meta(c).copyWith(
                                      fontSize: 11,
                                      color: c.accentPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => repo.patchTask(task.id, <String, Object?>{
                    'isImportant': !task.isImportant,
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      Icons.flag_rounded,
                      size: 14,
                      color: task.isImportant
                          ? c.semanticImportant
                          : c.textMuted.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => repo.moveTaskToMatrixQuadrant(
                    task: task,
                    targetImportant: task.isImportant,
                    targetUrgent: !effectiveUrgent,
                    today: today,
                    autoUrgentDays: autoUrgentDays,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      Icons.bolt_rounded,
                      size: 14,
                      color: effectiveUrgent
                          ? c.semanticDanger
                          : c.textMuted.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            // Line 2: Compact single-line meta bar (Project/Area · Plan · Deadline · Tags)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  AppPopupMenuButton<String>(
                    color: c.bgSurface3,
                    onSelected: (val) {
                      if (val == 'none') {
                        repo.patchTask(task.id, const <String, Object?>{
                          'projectId': null,
                          'sectionId': null,
                        });
                      } else if (val.startsWith('proj:')) {
                        final id = val.substring(5);
                        final pr =
                            projects.where((p) => p.id == id).firstOrNull;
                        repo.patchTask(task.id, <String, Object?>{
                          'projectId': id,
                          'sectionId': null,
                          if (pr?.areaId != null) 'areaId': pr!.areaId,
                        });
                      } else if (val.startsWith('area:')) {
                        repo.patchTask(task.id, <String, Object?>{
                          'areaId': val.substring(5),
                        });
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'none',
                        child: Text('Без проекта',
                            style: AppTypography.bodyDesktop(c)),
                      ),
                      for (final p in projects)
                        PopupMenuItem<String>(
                          value: 'proj:${p.id}',
                          child:
                              Text(p.name, style: AppTypography.bodyDesktop(c)),
                        ),
                      if (areas.isNotEmpty) const PopupMenuDivider(),
                      for (final a in areas)
                        PopupMenuItem<String>(
                          value: 'area:${a.id}',
                          child:
                              Text(a.name, style: AppTypography.bodyDesktop(c)),
                        ),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          project?.name ?? area?.name ?? 'Проект',
                          maxLines: 1,
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11.5,
                            color: (project != null || area != null)
                                ? c.textSecondary
                                : c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      '·',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ),
                  _InlineDateCell(
                    date: scheduled,
                    today: today,
                    emptyText: 'План',
                    highlightColor: scheduled != null &&
                            scheduled < today &&
                            !status.isClosed
                        ? c.semanticDanger
                        : null,
                    onSelectDate: (d) =>
                        repo.patchTask(task.id, <String, Object?>{
                      'scheduledDate': d?.toIsoString(),
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      '·',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ),
                  _InlineDateCell(
                    date: deadline,
                    today: today,
                    emptyText: 'Дедлайн',
                    leadingIcon: Icons.flag_rounded,
                    highlightColor: TaskUrgencyHelper.isDeadlineNear(
                            task, today,
                            thresholdDays: autoUrgentDays)
                        ? c.semanticDanger
                        : null,
                    onSelectDate: (d) =>
                        repo.patchTask(task.id, <String, Object?>{
                      'deadline': d?.toIsoString(),
                      'suppressAutoUrgent': false,
                    }),
                  ),
                  if (allTags.isNotEmpty ||
                      attachedTags.isNotEmpty) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Text(
                        '·',
                        style:
                            AppTypography.meta(c).copyWith(color: c.textMuted),
                      ),
                    ),
                    AppPopupMenuButton<String>(
                      color: c.bgSurface3,
                      onSelected: (tagId) => repo.setTaskTag(
                        taskId: task.id,
                        tagId: tagId,
                        attached: !attachedTagIds.contains(tagId),
                      ),
                      itemBuilder: (_) => <PopupMenuEntry<String>>[
                        for (final tag in allTags)
                          PopupMenuItem<String>(
                            value: tag.id,
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  attachedTagIds.contains(tag.id)
                                      ? Icons.check_box_rounded
                                      : Icons.check_box_outline_blank_rounded,
                                  size: 15,
                                  color: c.accentPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '#${tag.name}',
                                  style: AppTypography.bodyDesktop(c),
                                ),
                              ],
                            ),
                          ),
                      ],
                      child: Text(
                        attachedTags.isEmpty
                            ? '#теги'
                            : attachedTags.map((t) => '#${t.name}').join(' '),
                        maxLines: 1,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11.5,
                          color: attachedTags.isEmpty
                              ? c.textMuted
                              : c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (task.isEvent) return rowContent;
    return TaskSelectionRegion(
      task: task,
      borderRadius: 0,
      reserveGutterDesktop: false,
      showMobileLeadingSlot: true,
      onOpenDetail: onOpenTask,
      child: rowContent,
    );
  }
}
