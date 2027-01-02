import 'dart:convert';

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import 'project_filter_config.dart';
import 'task_models.dart';

/// Grouping axis for the Linear-style Task Table view.
enum TaskGroupBy {
  none('none', 'Без группировки'),
  section('section', 'По секции'),
  status('status', 'По статусу'),
  project('project', 'По проекту'),
  area('area', 'По сфере'),
  scheduledDate('scheduled_date', 'По дате');

  final String value;
  final String label;

  const TaskGroupBy(this.value, this.label);

  static TaskGroupBy fromValue(String? raw) {
    for (final g in values) {
      if (g.value == raw) return g;
    }
    return TaskGroupBy.none;
  }
}

/// Sorting axis for the Linear-style Task Table view.
enum TaskSortBy {
  sortOrder('sort_order', 'Порядок'),
  title('title', 'Название'),
  status('status', 'Статус'),
  scheduledDate('scheduled_date', 'План'),
  deadline('deadline', 'Дедлайн'),
  updatedAt('updated_at', 'Обновлено');

  final String value;
  final String label;

  const TaskSortBy(this.value, this.label);

  static TaskSortBy fromValue(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return TaskSortBy.sortOrder;
  }
}

/// Combinable filter, grouping, and sorting configuration for the Task Table view.
class TaskFilterConfig {
  final Set<TaskStatus> statuses;
  final Set<String> areaIds;
  final bool includeUnassignedArea;
  final Set<String> projectIds;
  final Set<String> tagIds;
  final bool? isImportant;
  final bool? isEffectiveUrgent;
  final LocalDate? dateFrom;
  final LocalDate? dateTo;
  final String searchQuery;
  final TaskGroupBy groupBy;
  final TaskSortBy sortBy;
  final bool sortAscending;
  final bool showCompleted;
  final ProjectFilterConfig? unifiedFilter;

  const TaskFilterConfig({
    this.statuses = const <TaskStatus>{},
    this.areaIds = const <String>{},
    this.includeUnassignedArea = false,
    this.projectIds = const <String>{},
    this.tagIds = const <String>{},
    this.isImportant,
    this.isEffectiveUrgent,
    this.dateFrom,
    this.dateTo,
    this.searchQuery = '',
    this.groupBy = TaskGroupBy.none,
    this.sortBy = TaskSortBy.sortOrder,
    this.sortAscending = true,
    this.showCompleted = false,
    this.unifiedFilter,
  });

  bool get hasActiveFilters =>
      statuses.isNotEmpty ||
      areaIds.isNotEmpty ||
      includeUnassignedArea ||
      projectIds.isNotEmpty ||
      tagIds.isNotEmpty ||
      isImportant != null ||
      isEffectiveUrgent != null ||
      dateFrom != null ||
      dateTo != null ||
      searchQuery.trim().isNotEmpty ||
      showCompleted ||
      (unifiedFilter?.hasActiveFilters ?? false);

  /// Extracts the unified top-right filter config stored in a saved preset,
  /// converting legacy table-only filter fields when absent.
  ProjectFilterConfig toUnifiedFilter() {
    if (unifiedFilter != null) return unifiedFilter!;
    return ProjectFilterConfig(
      statuses: statuses,
      areaIds: areaIds,
      includeUnassignedArea: includeUnassignedArea,
      projectIds: projectIds,
      tagIds: tagIds,
      isImportant: isImportant == true,
      isUrgent: isEffectiveUrgent == true,
      showCompleted: showCompleted,
    );
  }

