import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../data/sync/webdav_client.dart';
import '../../features/goals/domain/goal_models.dart';
import '../../features/goals/presentation/goals_providers.dart';
import '../../features/habits/presentation/habits_providers.dart';
import '../../features/health/presentation/health_providers.dart';
import '../../features/tasks/domain/task_filter_config.dart';
import '../../features/tasks/presentation/tasks_providers.dart';

/// Persisted local UI state (active views, filters, tabs/scopes order, theme prefs).
@immutable
class UiPrefsState {
  /// Navigation branch mapping version.
  /// v1: 0 Today, 1 Tasks, 2 Habits, 3 Settings, 4 Goals, 5 Health, 6 Archive.
  /// v2: 0 Today, 1 Tasks, 2 Habits, 3 Settings, 4 Goals, 5 Archive.
  static const int currentNavSchemaVersion = 2;

  static const double defaultInspectorPanelWidth = AppSpacing.detailPanelWidth;
  static const double minInspectorPanelWidth = 320.0;
  static const double maxInspectorPanelWidth = 760.0;

  final int navSchemaVersion;
  final int lastBranchIndex;
  final bool sidebarCollapsed;
  final double inspectorPanelWidth;
  final TaskViewMode taskViewMode;
  final TaskListScope taskListScope;
  final bool showCompletedTasks;
  final TaskFilterConfig tableFilterConfig;
  final String? activeSavedFilterId;
  final bool tableFiltersExpanded;
  final String kanbanGrouping; // 'byStatus' | 'bySection'
  final String calendarSpan; // 'month' | 'week'
  final bool calendarShowUnscheduled;
  final String timelineScale; // '24h' | '3d' | '2w' | 'month' | 'quarter'
  final String timelineGroupBy; // 'none' | 'project' | 'status'
  final double timelineZoom;
  final List<String> collapsedAreaIds;
  final HabitScreenMode habitScreenMode;
  final String habitGroupBy; // 'timeOfDay' | 'area'
  final String? selectedHabitAreaFilter;
  final GoalScreenMode goalScreenMode;
  final String? selectedGoalAreaFilter;
  final GoalHorizon? selectedGoalHorizonFilter;
  final bool showClosedGoals;
  @Deprecated('Health module removed from UI; retained for health_providers.dart.')
  final HealthScreenMode healthScreenMode;
  final List<TaskViewMode> viewModeOrder;
  final List<String> globalScopeOrder;
  final bool webDavEnabled;
  final String webDavUrl;
  final String webDavUsername;
  final String webDavPassword;
  final String themeMode;
  final String fontFamily;
  final double fontSizeScale;
  final double uiScale;
  final bool autoUpdateEnabled;
  final String githubUpdateRepo;
  final String? skippedUpdateVersion;

  AppThemePreset get themePreset => AppThemePreset.fromToken(themeMode);
  bool get isLightTheme => themePreset.brightness == Brightness.light;

  const UiPrefsState({
    this.navSchemaVersion = currentNavSchemaVersion,
    this.lastBranchIndex = 0,
    this.sidebarCollapsed = false,
    this.inspectorPanelWidth = defaultInspectorPanelWidth,
    this.taskViewMode = TaskViewMode.list,
    this.taskListScope = const TaskListScope.inbox(),
    this.showCompletedTasks = false,
    this.tableFilterConfig = const TaskFilterConfig(),
    this.activeSavedFilterId,
    this.tableFiltersExpanded = false,
    this.kanbanGrouping = 'byStatus',
    this.calendarSpan = 'month',
    this.calendarShowUnscheduled = true,
    this.timelineScale = '2w',
    this.timelineGroupBy = 'none',
    this.timelineZoom = 1.0,
    this.collapsedAreaIds = const <String>[],
    this.habitScreenMode = HabitScreenMode.tracker,
    this.habitGroupBy = 'timeOfDay',
    this.selectedHabitAreaFilter,
    this.goalScreenMode = GoalScreenMode.goals,
    this.selectedGoalAreaFilter,
    this.selectedGoalHorizonFilter,
    this.showClosedGoals = false,
    this.healthScreenMode = HealthScreenMode.log,
    this.viewModeOrder = TaskViewMode.values,
    this.globalScopeOrder = defaultScopeOrder,
    this.webDavEnabled = false,
    this.webDavUrl = WebDavDefaults.url,
    this.webDavUsername = WebDavDefaults.username,
    this.webDavPassword = WebDavDefaults.password,
    this.themeMode = 'dark',
    this.fontFamily = 'GoogleSans',
    this.fontSizeScale = 1.0,
    this.uiScale = 1.0,
    this.autoUpdateEnabled = true,
    this.githubUpdateRepo = const String.fromEnvironment(
      'GITHUB_REPO',
      defaultValue: 'JustMelvv/organizer',
    ),
    this.skippedUpdateVersion,
  });

