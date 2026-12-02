import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import '../../../data/sync/sync_providers.dart';
import '../data/task_repository.dart';
import '../domain/task_models.dart';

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
