import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/db/app_database.dart';

/// Persisted per-project notification preferences stored in `local_prefs`.
///
/// Stored locally per device (zero DB schema migration, never synced over
/// Multiwork so each participant controls their own notification noise).
@immutable
class ProjectNotificationSettings {
  /// Master switch for all notifications in this project.
  final bool enabled;

  /// Notify when a new task is created in the project.
  final bool onTaskCreated;

  /// Notify when the current user is assigned as the task assignee.
  final bool onTaskAssignedToMe;

  /// Notify when a task created by or assigned to the current user is completed.
  final bool onMyTaskCompleted;

  /// Notify when any task in the project is completed.
  final bool onAnyTaskCompleted;

  /// Notify when a task is updated (title, description, date, priority, section).
  final bool onTaskUpdated;

  /// Notify when a task is deleted.
  final bool onTaskDeleted;

  /// Notify when project members join, leave, or change permissions.
  final bool onMemberChanged;

  /// Suppress notifications for actions authored by the current user.
  final bool onlyFromOthers;

  const ProjectNotificationSettings({
    this.enabled = true,
    this.onTaskCreated = true,
    this.onTaskAssignedToMe = true,
    this.onMyTaskCompleted = true,
    this.onAnyTaskCompleted = false,
    this.onTaskUpdated = false,
    this.onTaskDeleted = true,
    this.onMemberChanged = true,
    this.onlyFromOthers = true,
  });

  static const ProjectNotificationSettings defaults =
      ProjectNotificationSettings();

  /// Number of enabled granular event toggles (excluding master & self-filter).
  int get enabledEventCount =>
      (onTaskCreated ? 1 : 0) +
      (onTaskAssignedToMe ? 1 : 0) +
      (onMyTaskCompleted ? 1 : 0) +
      (onAnyTaskCompleted ? 1 : 0) +
      (onTaskUpdated ? 1 : 0) +
      (onTaskDeleted ? 1 : 0) +
      (onMemberChanged ? 1 : 0);

  String summaryRu() {
    if (!enabled) return 'Отключены';
    final count = enabledEventCount;
    if (count == 0) return 'Все события выключены';
    return 'Включены · $count из 7';
  }

  ProjectNotificationSettings copyWith({
    bool? enabled,
    bool? onTaskCreated,
    bool? onTaskAssignedToMe,
    bool? onMyTaskCompleted,
    bool? onAnyTaskCompleted,
    bool? onTaskUpdated,
    bool? onTaskDeleted,
    bool? onMemberChanged,
    bool? onlyFromOthers,
  }) {
    return ProjectNotificationSettings(
      enabled: enabled ?? this.enabled,
      onTaskCreated: onTaskCreated ?? this.onTaskCreated,
      onTaskAssignedToMe: onTaskAssignedToMe ?? this.onTaskAssignedToMe,
      onMyTaskCompleted: onMyTaskCompleted ?? this.onMyTaskCompleted,
      onAnyTaskCompleted: onAnyTaskCompleted ?? this.onAnyTaskCompleted,
      onTaskUpdated: onTaskUpdated ?? this.onTaskUpdated,
      onTaskDeleted: onTaskDeleted ?? this.onTaskDeleted,
      onMemberChanged: onMemberChanged ?? this.onMemberChanged,
      onlyFromOthers: onlyFromOthers ?? this.onlyFromOthers,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': enabled,
        'onTaskCreated': onTaskCreated,
        'onTaskAssignedToMe': onTaskAssignedToMe,
        'onMyTaskCompleted': onMyTaskCompleted,
        'onAnyTaskCompleted': onAnyTaskCompleted,
        'onTaskUpdated': onTaskUpdated,
        'onTaskDeleted': onTaskDeleted,
        'onMemberChanged': onMemberChanged,
        'onlyFromOthers': onlyFromOthers,
      };

  String toJsonString() => jsonEncode(toJson());

  static ProjectNotificationSettings fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    bool readBool(String key, bool fallback) {
      final v = json[key];
      return v is bool ? v : fallback;
    }

    return ProjectNotificationSettings(
      enabled: readBool('enabled', defaults.enabled),
      onTaskCreated: readBool('onTaskCreated', defaults.onTaskCreated),
      onTaskAssignedToMe:
          readBool('onTaskAssignedToMe', defaults.onTaskAssignedToMe),
      onMyTaskCompleted:
          readBool('onMyTaskCompleted', defaults.onMyTaskCompleted),
      onAnyTaskCompleted:
          readBool('onAnyTaskCompleted', defaults.onAnyTaskCompleted),
      onTaskUpdated: readBool('onTaskUpdated', defaults.onTaskUpdated),
      onTaskDeleted: readBool('onTaskDeleted', defaults.onTaskDeleted),
      onMemberChanged: readBool('onMemberChanged', defaults.onMemberChanged),
      onlyFromOthers: readBool('onlyFromOthers', defaults.onlyFromOthers),
    );
  }