  static const List<String> defaultScopeOrder = <String>[
    'upcoming',
    'inbox',
    'all',
  ];

  static String scopeKey(TaskScopeKind kind, [String? targetId]) {
    return switch (kind) {
      TaskScopeKind.inbox => 'inbox',
      TaskScopeKind.upcoming => 'upcoming',
      TaskScopeKind.all => 'all',
      TaskScopeKind.area => 'area:${targetId ?? ''}',
      TaskScopeKind.project => 'project:${targetId ?? ''}',
    };
  }

  static TaskListScope? parseScopeKey(String key) {
    if (key == 'inbox' || key == 'backlog') return const TaskListScope.inbox();
    if (key == 'upcoming') return const TaskListScope.upcoming();
    if (key == 'all') return const TaskListScope.all();
    if (key.startsWith('area:')) {
      final id = key.substring(5);
      if (id.isNotEmpty) return TaskListScope.area(id);
    }
    if (key.startsWith('project:')) {
      final id = key.substring(8);
      if (id.isNotEmpty) return TaskListScope.project(id);
    }
    return null;
  }

  /// View modes in user-defined global order, guaranteeing all modes are present.
  List<TaskViewMode> get resolvedViewModeOrder {
    final result = <TaskViewMode>[];
    for (final m in viewModeOrder) {
      if (!result.contains(m)) result.add(m);
    }
    for (final m in TaskViewMode.values) {
      if (!result.contains(m)) result.add(m);
    }
    return result;
  }

  /// Global scope keys merged with currently existing areas and projects.
  List<String> resolvedScopeKeys({
    required Iterable<String> areaIds,
    required Iterable<String> projectIds,
  }) {
    final existing = <String>[
      ...defaultScopeOrder,
      for (final id in areaIds) 'area:$id',
      for (final id in projectIds) 'project:$id',
    ];
    final existingSet = existing.toSet();
    final result = <String>[];
    for (final k in globalScopeOrder) {
      if (existingSet.contains(k) && !result.contains(k)) {
        result.add(k);
      }
    }
    for (final k in existing) {
      if (!result.contains(k)) {
        result.add(k);
      }
    }
    return result;
  }

  String get initialRoutePath => switch (lastBranchIndex) {
        0 => '/today',
        1 => '/tasks',
        2 => '/habits',
        3 => '/settings',
        4 => '/goals',
        5 => '/archive',
        _ => '/today',
      };

