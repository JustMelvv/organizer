import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import 'task_models.dart';

/// Optional single-choice date preset in Project filters (§4).
enum ProjectDatePreset {
  today('today', 'Сегодня'),
  week('week', 'Неделя'),
  overdue('overdue', 'Просрочено'),
  noDate('no_date', 'Без даты');

  final String value;
  final String label;

  const ProjectDatePreset(this.value, this.label);

  static ProjectDatePreset? fromValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final p in values) {
      if (p.value == raw) return p;
    }
    return null;
  }
}

/// Session-local project filter configuration (§4).
///
/// Semantics: OR within a filter family, AND across families.
/// Explicit [statuses] override the default hide-closed gate (`showCompleted`).
@immutable
class ProjectFilterConfig {
  final Set<String> sectionIds;
  final bool includeUnassignedSection;
  final Set<String> assigneeIds;
  final bool includeMine;
  final bool includeUnassignedAssignee;
  final Set<String> creatorIds;
  final Set<TaskStatus> statuses;
  final bool isImportant;
  final bool isUrgent;
  final Set<String> tagIds;
  final Set<String> areaIds;
  final bool includeUnassignedArea;
  final Set<String> projectIds;
  final ProjectDatePreset? datePreset;
  final bool groupBySections;
  final bool showEmptySections;
  final bool groupByDate;
  final bool showCompleted;

  const ProjectFilterConfig({
    this.sectionIds = const <String>{},
    this.includeUnassignedSection = false,
    this.assigneeIds = const <String>{},
    this.includeMine = false,
    this.includeUnassignedAssignee = false,
    this.creatorIds = const <String>{},
    this.statuses = const <TaskStatus>{},
    this.isImportant = false,
    this.isUrgent = false,
    this.tagIds = const <String>{},
    this.areaIds = const <String>{},
    this.includeUnassignedArea = false,
    this.projectIds = const <String>{},
    this.datePreset,
    this.groupBySections = true,
    this.showEmptySections = true,
    this.groupByDate = true,
    this.showCompleted = false,
  });

  static const ProjectFilterConfig empty = ProjectFilterConfig();

  bool get hasSectionFamily => sectionIds.isNotEmpty || includeUnassignedSection;
  bool get hasAssigneeFamily =>
      assigneeIds.isNotEmpty || includeMine || includeUnassignedAssignee;
  bool get hasCreatorFamily => creatorIds.isNotEmpty;
  bool get hasStatusFamily => statuses.isNotEmpty;
  bool get hasPriorityFamily => isImportant || isUrgent;
  bool get hasTagFamily => tagIds.isNotEmpty;
  bool get hasAreaFamily => areaIds.isNotEmpty || includeUnassignedArea;
  bool get hasProjectFamily => projectIds.isNotEmpty;
  bool get hasDateFamily => datePreset != null;

  /// Number of nonempty filter families (used for the active badge dot & label).
  int get activeFamilyCount {
    var count = 0;
    if (hasSectionFamily) count++;
    if (hasAssigneeFamily) count++;
    if (hasCreatorFamily) count++;
    if (hasStatusFamily) count++;
    if (hasPriorityFamily) count++;
    if (hasTagFamily) count++;
    if (hasAreaFamily) count++;
    if (hasProjectFamily) count++;
    if (hasDateFamily) count++;
    return count;
  }

  bool get hasActiveFilters => activeFamilyCount > 0;

  /// Whether display toggles differ from their defaults.
  bool get hasDisplayOverrides =>
      !groupBySections || !showEmptySections || !groupByDate || showCompleted;

  /// Whether both filter families and display toggles are at default values.
  bool get isDefault => !hasActiveFilters && !hasDisplayOverrides;

  ProjectFilterConfig reset() => empty;

