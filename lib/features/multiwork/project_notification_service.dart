import 'package:flutter/foundation.dart';

import '../../core/hlc/hlc_clock.dart';
import '../../data/db/app_database.dart';
import '../../data/sync/sync_event.dart';
import '../../platform/notifications/notification_service.dart';
import '../tasks/domain/task_models.dart';
import 'project_notification_settings.dart';

enum ProjectNotificationEventKind {
  taskCreated,
  taskAssignedToMe,
  myTaskCompleted,
  anyTaskCompleted,
  taskUpdated,
  taskDeleted,
  memberJoined,
  memberRemoved,
  memberUpdated,
}

/// Ready-to-display local notification generated from a remote project event.
@immutable
class ProjectEventNotification {
  final int notificationId;
  final String projectId;
  final String projectName;
  final ProjectNotificationEventKind kind;
  final String title;
  final String body;
  final String payload;

  const ProjectEventNotification({
    required this.notificationId,
    required this.projectId,
    required this.projectName,
    required this.kind,
    required this.title,
    required this.body,
    required this.payload,
  });

  @override
  String toString() =>
      'ProjectEventNotification(kind: $kind, title: "$title", body: "$body")';
}

/// Injectable sink used by [ProjectSyncCoordinator] so unit tests can capture
/// emitted notifications without invoking OS notification APIs.
typedef ProjectNotificationSink = Future<void> Function(
  ProjectEventNotification notification,
);

/// Default production sink forwarding to [NotificationService].
Future<void> defaultProjectNotificationSink(
  ProjectEventNotification notification,
) async {
  await NotificationService.instance.showInstantNotification(
    id: notification.notificationId,
    title: notification.title,
    body: notification.body,
    payload: notification.payload,
  );
}

/// Formats localized Russian notification titles and bodies matching the user's
/// requested style (`Пользователь <actor> добавил(а) задачу «...» в проект «...»`).
abstract final class ProjectNotificationFormatter {
  static String formatTitle(String projectName) => 'Проект «$projectName»';

  static String formatActor(String? actorName) {
    final trimmed = actorName?.trim() ?? '';
    return trimmed.isEmpty ? 'Участник' : trimmed;
  }

  static String formatTaskCreated({
    required String? actorName,
    required String taskTitle,
    required String projectName,
  }) {
    final actor = formatActor(actorName);
    return 'Пользователь $actor добавил(а) задачу «$taskTitle» в проект «$projectName»';
  }

  static String formatTaskAssignedToMe({
    required String? actorName,
    required String taskTitle,
  }) {
    final actor = formatActor(actorName);
    return '$actor назначил(а) вас исполнителем задачи «$taskTitle»';
  }

  static String formatMyTaskCompleted({
    required String? actorName,
    required String taskTitle,
  }) {
    final actor = formatActor(actorName);
    return '$actor выполнил(а) вашу задачу «$taskTitle»';
  }

  static String formatAnyTaskCompleted({
    required String? actorName,
    required String taskTitle,
  }) {
    final actor = formatActor(actorName);
    return '$actor выполнил(а) задачу «$taskTitle»';
  }

  static String formatTaskUpdated({
    required String? actorName,
    required String taskTitle,
    String? detail,
  }) {
    final actor = formatActor(actorName);
    final trimmedDetail = detail?.trim() ?? '';
    if (trimmedDetail.isNotEmpty) {
      return '$actor обновил(а) задачу «$taskTitle» ($trimmedDetail)';
    }
    return '$actor обновил(а) задачу «$taskTitle»';
  }

  static String formatTaskDeleted({
    required String? actorName,
    required String taskTitle,
  }) {
    final actor = formatActor(actorName);
    return '$actor удалил(а) задачу «$taskTitle»';
  }

  static String formatMemberJoined({
    required String memberName,
    required String projectName,
  }) {
    final name = formatActor(memberName);
    return 'В проект «$projectName» присоединился(ась) участник $name';
  }

  static String formatMemberRemoved({
    required String memberName,
    required String projectName,
  }) {
    final name = formatActor(memberName);
    return 'Участник $name покинул(а) проект «$projectName»';
  }