  UiPrefsState copyWith({
    int? navSchemaVersion,
    int? lastBranchIndex,
    bool? sidebarCollapsed,
    double? inspectorPanelWidth,
    TaskViewMode? taskViewMode,
    TaskListScope? taskListScope,
    bool? showCompletedTasks,
    TaskFilterConfig? tableFilterConfig,
    String? activeSavedFilterId,
    bool clearActiveSavedFilterId = false,
    bool? tableFiltersExpanded,
    String? kanbanGrouping,
    String? calendarSpan,
    bool? calendarShowUnscheduled,
    String? timelineScale,
    String? timelineGroupBy,
    double? timelineZoom,
    List<String>? collapsedAreaIds,
    HabitScreenMode? habitScreenMode,
    String? habitGroupBy,
    String? selectedHabitAreaFilter,
    bool clearHabitAreaFilter = false,
    GoalScreenMode? goalScreenMode,
    String? selectedGoalAreaFilter,
    bool clearGoalAreaFilter = false,
    GoalHorizon? selectedGoalHorizonFilter,
    bool clearGoalHorizonFilter = false,
    bool? showClosedGoals,
    HealthScreenMode? healthScreenMode,
    List<TaskViewMode>? viewModeOrder,
    List<String>? globalScopeOrder,
    bool? webDavEnabled,
    String? webDavUrl,
    String? webDavUsername,
    String? webDavPassword,
    String? themeMode,
    String? fontFamily,
    double? fontSizeScale,
    double? uiScale,
    bool? autoUpdateEnabled,
    String? githubUpdateRepo,
    String? skippedUpdateVersion,
    bool clearSkippedUpdateVersion = false,
  }) {
    return UiPrefsState(
      navSchemaVersion: navSchemaVersion ?? this.navSchemaVersion,
      lastBranchIndex: lastBranchIndex ?? this.lastBranchIndex,
      sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
      inspectorPanelWidth: inspectorPanelWidth ?? this.inspectorPanelWidth,
      taskViewMode: taskViewMode ?? this.taskViewMode,
      taskListScope: taskListScope ?? this.taskListScope,
      showCompletedTasks: showCompletedTasks ?? this.showCompletedTasks,
      tableFilterConfig: tableFilterConfig ?? this.tableFilterConfig,
      activeSavedFilterId: clearActiveSavedFilterId
          ? null
          : (activeSavedFilterId ?? this.activeSavedFilterId),
      tableFiltersExpanded: tableFiltersExpanded ?? this.tableFiltersExpanded,
      kanbanGrouping: kanbanGrouping ?? this.kanbanGrouping,
      calendarSpan: calendarSpan ?? this.calendarSpan,
      calendarShowUnscheduled:
          calendarShowUnscheduled ?? this.calendarShowUnscheduled,
      timelineScale: timelineScale ?? this.timelineScale,
      timelineGroupBy: timelineGroupBy ?? this.timelineGroupBy,
      timelineZoom: timelineZoom ?? this.timelineZoom,
      collapsedAreaIds: collapsedAreaIds ?? this.collapsedAreaIds,
      habitScreenMode: habitScreenMode ?? this.habitScreenMode,
      habitGroupBy: habitGroupBy ?? this.habitGroupBy,
      selectedHabitAreaFilter: clearHabitAreaFilter
          ? null
          : (selectedHabitAreaFilter ?? this.selectedHabitAreaFilter),
      goalScreenMode: goalScreenMode ?? this.goalScreenMode,
      selectedGoalAreaFilter: clearGoalAreaFilter
          ? null
          : (selectedGoalAreaFilter ?? this.selectedGoalAreaFilter),
      selectedGoalHorizonFilter: clearGoalHorizonFilter
          ? null
          : (selectedGoalHorizonFilter ?? this.selectedGoalHorizonFilter),
      showClosedGoals: showClosedGoals ?? this.showClosedGoals,
      healthScreenMode: healthScreenMode ?? this.healthScreenMode,
      viewModeOrder: viewModeOrder ?? this.viewModeOrder,
      globalScopeOrder: globalScopeOrder ?? this.globalScopeOrder,
      webDavEnabled: webDavEnabled ?? this.webDavEnabled,
      webDavUrl: webDavUrl ?? this.webDavUrl,
      webDavUsername: webDavUsername ?? this.webDavUsername,
      webDavPassword: webDavPassword ?? this.webDavPassword,
      themeMode: themeMode ?? this.themeMode,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
      uiScale: uiScale ?? this.uiScale,
      autoUpdateEnabled: autoUpdateEnabled ?? this.autoUpdateEnabled,
      githubUpdateRepo: githubUpdateRepo ?? this.githubUpdateRepo,
      skippedUpdateVersion: clearSkippedUpdateVersion
          ? null
          : (skippedUpdateVersion ?? this.skippedUpdateVersion),
    );
  }