  ProjectFilterConfig copyWith({
    Set<String>? sectionIds,
    bool? includeUnassignedSection,
    Set<String>? assigneeIds,
    bool? includeMine,
    bool? includeUnassignedAssignee,
    Set<String>? creatorIds,
    Set<TaskStatus>? statuses,
    bool? isImportant,
    bool? isUrgent,
    Set<String>? tagIds,
    Set<String>? areaIds,
    bool? includeUnassignedArea,
    Set<String>? projectIds,
    ProjectDatePreset? datePreset,
    bool clearDatePreset = false,
    bool? groupBySections,
    bool? showEmptySections,
    bool? groupByDate,
    bool? showCompleted,
  }) {
    return ProjectFilterConfig(
      sectionIds: sectionIds ?? this.sectionIds,
      includeUnassignedSection:
          includeUnassignedSection ?? this.includeUnassignedSection,
      assigneeIds: assigneeIds ?? this.assigneeIds,
      includeMine: includeMine ?? this.includeMine,
      includeUnassignedAssignee:
          includeUnassignedAssignee ?? this.includeUnassignedAssignee,
      creatorIds: creatorIds ?? this.creatorIds,
      statuses: statuses ?? this.statuses,
      isImportant: isImportant ?? this.isImportant,
      isUrgent: isUrgent ?? this.isUrgent,
      tagIds: tagIds ?? this.tagIds,
      areaIds: areaIds ?? this.areaIds,
      includeUnassignedArea:
          includeUnassignedArea ?? this.includeUnassignedArea,
      projectIds: projectIds ?? this.projectIds,
      datePreset: clearDatePreset ? null : (datePreset ?? this.datePreset),
      groupBySections: groupBySections ?? this.groupBySections,
      showEmptySections: showEmptySections ?? this.showEmptySections,
      groupByDate: groupByDate ?? this.groupByDate,
      showCompleted: showCompleted ?? this.showCompleted,
    );
  }