  static String formatMemberUpdated({
    required String memberName,
    required String projectName,
  }) {
    final name = formatActor(memberName);
    return 'Изменены данные участника $name в проекте «$projectName»';
  }

  /// Deterministic positive 31-bit notification ID from a logical event key.
  static int stableNotificationId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}

class _ActivityActorInfo {
  final String? actorMemberId;
  final String? actorNickname;
  final String? summaryRu;
  final String? actionType;
  final int occurredAt;

  const _ActivityActorInfo({
    this.actorMemberId,
    this.actorNickname,
    this.summaryRu,
    this.actionType,
    required this.occurredAt,
  });
}

/// Evaluates newly pulled remote [SyncEvent]s against pre-merge DB state and
/// per-project [ProjectNotificationSettings], returning notifications to emit.
abstract final class ProjectNotificationEvaluator {
  static const Duration defaultMaxEventAge = Duration(hours: 24);

  /// Pure evaluation function for a batch of **unapplied** remote events.
  ///
  /// - When [isInitialSync] is `true`, returns empty list (never spams on
  ///   initial snapshot / backfill).
  /// - When [watermarkEpochMs] is provided, events with `epochMs <= watermark`
  ///   are ignored.
  /// - Events older than `now - maxEventAge` are ignored to prevent spam if a
  ///   stale historical log is re-uploaded.
  static List<ProjectEventNotification> evaluate({
    required String projectId,
    required String projectName,
    required String ownDeviceId,
    required String? currentMemberId,
    required ProjectNotificationSettings settings,
    required List<SyncEvent> newEvents,
    required Map<String, Task> existingTasksById,
    required Map<String, ProjectMember> existingMembersById,
    required bool isInitialSync,
    int? watermarkEpochMs,
    DateTime? now,
    Duration maxEventAge = defaultMaxEventAge,
  }) {
    if (isInitialSync || !settings.enabled || newEvents.isEmpty) {
      return const <ProjectEventNotification>[];
    }

    final effectiveNowMs =
        (now ?? DateTime.now()).millisecondsSinceEpoch;
    final cutoffEpochMs = effectiveNowMs - maxEventAge.inMilliseconds;

    bool isEventFresh(SyncEvent event) {
      final ts = HlcTimestamp.tryParse(event.hlc);
      final epochMs = ts?.epochMs;
      if (epochMs == null) return false;
      if (watermarkEpochMs != null && epochMs <= watermarkEpochMs) return false;
      if (epochMs < cutoffEpochMs) return false;
      return true;
    }

    bool isFromSelf(String? actorMemberId, String eventDeviceId) {
      if (eventDeviceId == ownDeviceId) return true;
      if (currentMemberId != null &&
          currentMemberId.isNotEmpty &&
          actorMemberId != null &&
          actorMemberId == currentMemberId) {
        return true;
      }
      return false;
    }

    // Build member nickname lookup seeded with pre-merge DB rows and updated
    // by any incoming member events in this batch.
    final memberNicknamesById = <String, String>{
      for (final entry in existingMembersById.entries)
        if (entry.value.nickname.trim().isNotEmpty)
          entry.key: entry.value.nickname.trim(),
    };
    for (final ev in newEvents) {
      if (ev.entityType != SyncEntityType.projectMember) continue;
      final evProjectId = ev.fields['projectId'] as String?;
      if (evProjectId != null && evProjectId != projectId) continue;
      final nick = (ev.fields['nickname'] as String?)?.trim();
      if (nick != null && nick.isNotEmpty) {
        memberNicknamesById[ev.entityId] = nick;
      }
    }

    // Gather actor metadata from activityLog events in this batch.
    final latestLogByTaskId = <String, _ActivityActorInfo>{};
    for (final ev in newEvents) {
      if (ev.entityType != SyncEntityType.activityLog) continue;
      final scopeProjectId = ev.fields['scopeProjectId'] as String?;
      if (scopeProjectId != null && scopeProjectId != projectId) continue;
      final taskId = ev.fields['taskId'] as String?;
      if (taskId == null || taskId.isEmpty) continue;
      final occurredAt = (ev.fields['occurredAt'] as num?)?.toInt() ??
          HlcTimestamp.tryParse(ev.hlc)?.epochMs ??
          0;
      final prev = latestLogByTaskId[taskId];
      if (prev == null || occurredAt >= prev.occurredAt) {
        latestLogByTaskId[taskId] = _ActivityActorInfo(
          actorMemberId: ev.fields['actorMemberId'] as String?,
          actorNickname: ev.fields['actorNickname'] as String?,
          summaryRu: ev.fields['summaryRu'] as String?,
          actionType: ev.fields['actionType'] as String?,
          occurredAt: occurredAt,
        );
      }
    }

    String? resolveActorName(String? explicitNick, String? actorMemberId) {
      final trimmed = explicitNick?.trim();
      if (trimmed != null && trimmed.isNotEmpty) return trimmed;
      if (actorMemberId != null && actorMemberId.isNotEmpty) {
        return memberNicknamesById[actorMemberId];
      }
      return null;
    }

    final title = ProjectNotificationFormatter.formatTitle(projectName);
    final result = <ProjectEventNotification>[];

    // 1. Evaluate member events.
    if (settings.onMemberChanged) {
      final latestMemberEventById = <String, SyncEvent>{};
      for (final ev in newEvents) {
        if (ev.entityType != SyncEntityType.projectMember) continue;
        if (!isEventFresh(ev)) continue;
        final evProjectId = ev.fields['projectId'] as String?;
        if (evProjectId != null && evProjectId != projectId) continue;
        latestMemberEventById[ev.entityId] = ev;
      }

      for (final entry in latestMemberEventById.entries) {
        final memberId = entry.key;
        final ev = entry.value;
        if (settings.onlyFromOthers && isFromSelf(memberId, ev.deviceId)) {
          continue;
        }
        final existing = existingMembersById[memberId];
        final incomingRemoved =
            ev.fields['isRemoved'] == true || ev.op == SyncOp.delete;
        final incomingNick =
            (ev.fields['nickname'] as String?)?.trim().isNotEmpty == true
                ? (ev.fields['nickname'] as String).trim()
                : (existing?.nickname ?? 'Участник');

        if (existing == null) {
          if (incomingRemoved) continue;
          result.add(
            ProjectEventNotification(
              notificationId: ProjectNotificationFormatter.stableNotificationId(
                'member:$projectId:$memberId:${ev.id}',
              ),
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.memberJoined,
              title: title,
              body: ProjectNotificationFormatter.formatMemberJoined(
                memberName: incomingNick,
                projectName: projectName,
              ),
              payload: 'project:$projectId',
            ),
          );
        } else if (!existing.isRemoved && incomingRemoved) {
          result.add(
            ProjectEventNotification(
              notificationId: ProjectNotificationFormatter.stableNotificationId(
                'member:$projectId:$memberId:${ev.id}',
              ),
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.memberRemoved,
              title: title,
              body: ProjectNotificationFormatter.formatMemberRemoved(
                memberName: incomingNick,
                projectName: projectName,
              ),
              payload: 'project:$projectId',
            ),
          );
        } else if (_hasMemberDetailsChanged(existing, ev.fields)) {
          result.add(
            ProjectEventNotification(
              notificationId: ProjectNotificationFormatter.stableNotificationId(
                'member:$projectId:$memberId:${ev.id}',
              ),
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.memberUpdated,
              title: title,
              body: ProjectNotificationFormatter.formatMemberUpdated(
                memberName: incomingNick,
                projectName: projectName,
              ),
              payload: 'project:$projectId',
            ),
          );
        }
      }
    }

    // 2. Fold task events per taskId (in chronological order, already sorted)
    //    so a single sync batch emits clean notifications without duplicates.
    final taskEventsById = <String, List<SyncEvent>>{};
    for (final ev in newEvents) {
      if (ev.entityType != SyncEntityType.task) continue;
      if (!isEventFresh(ev)) continue;
      final existing = existingTasksById[ev.entityId];
      final evProjectId = ev.fields['projectId'] as String?;
      final effectiveProjectId = evProjectId ?? existing?.projectId;
      if (effectiveProjectId != projectId) continue;
      taskEventsById.putIfAbsent(ev.entityId, () => <SyncEvent>[]).add(ev);
    }

    for (final entry in taskEventsById.entries) {
      final taskId = entry.key;
      final events = entry.value;
      final existing = existingTasksById[taskId];
      final lastEvent = events.last;

      // Merge incoming fields across the batch on top of pre-merge state.
      final mergedFields = <String, Object?>{};
      var deletedByOp = false;
      for (final ev in events) {
        mergedFields.addAll(ev.fields);
        if (ev.op == SyncOp.delete) {
          deletedByOp = true;
        }
      }

      final logInfo = latestLogByTaskId[taskId];
      final taskTitle = _nonEmptyString(mergedFields['title']) ??
          existing?.title ??
          'Без названия';

      final prevDeleted = existing?.deletedAt != null;
      final nextDeleted = mergedFields.containsKey('deletedAt')
          ? mergedFields['deletedAt'] != null
          : (deletedByOp || prevDeleted);

      final prevAssignee = existing?.assigneeMemberId;
      final nextAssignee = mergedFields.containsKey('assigneeMemberId')
          ? mergedFields['assigneeMemberId'] as String?
          : prevAssignee;

      final prevCreator = existing?.creatorMemberId;
      final nextCreator = mergedFields.containsKey('creatorMemberId')
          ? mergedFields['creatorMemberId'] as String?
          : prevCreator;

      final prevStatus =
          existing != null ? TaskStatus.fromValue(existing.status) : null;
      final nextStatus = mergedFields.containsKey('status')
          ? TaskStatus.fromValue(mergedFields['status'] as String?)
          : (prevStatus ?? TaskStatus.todo);

      final actorMemberId = logInfo?.actorMemberId ??
          (existing == null
              ? nextCreator
              : (nextStatus == TaskStatus.done && prevStatus != TaskStatus.done
                  ? (mergedFields['completedByMemberId'] as String? ??
                      existing.completedByMemberId)
                  : null));

      if (settings.onlyFromOthers &&
          isFromSelf(actorMemberId, lastEvent.deviceId)) {
        continue;
      }

      final actorName = resolveActorName(logInfo?.actorNickname, actorMemberId);
      final assignedToMe = currentMemberId != null &&
          currentMemberId.isNotEmpty &&
          nextAssignee == currentMemberId;
      final newlyAssignedToMe = assignedToMe && prevAssignee != currentMemberId;
      final isMyTask = currentMemberId != null &&
          currentMemberId.isNotEmpty &&
          (nextCreator == currentMemberId ||
              prevCreator == currentMemberId ||
              nextAssignee == currentMemberId ||
              prevAssignee == currentMemberId);

      final notifId = ProjectNotificationFormatter.stableNotificationId(
        'task:$projectId:$taskId:${lastEvent.id}',
      );
      final payload = 'project:$projectId:task:$taskId';

      // Case A: Newly created task.
      if (existing == null) {
        if (nextDeleted) continue;
        if (assignedToMe && settings.onTaskAssignedToMe) {
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.taskAssignedToMe,
              title: title,
              body: ProjectNotificationFormatter.formatTaskAssignedToMe(
                actorName: actorName,
                taskTitle: taskTitle,
              ),
              payload: payload,
            ),
          );
        } else if (settings.onTaskCreated) {
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.taskCreated,
              title: title,
              body: ProjectNotificationFormatter.formatTaskCreated(
                actorName: actorName,
                taskTitle: taskTitle,
                projectName: projectName,
              ),
              payload: payload,
            ),
          );
        }
        continue;
      }

      // Case B: Deleted task.
      if (!prevDeleted && nextDeleted) {
        if (settings.onTaskDeleted) {
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.taskDeleted,
              title: title,
              body: ProjectNotificationFormatter.formatTaskDeleted(
                actorName: actorName,
                taskTitle: taskTitle,
              ),
              payload: payload,
            ),
          );
        }
        continue;
      }

      if (nextDeleted) continue;

      // Case C: Completed task (transition to done).
      if (prevStatus != TaskStatus.done && nextStatus == TaskStatus.done) {
        if (isMyTask && settings.onMyTaskCompleted) {
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.myTaskCompleted,
              title: title,
              body: ProjectNotificationFormatter.formatMyTaskCompleted(
                actorName: actorName,
                taskTitle: taskTitle,
              ),
              payload: payload,
            ),
          );
        } else if (settings.onAnyTaskCompleted) {
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.anyTaskCompleted,
              title: title,
              body: ProjectNotificationFormatter.formatAnyTaskCompleted(
                actorName: actorName,
                taskTitle: taskTitle,
              ),
              payload: payload,
            ),
          );
        }
        continue;
      }

      // Case D: Assigned to current user.
      if (newlyAssignedToMe && settings.onTaskAssignedToMe) {
        result.add(
          ProjectEventNotification(
            notificationId: notifId,
            projectId: projectId,
            projectName: projectName,
            kind: ProjectNotificationEventKind.taskAssignedToMe,
            title: title,
            body: ProjectNotificationFormatter.formatTaskAssignedToMe(
              actorName: actorName,
              taskTitle: taskTitle,
            ),
            payload: payload,
          ),
        );
        continue;
      }

      // Case E: General task update.
      if (settings.onTaskUpdated) {
        final changedDetails = _describeTaskChanges(existing, mergedFields);
        if (changedDetails.isNotEmpty) {
          final detail = (logInfo?.summaryRu != null &&
                  logInfo!.summaryRu!.trim().isNotEmpty &&
                  logInfo.actionType == 'updated')
              ? logInfo.summaryRu!.trim()
              : changedDetails.join(', ');
          result.add(
            ProjectEventNotification(
              notificationId: notifId,
              projectId: projectId,
              projectName: projectName,
              kind: ProjectNotificationEventKind.taskUpdated,
              title: title,
              body: ProjectNotificationFormatter.formatTaskUpdated(
                actorName: actorName,
                taskTitle: taskTitle,
                detail: detail,
              ),
              payload: payload,
            ),
          );
        }
      }
    }

    return result;
  }

  static bool _hasMemberDetailsChanged(
    ProjectMember existing,
    Map<String, Object?> fields,
  ) {
    bool differsBool(String key, bool current) =>
        fields.containsKey(key) && fields[key] is bool && fields[key] != current;

    if (fields.containsKey('nickname')) {
      final nextNick = (fields['nickname'] as String?)?.trim();
      if (nextNick != null &&
          nextNick.isNotEmpty &&
          nextNick != existing.nickname.trim()) {
        return true;
      }
    }
    return differsBool('canViewOthers', existing.canViewOthers) ||
        differsBool('canCreate', existing.canCreate) ||
        differsBool('canEdit', existing.canEdit) ||
        differsBool('canDelete', existing.canDelete) ||
        differsBool('canAssign', existing.canAssign) ||
        differsBool('canManageSections', existing.canManageSections) ||
        differsBool('isOwner', existing.isOwner);
  }

  static List<String> _describeTaskChanges(
    Task existing,
    Map<String, Object?> fields,
  ) {
    final labels = <String>[];
    if (fields.containsKey('title') && fields['title'] != existing.title) {
      labels.add('название');
    }
    if (fields.containsKey('descriptionMd') &&
        fields['descriptionMd'] != existing.descriptionMd) {
      labels.add('описание');
    }
    if ((fields.containsKey('scheduledDate') &&
            fields['scheduledDate'] != existing.scheduledDate) ||
        (fields.containsKey('scheduledTime') &&
            fields['scheduledTime'] != existing.scheduledTime) ||
        (fields.containsKey('deadline') &&
            fields['deadline'] != existing.deadline)) {
      labels.add('срок');
    }
    if ((fields.containsKey('isImportant') &&
            fields['isImportant'] != existing.isImportant) ||
        (fields.containsKey('isUrgent') &&
            fields['isUrgent'] != existing.isUrgent)) {
      labels.add('приоритет');
    }
    if (fields.containsKey('sectionId') &&
        fields['sectionId'] != existing.sectionId) {
      labels.add('секция');
    }
    if (fields.containsKey('status') && fields['status'] != existing.status) {
      labels.add('статус');
    }
    if (fields.containsKey('assigneeMemberId') &&
        fields['assigneeMemberId'] != existing.assigneeMemberId) {
      labels.add('исполнитель');
    }
    return labels;
  }

  static String? _nonEmptyString(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