  WebDavConfig get webDavConfig => WebDavConfig(
        baseUrl: webDavUrl,
        username: webDavUsername,
        password: webDavPassword,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'navSchemaVersion': navSchemaVersion,
        'lastBranchIndex': lastBranchIndex,
        'sidebarCollapsed': sidebarCollapsed,
        'inspectorPanelWidth': inspectorPanelWidth,
        'taskViewMode': taskViewMode.name,
        'taskScopeKey': scopeKey(taskListScope.kind, taskListScope.targetId),
        'showCompletedTasks': showCompletedTasks,
        'tableFilterConfig': tableFilterConfig.toJson(),
        'activeSavedFilterId': activeSavedFilterId,
        'tableFiltersExpanded': tableFiltersExpanded,
        'kanbanGrouping': kanbanGrouping,
        'calendarSpan': calendarSpan,
        'calendarShowUnscheduled': calendarShowUnscheduled,
        'timelineScale': timelineScale,
        'timelineGroupBy': timelineGroupBy,
        'timelineZoom': timelineZoom,
        'collapsedAreaIds': collapsedAreaIds,
        'habitScreenMode': habitScreenMode.name,
        'habitGroupBy': habitGroupBy,
        'selectedHabitAreaFilter': selectedHabitAreaFilter,
        'goalScreenMode': goalScreenMode.name,
        'selectedGoalAreaFilter': selectedGoalAreaFilter,
        'selectedGoalHorizonFilter': selectedGoalHorizonFilter?.value,
        'showClosedGoals': showClosedGoals,
        'healthScreenMode': healthScreenMode.name,
        'viewModeOrder': <String>[for (final m in viewModeOrder) m.name],
        'globalScopeOrder': globalScopeOrder,
        'webDavEnabled': webDavEnabled,
        'webDavUrl': webDavUrl,
        'webDavUsername': webDavUsername,
        'webDavPassword': webDavPassword,
        'themeMode': themeMode,
        'fontFamily': fontFamily,
        'fontSizeScale': fontSizeScale,
        'uiScale': uiScale,
        'autoUpdateEnabled': autoUpdateEnabled,
        'githubUpdateRepo': githubUpdateRepo,
        'skippedUpdateVersion': skippedUpdateVersion,
      };