  /// Drops stale IDs after authoritative deletions.
  ProjectFilterConfig reconcile({
    Set<String>? validSectionIds,
    Set<String>? validMemberIds,
    Set<String>? validTagIds,
    Set<String>? validAreaIds,
    Set<String>? validProjectIds,
  }) {
    return copyWith(
      sectionIds: validSectionIds == null
          ? sectionIds
          : sectionIds.intersection(validSectionIds),
      assigneeIds: validMemberIds == null
          ? assigneeIds
          : assigneeIds.intersection(validMemberIds),
      creatorIds: validMemberIds == null
          ? creatorIds
          : creatorIds.intersection(validMemberIds),
      tagIds: validTagIds == null ? tagIds : tagIds.intersection(validTagIds),
      areaIds:
          validAreaIds == null ? areaIds : areaIds.intersection(validAreaIds),
      projectIds: validProjectIds == null
          ? projectIds
          : projectIds.intersection(validProjectIds),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'sectionIds': sectionIds.toList()..sort(),
        'includeUnassignedSection': includeUnassignedSection,
        'assigneeIds': assigneeIds.toList()..sort(),
        'includeMine': includeMine,
        'includeUnassignedAssignee': includeUnassignedAssignee,
        'creatorIds': creatorIds.toList()..sort(),
        'statuses': <String>[for (final s in statuses) s.value]..sort(),
        'isImportant': isImportant,
        'isUrgent': isUrgent,
        'tagIds': tagIds.toList()..sort(),
        'areaIds': areaIds.toList()..sort(),
        'includeUnassignedArea': includeUnassignedArea,
        'projectIds': projectIds.toList()..sort(),
        'datePreset': datePreset?.value,
        'groupBySections': groupBySections,
        'showEmptySections': showEmptySections,
        'groupByDate': groupByDate,
        'showCompleted': showCompleted,
      };

  String toJsonString() => jsonEncode(toJson());

  factory ProjectFilterConfig.fromJson(Map<String, dynamic> json) {
    Set<String> readStringSet(String key) {
      final raw = json[key];
      if (raw is! List) return const <String>{};
      return <String>{
        for (final item in raw)
          if (item is String && item.isNotEmpty) item,
      };
    }

    final statusRaw = json['statuses'];
    final statuses = <TaskStatus>{
      if (statusRaw is List)
        for (final item in statusRaw)
          if (item is String && item.isNotEmpty) TaskStatus.fromValue(item),
    };

    return ProjectFilterConfig(
      sectionIds: readStringSet('sectionIds'),
      includeUnassignedSection:
          (json['includeUnassignedSection'] as bool?) ?? false,
      assigneeIds: readStringSet('assigneeIds'),
      includeMine: (json['includeMine'] as bool?) ?? false,
      includeUnassignedAssignee:
          (json['includeUnassignedAssignee'] as bool?) ?? false,
      creatorIds: readStringSet('creatorIds'),
      statuses: statuses,
      isImportant: (json['isImportant'] as bool?) ?? false,
      isUrgent: (json['isUrgent'] as bool?) ?? false,
      tagIds: readStringSet('tagIds'),
      areaIds: readStringSet('areaIds'),
      includeUnassignedArea: (json['includeUnassignedArea'] as bool?) ?? false,
      projectIds: readStringSet('projectIds'),
      datePreset: ProjectDatePreset.fromValue(json['datePreset'] as String?),
      groupBySections: (json['groupBySections'] as bool?) ?? true,
      showEmptySections: (json['showEmptySections'] as bool?) ?? true,
      groupByDate: (json['groupByDate'] as bool?) ?? true,
      showCompleted: (json['showCompleted'] as bool?) ?? false,
    );
  }

  static ProjectFilterConfig fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return ProjectFilterConfig.empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return ProjectFilterConfig.empty;
      return ProjectFilterConfig.fromJson(decoded);
    } on FormatException {
      return ProjectFilterConfig.empty;
    }
  }

  /// Evaluates whether [task] matches this project filter.
  ///
  /// When [statuses] is empty and [showCompleted] is `false`, closed tasks are
  /// hidden by default. When [statuses] is nonempty, it overrides that gate.
  bool matches(
    Task task, {
    required Map<String, Set<String>> tagIdsByTask,
    required LocalDate today,
    required int autoUrgentDays,
    String? currentMemberId,
    bool? showCompleted,
    DateTime? now,
    Set<String>? validSectionIds,
    String? Function(Task task)? sectionIdResolver,
  }) {
    if (task.deletedAt != null) return false;
    final status = TaskStatus.fromValue(task.status);
    final effectiveShowCompleted = showCompleted ?? this.showCompleted;

    // 1. Status family (overrides default hide-closed gate)
    if (hasStatusFamily) {
      if (!statuses.contains(status)) return false;
    } else if (!effectiveShowCompleted && status.isClosed) {
      return false;
    }

    // 2. Section family (OR within family)
    if (hasSectionFamily) {
      final effectiveSectionId = sectionIdResolver != null
          ? sectionIdResolver(task)
          : ((task.sectionId != null &&
                  (validSectionIds == null ||
                      validSectionIds.contains(task.sectionId)))
              ? task.sectionId
              : null);
      final sectionPass =
          (effectiveSectionId == null && includeUnassignedSection) ||
              (effectiveSectionId != null &&
                  sectionIds.contains(effectiveSectionId));
      if (!sectionPass) return false;
    }

    // 3. Assignee family (OR within family; Мои aliases currentMemberId)
    if (hasAssigneeFamily) {
      final effectiveAssignees = <String>{
        ...assigneeIds,
        if (includeMine && currentMemberId != null && currentMemberId.isNotEmpty)
          currentMemberId,
      };
      final assigneePass =
          (task.assigneeMemberId == null && includeUnassignedAssignee) ||
              (task.assigneeMemberId != null &&
                  effectiveAssignees.contains(task.assigneeMemberId));
      if (!assigneePass) return false;
    }

    // 4. Creator family
    if (hasCreatorFamily) {
      if (task.creatorMemberId == null ||
          !creatorIds.contains(task.creatorMemberId)) {
        return false;
      }
    }

    // 5. Priority family (OR within family: Важно OR Срочно)
    if (hasPriorityFamily) {
      final matchImportant = isImportant && task.isImportant;
      final matchUrgent = isUrgent &&
          TaskUrgencyHelper.isEffectiveUrgent(
            task,
            today,
            thresholdDays: autoUrgentDays,
          );
      if (!matchImportant && !matchUrgent) return false;
    }

    // 6. Tags family (OR within family)
    if (hasTagFamily) {
      final taskTags = tagIdsByTask[task.id] ?? const <String>{};
      if (!taskTags.any(tagIds.contains)) return false;
    }

    // 6b. Areas family (OR within family; used in general scopes)
    if (hasAreaFamily) {
      final areaPass = (task.areaId == null && includeUnassignedArea) ||
          (task.areaId != null && areaIds.contains(task.areaId));
      if (!areaPass) return false;
    }

    // 6c. Projects family (OR within family; used in general scopes)
    if (hasProjectFamily) {
      if (task.projectId == null || !projectIds.contains(task.projectId)) {
        return false;
      }
    }

    // 7. Date preset family
    if (datePreset != null) {
      final scheduled = LocalDate.tryParse(task.scheduledDate);
      final deadline = LocalDate.tryParse(task.deadline);
      switch (datePreset!) {
        case ProjectDatePreset.today:
          if (scheduled != today && deadline != today) return false;
        case ProjectDatePreset.week:
          final weekStart = today.startOfWeek;
          final weekEnd = today.endOfWeek;
          final inWeekSched = scheduled != null &&
              scheduled >= weekStart &&
              scheduled <= weekEnd;
          final inWeekDead = deadline != null &&
              deadline >= weekStart &&
              deadline <= weekEnd;
          if (!inWeekSched && !inWeekDead) return false;
        case ProjectDatePreset.overdue:
          if (!TaskViewPredicates.isOverdue(task, today, now: now)) {
            return false;
          }
        case ProjectDatePreset.noDate:
          if (scheduled != null || deadline != null) return false;
      }
    }

    return true;
  }

  List<Task> apply(
    List<Task> tasks, {
    required Map<String, Set<String>> tagIdsByTask,
    required LocalDate today,
    required int autoUrgentDays,
    String? currentMemberId,
    bool? showCompleted,
    DateTime? now,
    Set<String>? validSectionIds,
    String? Function(Task task)? sectionIdResolver,
  }) {
    return tasks
        .where(
          (t) => matches(
            t,
            tagIdsByTask: tagIdsByTask,
            today: today,
            autoUrgentDays: autoUrgentDays,
            currentMemberId: currentMemberId,
            showCompleted: showCompleted,
            now: now,
            validSectionIds: validSectionIds,
            sectionIdResolver: sectionIdResolver,
          ),
        )
        .toList(growable: false);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProjectFilterConfig &&
        setEquals(sectionIds, other.sectionIds) &&
        includeUnassignedSection == other.includeUnassignedSection &&
        setEquals(assigneeIds, other.assigneeIds) &&
        includeMine == other.includeMine &&
        includeUnassignedAssignee == other.includeUnassignedAssignee &&
        setEquals(creatorIds, other.creatorIds) &&
        setEquals(statuses, other.statuses) &&
        isImportant == other.isImportant &&
        isUrgent == other.isUrgent &&
        setEquals(tagIds, other.tagIds) &&
        setEquals(areaIds, other.areaIds) &&
        includeUnassignedArea == other.includeUnassignedArea &&
        setEquals(projectIds, other.projectIds) &&
        datePreset == other.datePreset &&
        groupBySections == other.groupBySections &&
        showEmptySections == other.showEmptySections &&
        groupByDate == other.groupByDate &&
        showCompleted == other.showCompleted;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        Object.hashAllUnordered(sectionIds),
        includeUnassignedSection,
        Object.hashAllUnordered(assigneeIds),
        includeMine,
        includeUnassignedAssignee,
        Object.hashAllUnordered(creatorIds),
        Object.hashAllUnordered(statuses),
        isImportant,
        isUrgent,
        Object.hashAllUnordered(tagIds),
        Object.hashAllUnordered(areaIds),
        includeUnassignedArea,
        Object.hashAllUnordered(projectIds),
        datePreset,
        groupBySections,
        showEmptySections,
        groupByDate,
        showCompleted,
      ]);
}
