import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import '../../../data/sync/sync_providers.dart';
import '../data/task_repository.dart';
import '../domain/project_filter_config.dart';
import '../domain/task_models.dart';
export '../domain/mixed_value_model.dart'
    show mixedOverwritePrefsProvider, MixedOverwritePrefsNotifier;
export '../domain/project_filter_config.dart';
export '../domain/task_selection_controller.dart'
    show
        TaskSelectionController,
        TaskSelectionState,
        taskSelectionControllerProvider;

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
  );
});

final areasProvider = StreamProvider<List<Area>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAreas();
});

final projectsProvider = StreamProvider<List<Project>>((ref) {
  return ref.watch(taskRepositoryProvider).watchProjects();
});

final allSectionsProvider = StreamProvider<List<Section>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAllSections();
});

final tagsProvider = StreamProvider<List<Tag>>((ref) {
  return ref.watch(taskRepositoryProvider).watchTags();
});

final allTasksProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAllTasks();
});

final deletedTasksProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskRepositoryProvider).watchDeletedTasks();
});

final allSubtasksProvider = StreamProvider<List<Subtask>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAllSubtasks();
});

final allTaskTagsProvider = StreamProvider<List<TaskTag>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAllTaskTags();
});

final savedFiltersProvider = StreamProvider<List<SavedFilter>>((ref) {
  return ref.watch(taskRepositoryProvider).watchSavedFilters();
});

/// Four presentation modes of the Tasks workspace.
enum TaskViewMode {
  list('Список'),
  kanban('Канбан'),
  calendar('Календарь'),
  table('Таблица');

  final String label;
  const TaskViewMode(this.label);
}

class TaskViewModeNotifier extends Notifier<TaskViewMode> {
  @override
  TaskViewMode build() => ref.read(initialUiPrefsProvider).taskViewMode;

  void setMode(TaskViewMode mode) {
    state = mode;
    ref.read(uiPrefsProvider.notifier).setTaskViewMode(mode);
  }
}

final taskViewModeProvider =
    NotifierProvider<TaskViewModeNotifier, TaskViewMode>(
  TaskViewModeNotifier.new,
);

/// Count of tasks currently matching the Inbox rule (PLAN.md §5.1.1).
final inboxCountProvider = Provider<int>((ref) {
  final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
  return tasks.where(TaskViewPredicates.isInbox).length;
});

enum TaskScopeKind { inbox, upcoming, all, area, project }

@immutable
class TaskListScope {
  final TaskScopeKind kind;
  final String? targetId;

  const TaskListScope._(this.kind, [this.targetId]);

  const TaskListScope.inbox() : this._(TaskScopeKind.inbox);
  const TaskListScope.upcoming() : this._(TaskScopeKind.upcoming);
  const TaskListScope.all() : this._(TaskScopeKind.all);
  const TaskListScope.area(String areaId) : this._(TaskScopeKind.area, areaId);
  const TaskListScope.project(String projectId)
      : this._(TaskScopeKind.project, projectId);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskListScope &&
          kind == other.kind &&
          targetId == other.targetId;

  @override
  int get hashCode => Object.hash(kind, targetId);
}

class TaskListScopeNotifier extends Notifier<TaskListScope> {
  @override
  TaskListScope build() => ref.read(initialUiPrefsProvider).taskListScope;

  void setScope(TaskListScope scope) {
    state = scope;
    ref.read(uiPrefsProvider.notifier).setTaskListScope(scope);
  }
}

final taskListScopeProvider =
    NotifierProvider<TaskListScopeNotifier, TaskListScope>(
  TaskListScopeNotifier.new,
);

class SelectedTaskIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? taskId) {
    state = taskId;
  }
}

final selectedTaskIdProvider =
    NotifierProvider<SelectedTaskIdNotifier, String?>(
  SelectedTaskIdNotifier.new,
);

/// Task currently expanded into the Obsidian-style full-window view on desktop.
final fullWindowTaskIdProvider =
    NotifierProvider<SelectedTaskIdNotifier, String?>(
  SelectedTaskIdNotifier.new,
);

/// Incremented whenever the user navigates into the Tasks module so date-based
/// views (Calendar, Timeline) default back to Today.
class TasksDateResetTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final tasksDateResetTickProvider =
    NotifierProvider<TasksDateResetTickNotifier, int>(
  TasksDateResetTickNotifier.new,
);