  static UiPrefsState fromJson(Map<String, dynamic> map) {
    TaskViewMode? parseViewMode(String? name) {
      if (name == 'matrix' || name == 'timeline') return TaskViewMode.calendar;
      for (final m in TaskViewMode.values) {
        if (m.name == name) return m;
      }
      return null;
    }

    HabitScreenMode parseHabitMode(String? name) {
      for (final m in HabitScreenMode.values) {
        if (m.name == name) return m;
      }
      return HabitScreenMode.tracker;
    }

    GoalScreenMode parseGoalMode(String? name) {
      for (final m in GoalScreenMode.values) {
        if (m.name == name) return m;
      }
      return GoalScreenMode.goals;
    }

    HealthScreenMode parseHealthMode(String? name) {
      for (final m in HealthScreenMode.values) {
        if (m.name == name) return m;
      }
      return HealthScreenMode.log;
    }

    GoalHorizon? parseHorizon(String? raw) {
      if (raw == null || raw.isEmpty) return null;
      for (final h in GoalHorizon.values) {
        if (h.value == raw) return h;
      }
      return null;
    }

    final rawOrder = map['viewModeOrder'];
    final viewOrder = <TaskViewMode>[];
    if (rawOrder is List) {
      for (final item in rawOrder) {
        if (item is String) {
          final parsed = parseViewMode(item);
          if (parsed != null && !viewOrder.contains(parsed)) {
            viewOrder.add(parsed);
          }
        }
      }
    }
    for (final m in TaskViewMode.values) {
      if (!viewOrder.contains(m)) viewOrder.add(m);
    }

    final rawScopeOrder = map['globalScopeOrder'];
    final scopeOrder = <String>[];
    if (rawScopeOrder is List) {
      for (final item in rawScopeOrder) {
        if (item is String &&
            item.isNotEmpty &&
            item != 'backlog' &&
            !scopeOrder.contains(item)) {
          scopeOrder.add(item);
        }
      }
    }
    for (final d in defaultScopeOrder) {
      if (!scopeOrder.contains(d)) scopeOrder.add(d);
    }

    TaskFilterConfig tableCfg = const TaskFilterConfig();
    final rawTable = map['tableFilterConfig'];
    if (rawTable is Map<String, dynamic>) {
      tableCfg = TaskFilterConfig.fromJsonString(jsonEncode(rawTable));
    }

    final rawNavVersion = map['navSchemaVersion'];
    final navVersion = rawNavVersion is num ? rawNavVersion.toInt() : 1;
    final branchRaw = map['lastBranchIndex'];
    final int rawBranch = branchRaw is num ? branchRaw.toInt() : 0;
    final int branch;
    if (navVersion < currentNavSchemaVersion) {
      // Migrate v1 branch indices: old 5 (Health) -> 0 (Today), old 6 (Archive) -> 5 (Archive).
      branch = switch (rawBranch) {
        5 => 0,
        6 => 5,
        _ => rawBranch.clamp(0, 4),
      };
    } else {
      branch = rawBranch.clamp(0, 5);
    }

    final rawInspectorWidth = map['inspectorPanelWidth'];
    final double inspectorWidth =
        (rawInspectorWidth is num && rawInspectorWidth.isFinite)
            ? rawInspectorWidth
                .toDouble()
                .clamp(minInspectorPanelWidth, maxInspectorPanelWidth)
                .toDouble()
            : defaultInspectorPanelWidth;

    return UiPrefsState(
      navSchemaVersion: currentNavSchemaVersion,
      lastBranchIndex: branch,
      sidebarCollapsed: (map['sidebarCollapsed'] as bool?) ?? false,
      inspectorPanelWidth: inspectorWidth,
      taskViewMode:
          parseViewMode(map['taskViewMode'] as String?) ?? TaskViewMode.list,
      taskListScope: parseScopeKey((map['taskScopeKey'] as String?) ?? '') ??
          const TaskListScope.inbox(),
      showCompletedTasks: (map['showCompletedTasks'] as bool?) ?? false,
      tableFilterConfig: tableCfg,
      activeSavedFilterId: map['activeSavedFilterId'] as String?,
      tableFiltersExpanded: (map['tableFiltersExpanded'] as bool?) ?? false,
      kanbanGrouping: (map['kanbanGrouping'] as String?) == 'bySection'
          ? 'bySection'
          : 'byStatus',
      calendarSpan: switch (map['calendarSpan'] as String?) {
        'week' => 'week',
        'day' => 'day',
        _ => 'month',
      },
      calendarShowUnscheduled:
          (map['calendarShowUnscheduled'] as bool?) ?? true,
      timelineScale: switch (map['timelineScale'] as String?) {
        '24h' => '24h',
        '3d' => '3d',
        'month' => 'month',
        'quarter' => 'quarter',
        _ => '2w',
      },
      timelineGroupBy: switch (map['timelineGroupBy'] as String?) {
        'project' => 'project',
        'status' => 'status',
        _ => 'none',
      },
      timelineZoom: ((map['timelineZoom'] as num?)?.toDouble() ?? 1.0)
          .clamp(0.4, 2.5),
      collapsedAreaIds: List<String>.unmodifiable(<String>[
        if (map['collapsedAreaIds'] is List)
          for (final item in map['collapsedAreaIds'] as List)
            if (item is String && item.isNotEmpty) item,
      ]),
      habitScreenMode: parseHabitMode(map['habitScreenMode'] as String?),
      habitGroupBy: (map['habitGroupBy'] as String?) == 'area'
          ? 'area'
          : 'timeOfDay',
      selectedHabitAreaFilter: map['selectedHabitAreaFilter'] as String?,
      goalScreenMode: parseGoalMode(map['goalScreenMode'] as String?),
      selectedGoalAreaFilter: map['selectedGoalAreaFilter'] as String?,
      selectedGoalHorizonFilter:
          parseHorizon(map['selectedGoalHorizonFilter'] as String?),
      showClosedGoals: (map['showClosedGoals'] as bool?) ?? false,
      healthScreenMode: parseHealthMode(map['healthScreenMode'] as String?),
      viewModeOrder: List<TaskViewMode>.unmodifiable(viewOrder),
      globalScopeOrder: List<String>.unmodifiable(scopeOrder),
      webDavEnabled: (map['webDavEnabled'] as bool?) ?? false,
      webDavUrl: (map['webDavUrl'] as String?) ?? WebDavDefaults.url,
      webDavUsername:
          (map['webDavUsername'] as String?) ?? WebDavDefaults.username,
      webDavPassword:
          (map['webDavPassword'] as String?) ?? WebDavDefaults.password,
      themeMode: AppThemePreset.fromToken(map['themeMode'] as String?).token,
      fontFamily: ((map['fontFamily'] as String?)?.trim().isNotEmpty ?? false)
          ? (map['fontFamily'] as String).trim()
          : 'GoogleSans',
      fontSizeScale: ((map['fontSizeScale'] as num?)?.toDouble() ?? 1.0)
          .clamp(0.85, 1.30),
      uiScale:
          ((map['uiScale'] as num?)?.toDouble() ?? 1.0).clamp(0.85, 1.25),
      autoUpdateEnabled: (map['autoUpdateEnabled'] as bool?) ?? true,
      githubUpdateRepo: ((map['githubUpdateRepo'] as String?)?.trim().isNotEmpty ??
              false)
          ? (map['githubUpdateRepo'] as String).trim()
          : const String.fromEnvironment(
              'GITHUB_REPO',
              defaultValue: 'JustMelvv/organizer',
            ),
      skippedUpdateVersion: map['skippedUpdateVersion'] as String?,
    );
  }
}