  TaskFilterConfig copyWith({
    Set<TaskStatus>? statuses,
    Set<String>? areaIds,
    bool? includeUnassignedArea,
    Set<String>? projectIds,
    Set<String>? tagIds,
    bool? isImportant,
    bool clearIsImportant = false,
    bool? isEffectiveUrgent,
    bool clearIsEffectiveUrgent = false,
    LocalDate? dateFrom,
    bool clearDateFrom = false,
    LocalDate? dateTo,
    bool clearDateTo = false,
    String? searchQuery,
    TaskGroupBy? groupBy,
    TaskSortBy? sortBy,
    bool? sortAscending,
    bool? showCompleted,
    ProjectFilterConfig? unifiedFilter,
    bool clearUnifiedFilter = false,
  }) {
    return TaskFilterConfig(
      statuses: statuses ?? this.statuses,
      areaIds: areaIds ?? this.areaIds,
      includeUnassignedArea:
          includeUnassignedArea ?? this.includeUnassignedArea,
      projectIds: projectIds ?? this.projectIds,
      tagIds: tagIds ?? this.tagIds,
      isImportant: clearIsImportant ? null : (isImportant ?? this.isImportant),
      isEffectiveUrgent: clearIsEffectiveUrgent
          ? null
          : (isEffectiveUrgent ?? this.isEffectiveUrgent),
      dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDateTo ? null : (dateTo ?? this.dateTo),
      searchQuery: searchQuery ?? this.searchQuery,
      groupBy: groupBy ?? this.groupBy,
      sortBy: sortBy ?? this.sortBy,
      sortAscending: sortAscending ?? this.sortAscending,
      showCompleted: showCompleted ?? this.showCompleted,
      unifiedFilter:
          clearUnifiedFilter ? null : (unifiedFilter ?? this.unifiedFilter),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'statuses': <String>[for (final s in statuses) s.value],
        'areaIds': areaIds.toList()..sort(),
        'includeUnassignedArea': includeUnassignedArea,
        'projectIds': projectIds.toList()..sort(),
        'tagIds': tagIds.toList()..sort(),
        'isImportant': isImportant,
        'isEffectiveUrgent': isEffectiveUrgent,
        'dateFrom': dateFrom?.toIsoString(),
        'dateTo': dateTo?.toIsoString(),
        'searchQuery': searchQuery,
        'groupBy': groupBy.value,
        'sortBy': sortBy.value,
        'sortAscending': sortAscending,
        'showCompleted': showCompleted,
        if (unifiedFilter != null) 'unifiedFilter': unifiedFilter!.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  static TaskFilterConfig fromJsonString(String raw) {
    if (raw.trim().isEmpty) return const TaskFilterConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const TaskFilterConfig();

      Set<String> readStringSet(String key) {
        final v = decoded[key];
        if (v is! List) return const <String>{};
        return <String>{
          for (final item in v)
            if (item is String && item.isNotEmpty) item,
        };
      }

      final statusRaw = decoded['statuses'];
      final statuses = <TaskStatus>{
        if (statusRaw is List)
          for (final item in statusRaw)
            if (item is String) TaskStatus.fromValue(item),
      };

      final unifiedRaw = decoded['unifiedFilter'];
      final unified = unifiedRaw is Map<String, dynamic>
          ? ProjectFilterConfig.fromJson(unifiedRaw)
          : null;

      return TaskFilterConfig(
        statuses: statuses,
        areaIds: readStringSet('areaIds'),
        includeUnassignedArea:
            (decoded['includeUnassignedArea'] as bool?) ?? false,
        projectIds: readStringSet('projectIds'),
        tagIds: readStringSet('tagIds'),
        isImportant: decoded['isImportant'] as bool?,
        isEffectiveUrgent: decoded['isEffectiveUrgent'] as bool?,
        dateFrom: LocalDate.tryParse(decoded['dateFrom'] as String?),
        dateTo: LocalDate.tryParse(decoded['dateTo'] as String?),
        searchQuery: (decoded['searchQuery'] as String?) ?? '',
        groupBy: TaskGroupBy.fromValue(decoded['groupBy'] as String?),
        sortBy: TaskSortBy.fromValue(decoded['sortBy'] as String?),
        sortAscending: (decoded['sortAscending'] as bool?) ?? true,
        showCompleted: (decoded['showCompleted'] as bool?) ?? false,
        unifiedFilter: unified,
      );
    } on FormatException {
      return const TaskFilterConfig();
    }
  }

  /// Applies filters and sorting to [tasks].
  List<Task> apply(
    List<Task> tasks, {
    required Map<String, Set<String>> tagIdsByTask,
    required LocalDate today,
    required int autoUrgentDays,
  }) {
    final q = searchQuery.trim().toLowerCase();

    final filtered = tasks.where((t) {
      if (t.deletedAt != null) return false;
      final status = TaskStatus.fromValue(t.status);

      if (statuses.isNotEmpty) {
        if (!statuses.contains(status)) return false;
      } else if (!showCompleted && status.isClosed) {
        return false;
      }

      final areaPass = (areaIds.isEmpty && !includeUnassignedArea) ||
          (t.areaId == null && includeUnassignedArea) ||
          (t.areaId != null && areaIds.contains(t.areaId));
      if (!areaPass) {
        return false;
      }

      if (projectIds.isNotEmpty &&
          (t.projectId == null || !projectIds.contains(t.projectId))) {
        return false;
      }

      if (tagIds.isNotEmpty) {
        final taskTags = tagIdsByTask[t.id] ?? const <String>{};
        if (!taskTags.any(tagIds.contains)) return false;
      }

      if (isImportant != null && t.isImportant != isImportant) {
        return false;
      }

      if (isEffectiveUrgent != null) {
        final effective = TaskUrgencyHelper.isEffectiveUrgent(
          t,
          today,
          thresholdDays: autoUrgentDays,
        );
        if (effective != isEffectiveUrgent) return false;
      }

      if (dateFrom != null || dateTo != null) {
        final scheduled = LocalDate.tryParse(t.scheduledDate);
        final deadline = LocalDate.tryParse(t.deadline);
        final anchor = scheduled ?? deadline;
        if (anchor == null) return false;
        if (dateFrom != null && anchor < dateFrom!) return false;
        if (dateTo != null && anchor > dateTo!) return false;
      }

      if (q.isNotEmpty) {
        final inTitle = t.title.toLowerCase().contains(q);
        final inDesc = (t.descriptionMd ?? '').toLowerCase().contains(q);
        if (!inTitle && !inDesc) return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      final cmp = _compare(a, b);
      return sortAscending ? cmp : -cmp;
    });

    return filtered;
  }

  int _compare(Task a, Task b) {
    switch (sortBy) {
      case TaskSortBy.sortOrder:
        return a.sortOrder.compareTo(b.sortOrder);
      case TaskSortBy.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case TaskSortBy.status:
        final sa = TaskStatus.fromValue(a.status).index;
        final sb = TaskStatus.fromValue(b.status).index;
        final cmp = sa.compareTo(sb);
        return cmp != 0 ? cmp : a.sortOrder.compareTo(b.sortOrder);
      case TaskSortBy.scheduledDate:
        return _compareNullableDate(a.scheduledDate, b.scheduledDate, a, b);
      case TaskSortBy.deadline:
        return _compareNullableDate(a.deadline, b.deadline, a, b);
      case TaskSortBy.updatedAt:
        final cmp = a.updatedAt.compareTo(b.updatedAt);
        return cmp != 0 ? cmp : a.sortOrder.compareTo(b.sortOrder);
    }
  }

  static int _compareNullableDate(String? da, String? db, Task a, Task b) {
    if (da == null && db == null) return a.sortOrder.compareTo(b.sortOrder);
    if (da == null) return 1;
    if (db == null) return -1;
    final cmp = da.compareTo(db);
    return cmp != 0 ? cmp : a.sortOrder.compareTo(b.sortOrder);
  }
}