/// Synced per-project filters backed by `projects.filter_json` with immediate
/// optimistic local overrides while async writes settle.
class ProjectFiltersNotifier extends Notifier<Map<String, ProjectFilterConfig>> {
  final Map<String, ProjectFilterConfig> _optimistic =
      <String, ProjectFilterConfig>{};
  final Map<String, String?> _lastObservedRemote = <String, String?>{};

  @override
  Map<String, ProjectFilterConfig> build() {
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final next = <String, ProjectFilterConfig>{};
    final activeProjectIds = <String>{};

    for (final p in projects) {
      activeProjectIds.add(p.id);
      final remoteJson = p.filterJson;
      final hadPrevRemote = _lastObservedRemote.containsKey(p.id);
      final prevRemote = _lastObservedRemote[p.id];
      _lastObservedRemote[p.id] = remoteJson;

      final remoteConfig = ProjectFilterConfig.fromJsonString(remoteJson);
      final optimistic = _optimistic[p.id];
      if (optimistic != null) {
        final expectedJson =
            optimistic.hasActiveFilters ? optimistic.toJsonString() : null;
        if (remoteJson == expectedJson ||
            (hadPrevRemote && remoteJson != prevRemote)) {
          _optimistic.remove(p.id);
          if (remoteConfig.hasActiveFilters) {
            next[p.id] = remoteConfig;
          }
        } else {
          if (optimistic.hasActiveFilters) {
            next[p.id] = optimistic;
          }
        }
      } else if (remoteConfig.hasActiveFilters) {
        next[p.id] = remoteConfig;
      }
    }

    // Drop state for deleted projects.
    _optimistic.removeWhere((id, _) => !activeProjectIds.contains(id));
    _lastObservedRemote.removeWhere((id, _) => !activeProjectIds.contains(id));

    return next;
  }

  ProjectFilterConfig getFor(String projectId) =>
      state[projectId] ?? ProjectFilterConfig.empty;

  Future<void> setFor(String projectId, ProjectFilterConfig config) async {
    _optimistic[projectId] = config;
    final next = Map<String, ProjectFilterConfig>.from(state);
    if (!config.hasActiveFilters) {
      next.remove(projectId);
    } else {
      next[projectId] = config;
    }
    state = next;

    try {
      await ref.read(taskRepositoryProvider).setProjectFilter(projectId, config);
    } catch (_) {
      // Revert optimistic override on write failure if it is still current.
      if (_optimistic[projectId] == config) {
        _optimistic.remove(projectId);
        ref.invalidateSelf();
      }
      rethrow;
    }
  }

  Future<void> resetFor(String projectId) =>
      setFor(projectId, ProjectFilterConfig.empty);
}

final projectFiltersProvider =
    NotifierProvider<ProjectFiltersNotifier, Map<String, ProjectFilterConfig>>(
  ProjectFiltersNotifier.new,
);

final projectFilterForProvider =
    Provider.family<ProjectFilterConfig, String>((ref, projectId) {
  return ref.watch(projectFiltersProvider)[projectId] ??
      ProjectFilterConfig.empty;
});

/// Map of taskId -> attached tagId set derived reactively from [allTaskTagsProvider].
final tagIdsByTaskProvider = Provider<Map<String, Set<String>>>((ref) {
  final links = ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[];
  final map = <String, Set<String>>{};
  for (final link in links) {
    map.putIfAbsent(link.taskId, () => <String>{}).add(link.tagId);
  }
  return map;
});

/// Canonical filtered task list for a project scope (§4).
final filteredProjectTasksProvider =
    Provider.family<List<Task>, String>((ref, projectId) {
  final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
  final sections =
      ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
  final projects =
      ref.watch(projectsProvider).asData?.value ?? const <Project>[];
  final tagIdsByTask = ref.watch(tagIdsByTaskProvider);
  final filter = ref.watch(projectFilterForProvider(projectId));
  final autoUrgentDays =
      ref.watch(appSettingsProvider).asData?.value?.autoUrgentDays ?? 2;

  Project? project;
  for (final p in projects) {
    if (p.id == projectId) {
      project = p;
      break;
    }
  }
  final validSectionIds = sections
      .where((s) => s.projectId == projectId)
      .map((s) => s.id)
      .toSet();
  final projectTasks =
      tasks.where((t) => t.projectId == projectId).toList(growable: false);
  return filter.apply(
    projectTasks,
    tagIdsByTask: tagIdsByTask,
    today: LocalDate.today(),
    autoUrgentDays: autoUrgentDays,
    currentMemberId: project?.currentMemberId ?? project?.ownerMemberId,
    validSectionIds: validSectionIds,
  );
});