/// Loads/saves [UiPrefsState] to `<appSupportDir>/organizer_ui_prefs.json`.
abstract final class UiPrefsStorage {
  static bool get _isTestEnv =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static Future<File?> _resolveFile() async {
    if (_isTestEnv) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      return File(p.join(dir.path, 'organizer_ui_prefs.json'));
    } catch (_) {
      return null;
    }
  }

  static Future<UiPrefsState> load() async {
    try {
      final file = await _resolveFile();
      if (file == null || !await file.exists()) {
        return const UiPrefsState();
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UiPrefsState.fromJson(decoded);
      }
    } catch (_) {}
    return const UiPrefsState();
  }

  static Future<void> save(UiPrefsState state) async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(state.toJson()), flush: true);
    } catch (_) {}
  }
}

final initialUiPrefsProvider = Provider<UiPrefsState>((ref) {
  return const UiPrefsState();
});

class UiPrefsNotifier extends Notifier<UiPrefsState> {
  @override
  UiPrefsState build() => ref.read(initialUiPrefsProvider);

  void _commit(UiPrefsState next) {
    state = next;
    unawaited(UiPrefsStorage.save(next));
  }

  void setLastBranchIndex(int index) {
    final safeIndex = index.clamp(0, 5);
    if (state.lastBranchIndex == safeIndex &&
        state.navSchemaVersion == UiPrefsState.currentNavSchemaVersion) {
      return;
    }
    _commit(
      state.copyWith(
        navSchemaVersion: UiPrefsState.currentNavSchemaVersion,
        lastBranchIndex: safeIndex,
      ),
    );
  }

  void setSidebarCollapsed(bool collapsed) {
    if (state.sidebarCollapsed == collapsed) return;
    _commit(state.copyWith(sidebarCollapsed: collapsed));
  }

