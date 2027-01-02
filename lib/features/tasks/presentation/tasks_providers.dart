import 'dart:convert';

import 'package:drift/drift.dart';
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

  /// Stable key for per-scope filter storage.
  String get filterKey => switch (kind) {
        TaskScopeKind.inbox => 'inbox',
        TaskScopeKind.upcoming => 'upcoming',
        TaskScopeKind.all => 'all',
        TaskScopeKind.area => 'area:${targetId ?? ''}',
        TaskScopeKind.project => 'project:${targetId ?? ''}',
      };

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
            optimistic.isDefault ? null : optimistic.toJsonString();
        if (remoteJson == expectedJson ||
            (hadPrevRemote && remoteJson != prevRemote)) {
          _optimistic.remove(p.id);
          if (!remoteConfig.isDefault) {
            next[p.id] = remoteConfig;
          }
        } else {
          if (!optimistic.isDefault) {
            next[p.id] = optimistic;
          }
        }
      } else if (!remoteConfig.isDefault) {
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
    if (config.isDefault) {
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
    showCompleted: filter.hasStatusFamily ? true : filter.showCompleted,
    validSectionIds: validSectionIds,
  );
});

/// Persisted per-scope filters for general scopes (`inbox`, `upcoming`, `all`)
/// backed by `local_prefs`.
class GeneralScopeFiltersNotifier
    extends Notifier<Map<String, ProjectFilterConfig>> {
  static const String _keyPrefix = 'scope_filter:';
  final Set<String> _mutatedInSession = <String>{};

  @override
  Map<String, ProjectFilterConfig> build() {
    _hydrate();
    return const <String, ProjectFilterConfig>{};
  }

  Future<void> _hydrate() async {
    try {
      final db = ref.read(databaseProvider);
      final rows = await (db.select(db.localPrefs)
            ..where((p) => p.key.like('$_keyPrefix%')))
          .get();
      if (!ref.mounted) return;
      final merged = Map<String, ProjectFilterConfig>.from(state);
      var changed = false;
      for (final row in rows) {
        final scopeKey = row.key.substring(_keyPrefix.length);
        if (scopeKey.isEmpty || _mutatedInSession.contains(scopeKey)) continue;
        final cfg = ProjectFilterConfig.fromJsonString(row.valueJson);
        if (!cfg.isDefault) {
          merged[scopeKey] = cfg;
          changed = true;
        }
      }
      if (changed) {
        state = merged;
      }
    } catch (_) {
      // Ignore read errors (e.g. closed test database).
    }
  }

  ProjectFilterConfig getFor(String scopeKey) =>
      state[scopeKey] ?? ProjectFilterConfig.empty;

  Future<void> setFor(String scopeKey, ProjectFilterConfig config) async {
    _mutatedInSession.add(scopeKey);
    final next = Map<String, ProjectFilterConfig>.from(state);
    if (config.isDefault) {
      next.remove(scopeKey);
    } else {
      next[scopeKey] = config;
    }
    state = next;

    final db = ref.read(databaseProvider);
    final storageKey = '$_keyPrefix$scopeKey';
    if (config.isDefault) {
      await (db.delete(db.localPrefs)..where((p) => p.key.equals(storageKey)))
          .go();
    } else {
      await db.into(db.localPrefs).insertOnConflictUpdate(
            LocalPrefsCompanion.insert(
              key: storageKey,
              valueJson: config.toJsonString(),
              updatedAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
    }
  }

  Future<void> resetFor(String scopeKey) =>
      setFor(scopeKey, ProjectFilterConfig.empty);
}

final generalScopeFiltersProvider = NotifierProvider<
    GeneralScopeFiltersNotifier, Map<String, ProjectFilterConfig>>(
  GeneralScopeFiltersNotifier.new,
);

final generalScopeFilterForProvider =
    Provider.family<ProjectFilterConfig, String>((ref, scopeKey) {
  return ref.watch(generalScopeFiltersProvider)[scopeKey] ??
      ProjectFilterConfig.empty;
});

/// Persisted per-area filters & section display preferences backed by `local_prefs`.
class AreaFiltersNotifier extends Notifier<Map<String, ProjectFilterConfig>> {
  static const String _keyPrefix = 'area_filter:';
  final Set<String> _mutatedInSession = <String>{};

  @override
  Map<String, ProjectFilterConfig> build() {
    _hydrate();
    return const <String, ProjectFilterConfig>{};
  }

  Future<void> _hydrate() async {
    try {
      final db = ref.read(databaseProvider);
      final rows = await (db.select(db.localPrefs)
            ..where((p) => p.key.like('$_keyPrefix%')))
          .get();
      if (!ref.mounted) return;
      final merged = Map<String, ProjectFilterConfig>.from(state);
      var changed = false;
      for (final row in rows) {
        final areaId = row.key.substring(_keyPrefix.length);
        if (areaId.isEmpty || _mutatedInSession.contains(areaId)) continue;
        final cfg = ProjectFilterConfig.fromJsonString(row.valueJson);
        if (!cfg.isDefault) {
          merged[areaId] = cfg;
          changed = true;
        }
      }
      if (changed) {
        state = merged;
      }
    } catch (_) {
      // Ignore read errors (e.g. closed test database).
    }
  }

  ProjectFilterConfig getFor(String areaId) =>
      state[areaId] ?? ProjectFilterConfig.empty;

  Future<void> setFor(String areaId, ProjectFilterConfig config) async {
    _mutatedInSession.add(areaId);
    final next = Map<String, ProjectFilterConfig>.from(state);
    if (config.isDefault) {
      next.remove(areaId);
    } else {
      next[areaId] = config;
    }
    state = next;

    final db = ref.read(databaseProvider);
    final storageKey = '$_keyPrefix$areaId';
    if (config.isDefault) {
      await (db.delete(db.localPrefs)..where((p) => p.key.equals(storageKey)))
          .go();
    } else {
      await db.into(db.localPrefs).insertOnConflictUpdate(
            LocalPrefsCompanion.insert(
              key: storageKey,
              valueJson: config.toJsonString(),
              updatedAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
    }
  }

  Future<void> resetFor(String areaId) =>
      setFor(areaId, ProjectFilterConfig.empty);
}

final areaFiltersProvider =
    NotifierProvider<AreaFiltersNotifier, Map<String, ProjectFilterConfig>>(
  AreaFiltersNotifier.new,
);

final areaFilterForProvider =
    Provider.family<ProjectFilterConfig, String>((ref, areaId) {
  return ref.watch(areaFiltersProvider)[areaId] ?? ProjectFilterConfig.empty;
});

/// Persisted collapsed section IDs per scope (`<projectId>` or `area:<areaId>`)
/// backed by `local_prefs`.
class CollapsedSectionsNotifier extends Notifier<Map<String, Set<String>>> {
  static const String _keyPrefix = 'collapsed_sections:';
  final Set<String> _mutatedInSession = <String>{};

  @override
  Map<String, Set<String>> build() {
    _hydrate();
    return const <String, Set<String>>{};
  }

  Future<void> _hydrate() async {
    try {
      final db = ref.read(databaseProvider);
      final rows = await (db.select(db.localPrefs)
            ..where((p) => p.key.like('$_keyPrefix%')))
          .get();
      if (!ref.mounted) return;
      final merged = Map<String, Set<String>>.from(state);
      var changed = false;
      for (final row in rows) {
        final scopeKey = row.key.substring(_keyPrefix.length);
        if (scopeKey.isEmpty || _mutatedInSession.contains(scopeKey)) continue;
        final parsed = _decodeSet(row.valueJson);
        if (parsed.isNotEmpty) {
          merged[scopeKey] = parsed;
          changed = true;
        }
      }
      if (changed) {
        state = merged;
      }
    } catch (_) {
      // Ignore read errors (e.g. closed test database).
    }
  }

  static Set<String> _decodeSet(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return <String>{
          for (final item in decoded)
            if (item is String && item.isNotEmpty) item,
        };
      }
    } catch (_) {
      // Malformed preference payload.
    }
    return const <String>{};
  }

  Set<String> getFor(String scopeKey) => state[scopeKey] ?? const <String>{};

  Future<void> toggle(String scopeKey, String sectionKey) {
    final current = state[scopeKey] ?? const <String>{};
    return setCollapsed(scopeKey, sectionKey, !current.contains(sectionKey));
  }

  Future<void> setCollapsed(
    String scopeKey,
    String sectionKey,
    bool collapsed,
  ) {
    final current = state[scopeKey] ?? const <String>{};
    if (current.contains(sectionKey) == collapsed) {
      return Future<void>.value();
    }
    final nextSet = Set<String>.from(current);
    if (collapsed) {
      nextSet.add(sectionKey);
    } else {
      nextSet.remove(sectionKey);
    }
    return _save(scopeKey, nextSet);
  }

  Future<void> collapseAll(String scopeKey, Iterable<String> sectionKeys) {
    final nextSet = <String>{
      for (final key in sectionKeys)
        if (key.isNotEmpty) key,
    };
    return _save(scopeKey, nextSet);
  }

  Future<void> expandAll(String scopeKey) => _save(scopeKey, const <String>{});

  Future<void> _save(String scopeKey, Set<String> keys) async {
    _mutatedInSession.add(scopeKey);
    final next = Map<String, Set<String>>.from(state);
    if (keys.isEmpty) {
      next.remove(scopeKey);
    } else {
      next[scopeKey] = Set<String>.unmodifiable(keys);
    }
    state = next;

    try {
      final db = ref.read(databaseProvider);
      final storageKey = '$_keyPrefix$scopeKey';
      if (keys.isEmpty) {
        await (db.delete(db.localPrefs)..where((p) => p.key.equals(storageKey)))
            .go();
      } else {
        final sorted = keys.toList()..sort();
        await db.into(db.localPrefs).insertOnConflictUpdate(
              LocalPrefsCompanion.insert(
                key: storageKey,
                valueJson: jsonEncode(sorted),
                updatedAt: DateTime.now().millisecondsSinceEpoch,
              ),
            );
      }
    } catch (_) {
      // Ignore write errors (e.g. closed test database).
    }
  }
}

final collapsedSectionsProvider =
    NotifierProvider<CollapsedSectionsNotifier, Map<String, Set<String>>>(
  CollapsedSectionsNotifier.new,
);

final collapsedSectionsForProvider =
    Provider.family<Set<String>, String>((ref, scopeKey) {
  return ref.watch(collapsedSectionsProvider)[scopeKey] ?? const <String>{};
});

/// Combined ordered sections for an area: nested projects (virtual sections,
/// shown by default) followed by user-defined custom area sections.
final areaSectionsProvider =
    Provider.family<List<Section>, String>((ref, areaId) {
  final projects =
      ref.watch(projectsProvider).asData?.value ?? const <Project>[];
  final sections =
      ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
  final areaScopeKey = AreaSectionHelper.scopeKeyForArea(areaId);

  final nestedProjects = projects
      .where((p) => p.areaId == areaId && p.deletedAt == null)
      .toList()
    ..sort((a, b) {
      final cmp = a.sortOrder.compareTo(b.sortOrder);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

  final customSections = sections
      .where((s) => s.projectId == areaScopeKey && s.deletedAt == null)
      .toList()
    ..sort((a, b) {
      final cmp = a.sortOrder.compareTo(b.sortOrder);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

  return <Section>[
    for (final p in nestedProjects)
      Section(
        id: AreaSectionHelper.projectSectionId(p.id),
        projectId: areaScopeKey,
        name: p.name,
        sortOrder: p.sortOrder,
        createdAt: p.createdAt,
        deletedAt: null,
      ),
    ...customSections,
  ];
});

/// Canonical filtered task list for an area scope (including nested projects).
final filteredAreaTasksProvider =
    Provider.family<List<Task>, String>((ref, areaId) {
  final tasks = ref.watch(allTasksProvider).asData?.value ?? const <Task>[];
  final projects =
      ref.watch(projectsProvider).asData?.value ?? const <Project>[];
  final sections =
      ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
  final tagIdsByTask = ref.watch(tagIdsByTaskProvider);
  final filter = ref.watch(areaFilterForProvider(areaId));
  final autoUrgentDays =
      ref.watch(appSettingsProvider).asData?.value?.autoUrgentDays ?? 2;

  final nestedProjectIds = projects
      .where((p) => p.areaId == areaId && p.deletedAt == null)
      .map((p) => p.id)
      .toSet();
  final areaScopeKey = AreaSectionHelper.scopeKeyForArea(areaId);
  final customSectionIds = sections
      .where((s) => s.projectId == areaScopeKey && s.deletedAt == null)
      .map((s) => s.id)
      .toSet();

  final areaTasks = tasks
      .where(
        (t) =>
            t.areaId == areaId ||
            (t.projectId != null && nestedProjectIds.contains(t.projectId)),
      )
      .toList(growable: false);

  final effectiveShowCompleted =
      filter.hasStatusFamily ? true : filter.showCompleted;

  return filter.apply(
    areaTasks,
    tagIdsByTask: tagIdsByTask,
    today: LocalDate.today(),
    autoUrgentDays: autoUrgentDays,
    showCompleted: effectiveShowCompleted,
    sectionIdResolver: (t) => AreaSectionHelper.resolveTaskSectionId(
      t,
      validProjectIds: nestedProjectIds,
      validCustomSectionIds: customSectionIds,
    ),
  );
});
