import 'dart:convert';

import '../../core/hlc/hlc_clock.dart';

/// Known module names across core, v1, and Life OS modules.
abstract final class SyncModule {
  static const String core = 'core';
  static const String tasks = 'tasks';
  static const String habits = 'habits';
  static const String goals = 'goals';
  static const String health = 'health';
}

/// Supported CRDT mutation operations.
abstract final class SyncOp {
  static const String upsert = 'upsert';
  static const String patch = 'patch';
  static const String delete = 'delete';

  static bool isValid(String op) =>
      op == upsert || op == patch || op == delete;
}

/// Entity types persisted in the Drift database and event log.
abstract final class SyncEntityType {
  static const String area = 'area';
  static const String tag = 'tag';
  static const String entityLink = 'entity_link';
  static const String appSettings = 'app_settings';
  static const String project = 'project';
  static const String section = 'section';
  static const String projectMember = 'project_member';
  static const String activityLog = 'activity_log';
  static const String task = 'task';
  static const String subtask = 'subtask';
  static const String taskTag = 'task_tag';
  static const String savedFilter = 'saved_filter';
  static const String habit = 'habit';
  static const String habitLog = 'habit_log';
  static const String goal = 'goal';
  static const String review = 'review';
  static const String healthDailyLog = 'health_daily_log';
}

/// Specification passed to [SyncCoordinator.mutate] / [SyncCoordinator.mutateBatch].
class MutationSpec {
  final String module;
  final String entityType;
  final String entityId;
  final String op;
  final Map<String, Object?> fields;

  const MutationSpec({
    required this.module,
    required this.entityType,
    required this.entityId,
    required this.op,
    required this.fields,
  });
}

/// Single append-only JSONL record stored in `events/<deviceId>/<YYYY-MM>.jsonl`.
class SyncEvent {
  final String id;
  final String hlc;
  final String deviceId;
  final String module;
  final String entityType;
  final String entityId;
  final String op;
  final Map<String, Object?> fields;

  const SyncEvent({
    required this.id,
    required this.hlc,
    required this.deviceId,
    required this.module,
    required this.entityType,
    required this.entityId,
    required this.op,
    required this.fields,
  });

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'hlc': hlc,
        'deviceId': deviceId,
        'module': module,
        'entityType': entityType,
        'entityId': entityId,
        'op': op,
        'fields': fields,
      };

  String toJsonLine() => '${jsonEncode(toJson())}\n';

  /// Parses a complete JSONL line, returning `null` for malformed or invalid records.
  static SyncEvent? tryFromJsonLine(String rawLine) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) return null;

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;

      final id = decoded['id'];
      final hlc = decoded['hlc'];
      final deviceId = decoded['deviceId'];
      final module = decoded['module'];
      final entityType = decoded['entityType'];
      final entityId = decoded['entityId'];
      final op = decoded['op'];
      final rawFields = decoded['fields'];

      if (id is! String ||
          id.isEmpty ||
          hlc is! String ||
          HlcTimestamp.tryParse(hlc) == null ||
          deviceId is! String ||
          deviceId.isEmpty ||
          module is! String ||
          module.isEmpty ||
          entityType is! String ||
          entityType.isEmpty ||
          entityId is! String ||
          entityId.isEmpty ||
          op is! String ||
          !SyncOp.isValid(op)) {
        return null;
      }

      final fields = <String, Object?>{};
      if (rawFields is Map) {
        for (final entry in rawFields.entries) {
          if (entry.key is String) {
            fields[entry.key as String] = entry.value;
          }
        }
      } else if (rawFields != null) {
        return null;
      }

      return SyncEvent(
        id: id,
        hlc: hlc,
        deviceId: deviceId,
        module: module,
        entityType: entityType,
        entityId: entityId,
        op: op,
        fields: Map<String, Object?>.unmodifiable(fields),
      );
    } on FormatException {
      return null;
    }
  }
}