  void setInspectorPanelWidth(double width) {
    if (!width.isFinite) return;
    final clamped = width
        .clamp(
          UiPrefsState.minInspectorPanelWidth,
          UiPrefsState.maxInspectorPanelWidth,
        )
        .roundToDouble();
    if ((state.inspectorPanelWidth - clamped).abs() < 0.5) return;
    _commit(state.copyWith(inspectorPanelWidth: clamped));
  }

  void setTaskViewMode(TaskViewMode mode) {
    if (state.taskViewMode == mode) return;
    _commit(state.copyWith(taskViewMode: mode));
  }

  void setTaskListScope(TaskListScope scope) {
    if (state.taskListScope == scope) return;
    _commit(state.copyWith(taskListScope: scope));
  }

  void setShowCompletedTasks(bool show) {
    if (state.showCompletedTasks == show) return;
    _commit(state.copyWith(showCompletedTasks: show));
  }

  void setTableFilterState({
    required TaskFilterConfig config,
    String? activeSavedFilterId,
    bool? filtersExpanded,
  }) {
    _commit(
      state.copyWith(
        tableFilterConfig: config,
        activeSavedFilterId: activeSavedFilterId,
        clearActiveSavedFilterId: activeSavedFilterId == null,
        tableFiltersExpanded: filtersExpanded,
      ),
    );
  }

  void setKanbanGrouping(String grouping) {
    if (state.kanbanGrouping == grouping) return;
    _commit(state.copyWith(kanbanGrouping: grouping));
  }

  void setCalendarPrefs({
    String? span,
    bool? showUnscheduled,
  }) {
    _commit(
      state.copyWith(
        calendarSpan: span,
        calendarShowUnscheduled: showUnscheduled,
      ),
    );
  }

  void setTimelinePrefs({
    String? scale,
    String? groupBy,
    double? zoom,
  }) {
    _commit(
      state.copyWith(
        timelineScale: scale,
        timelineGroupBy: groupBy,
        timelineZoom: zoom?.clamp(0.4, 2.5),
      ),
    );
  }

  void toggleAreaCollapsed(String areaId) {
    final list = List<String>.from(state.collapsedAreaIds);
    if (!list.remove(areaId)) {
      list.add(areaId);
    }
    _commit(state.copyWith(collapsedAreaIds: List<String>.unmodifiable(list)));
  }

  void setAreaCollapsed(String areaId, bool collapsed) {
    final has = state.collapsedAreaIds.contains(areaId);
    if (has == collapsed) return;
    final list = List<String>.from(state.collapsedAreaIds);
    if (collapsed) {
      list.add(areaId);
    } else {
      list.remove(areaId);
    }
    _commit(state.copyWith(collapsedAreaIds: List<String>.unmodifiable(list)));
  }

  void setHabitMode(HabitScreenMode mode) {
    if (state.habitScreenMode == mode) return;
    _commit(state.copyWith(habitScreenMode: mode));
  }

  void setHabitGroupBy(String groupBy) {
    final normalized = groupBy == 'area' ? 'area' : 'timeOfDay';
    if (state.habitGroupBy == normalized) return;
    _commit(state.copyWith(habitGroupBy: normalized));
  }

  void setHabitAreaFilter(String? areaId) {
    _commit(
      state.copyWith(
        selectedHabitAreaFilter: areaId,
        clearHabitAreaFilter: areaId == null,
      ),
    );
  }

  void setGoalMode(GoalScreenMode mode) {
    if (state.goalScreenMode == mode) return;
    _commit(state.copyWith(goalScreenMode: mode));
  }

  void setGoalAreaFilter(String? areaId) {
    _commit(
      state.copyWith(
        selectedGoalAreaFilter: areaId,
        clearGoalAreaFilter: areaId == null,
      ),
    );
  }

  void setGoalHorizonFilter(GoalHorizon? horizon) {
    _commit(
      state.copyWith(
        selectedGoalHorizonFilter: horizon,
        clearGoalHorizonFilter: horizon == null,
      ),
    );
  }