  static ProjectNotificationSettings tryParseJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return fromJson(decoded);
      }
      return defaults;
    } on FormatException {
      return defaults;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectNotificationSettings &&
          enabled == other.enabled &&
          onTaskCreated == other.onTaskCreated &&
          onTaskAssignedToMe == other.onTaskAssignedToMe &&
          onMyTaskCompleted == other.onMyTaskCompleted &&
          onAnyTaskCompleted == other.onAnyTaskCompleted &&
          onTaskUpdated == other.onTaskUpdated &&
          onTaskDeleted == other.onTaskDeleted &&
          onMemberChanged == other.onMemberChanged &&
          onlyFromOthers == other.onlyFromOthers;

  @override
  int get hashCode => Object.hash(
        enabled,
        onTaskCreated,
        onTaskAssignedToMe,
        onMyTaskCompleted,
        onAnyTaskCompleted,
        onTaskUpdated,
        onTaskDeleted,
        onMemberChanged,
        onlyFromOthers,
      );
}

/// Persists [ProjectNotificationSettings] and sync notification watermarks
/// inside Drift's `local_prefs` table.
class ProjectNotificationSettingsStore {
  final AppDatabase db;

  const ProjectNotificationSettingsStore(this.db);

  static String prefsKeyForProject(String projectId) =>
      'project_notifications:$projectId';

  static String watermarkKeyForProject(String projectId) =>
      'project_notifications_watermark:$projectId';

  Future<ProjectNotificationSettings> load(String projectId) async {
    final row = await (db.select(db.localPrefs)
          ..where((p) => p.key.equals(prefsKeyForProject(projectId))))
        .getSingleOrNull();
    return ProjectNotificationSettings.tryParseJson(row?.valueJson);
  }

  Stream<ProjectNotificationSettings> watch(String projectId) {
    return (db.select(db.localPrefs)
          ..where((p) => p.key.equals(prefsKeyForProject(projectId))))
        .watchSingleOrNull()
        .map((row) => ProjectNotificationSettings.tryParseJson(row?.valueJson));
  }

  Future<void> save(
    String projectId,
    ProjectNotificationSettings settings,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.localPrefs).insertOnConflictUpdate(
          LocalPrefsCompanion.insert(
            key: prefsKeyForProject(projectId),
            valueJson: settings.toJsonString(),
            updatedAt: now,
          ),
        );
  }

  /// Returns the persisted watermark epochMs for [projectId], or `null` if the
  /// project has never completed an initial notification baseline pull.
  Future<int?> loadWatermark(String projectId) async {
    final row = await (db.select(db.localPrefs)
          ..where((p) => p.key.equals(watermarkKeyForProject(projectId))))
        .getSingleOrNull();
    if (row == null || row.valueJson.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(row.valueJson);
      if (decoded is Map<String, dynamic>) {
        final v = decoded['epochMs'];
        if (v is num) return v.toInt();
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> saveWatermark(String projectId, int epochMs) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.localPrefs).insertOnConflictUpdate(
          LocalPrefsCompanion.insert(
            key: watermarkKeyForProject(projectId),
            valueJson: jsonEncode(<String, Object?>{'epochMs': epochMs}),
            updatedAt: now,
          ),
        );
  }
}