  void setShowClosedGoals(bool show) {
    if (state.showClosedGoals == show) return;
    _commit(state.copyWith(showClosedGoals: show));
  }

  @Deprecated('Health module removed from UI; retained for health_providers.dart.')
  void setHealthMode(HealthScreenMode mode) {
    if (state.healthScreenMode == mode) return;
    _commit(state.copyWith(healthScreenMode: mode));
  }

  void reorderViewModes(TaskViewMode dragged, TaskViewMode target) {
    if (dragged == target) return;
    final list = List<TaskViewMode>.from(state.viewModeOrder);
    final oldIdx = list.indexOf(dragged);
    final newIdx = list.indexOf(target);
    if (oldIdx < 0 || newIdx < 0) return;
    list.removeAt(oldIdx);
    list.insert(newIdx, dragged);
    _commit(state.copyWith(viewModeOrder: List<TaskViewMode>.unmodifiable(list)));
  }

  void reorderGlobalScope(
    String draggedKey,
    String targetKey,
    List<String> allVisibleKeys,
  ) {
    if (draggedKey == targetKey) return;
    final list = List<String>.from(state.globalScopeOrder);
    for (final k in allVisibleKeys) {
      if (!list.contains(k)) list.add(k);
    }
    final oldIdx = list.indexOf(draggedKey);
    final newIdx = list.indexOf(targetKey);
    if (oldIdx < 0 || newIdx < 0) return;
    list.removeAt(oldIdx);
    list.insert(newIdx, draggedKey);
    _commit(state.copyWith(globalScopeOrder: List<String>.unmodifiable(list)));
  }

  void removeScopeKey(String key) {
    if (!state.globalScopeOrder.contains(key)) return;
    final list = state.globalScopeOrder.where((k) => k != key).toList();
    _commit(state.copyWith(globalScopeOrder: List<String>.unmodifiable(list)));
  }

  void setWebDavConfig({
    bool? enabled,
    String? url,
    String? username,
    String? password,
  }) {
    _commit(
      state.copyWith(
        webDavEnabled: enabled,
        webDavUrl: url,
        webDavUsername: username,
        webDavPassword: password,
      ),
    );
  }

  void setThemeMode(String mode) {
    final normalized = AppThemePreset.fromToken(mode).token;
    if (state.themeMode == normalized) return;
    _commit(state.copyWith(themeMode: normalized));
  }

  void setFontFamily(String family) {
    final normalized = family.trim().isEmpty ? 'GoogleSans' : family.trim();
    if (state.fontFamily == normalized) return;
    _commit(state.copyWith(fontFamily: normalized));
  }

  void setFontSizeScale(double scale) {
    final clamped = (scale.clamp(0.85, 1.30) * 100).round() / 100.0;
    if ((state.fontSizeScale - clamped).abs() < 0.001) return;
    _commit(state.copyWith(fontSizeScale: clamped));
  }

  void setUiScale(double scale) {
    final clamped = (scale.clamp(0.85, 1.25) * 100).round() / 100.0;
    if ((state.uiScale - clamped).abs() < 0.001) return;
    _commit(state.copyWith(uiScale: clamped));
  }

  void setUpdatePrefs({
    bool? autoUpdateEnabled,
    String? githubUpdateRepo,
    String? skippedUpdateVersion,
    bool clearSkippedUpdateVersion = false,
  }) {
    _commit(
      state.copyWith(
        autoUpdateEnabled: autoUpdateEnabled,
        githubUpdateRepo: githubUpdateRepo,
        skippedUpdateVersion: skippedUpdateVersion,
        clearSkippedUpdateVersion: clearSkippedUpdateVersion,
      ),
    );
  }

  void resetAll() {
    _commit(const UiPrefsState());
  }
}

final uiPrefsProvider = NotifierProvider<UiPrefsNotifier, UiPrefsState>(
  UiPrefsNotifier.new,
);
