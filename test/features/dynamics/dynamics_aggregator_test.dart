import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/dynamics/dynamics_aggregator.dart';
import 'package:personal_os/features/dynamics/dynamics_models.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';

Task _dynTask(
  String id, {
  String status = 'todo',
  bool isEvent = false,
  int? createdAt,
  int? completedAt,
  String projectId = 'p-1',
}) {
  return Task(
    id: id,
    title: 'Task $id',
    descriptionMd: null,
    areaId: null,
    projectId: projectId,
    sectionId: null,
    status: status,
    isImportant: false,
    isUrgent: false,
    suppressAutoUrgent: false,
    isEvent: isEvent,
    scheduledDate: null,
    scheduledTime: null,
    deadline: null,
    recurrenceJson: null,
    reminderOffsetsJson: null,
    sortOrder: id,
    completedAt: completedAt,
    assigneeMemberId: null,
    creatorMemberId: null,
    completedByMemberId: null,
    createdAt: createdAt ?? DateTime(2026, 5, 10, 10).millisecondsSinceEpoch,
    updatedAt: createdAt ?? DateTime(2026, 5, 10, 10).millisecondsSinceEpoch,
    deletedAt: null,
  );
}

ActivityLog _log(
  String id, {
  required String taskId,
  required String logicalChangeId,
  required String actionType,
  required DateTime occurredAt,
  String projectId = 'p-1',
}) {
  return ActivityLog(
    id: id,
    scopeProjectId: projectId,
    scopeAreaId: null,
    taskId: taskId,
    taskTitle: 'Task $taskId',
    actorMemberId: 'm-1',
    actorNickname: 'Алиса',
    actionType: actionType,
    summaryRu: 'Изменение $id',
    diffJson: null,
    occurredAt: occurredAt.millisecondsSinceEpoch,
    logicalChangeId: logicalChangeId,
  );
}

void main() {
  final today = LocalDate(2026, 5, 10);
  final inWindow = DateTime(2026, 5, 9, 14).millisecondsSinceEpoch;
  final outsideWindow = DateTime(2026, 1, 5, 14).millisecondsSinceEpoch;

  test('computes 16 / (16 + 9) = 64% KPI sample and excludes events/cancelled', () {
    final tasks = <Task>[
      // 16 completed inside 7-day window
      for (var i = 0; i < 16; i++)
        _dynTask('d-$i', status: 'done', completedAt: inWindow),
      // 9 currently active tasks
      for (var i = 0; i < 9; i++) _dynTask('a-$i', status: 'todo'),
      // Excluded: done outside period, cancelled, event
      _dynTask('old-done', status: 'done', completedAt: outsideWindow),
      _dynTask('cancel-1', status: 'cancelled'),
      _dynTask('evt-1', status: 'todo', isEvent: true),
    ];

    final data = DynamicsAggregator.compute(
      scopeKey: const DynamicsScopeKey.project('p-1'),
      scopeTitle: 'Проект',
      period: DynamicsPeriod.days7,
      today: today,
      allTasks: tasks,
      allProjects: const <Project>[],
      allSections: const <Section>[],
      allActivityLogs: const <ActivityLog>[],
      projectMembers: const <ProjectMemberModel>[],
      access: const MultiworkAccessEvaluator.solo(),
    );

    expect(data.kpis.completedCount, 16);
    expect(data.kpis.activeCount, 9);
    expect(data.kpis.progressPercent, 64);
    expect(data.kpis.progressText, '64%');
    expect(data.trendBuckets.length, 7);
  });

  test('deduplicates activity logs by logicalChangeId + taskId and filters periods', () {
    final logs = <ActivityLog>[
      _log(
        'l-1',
        taskId: 't-1',
        logicalChangeId: 'chg-1',
        actionType: 'created',
        occurredAt: DateTime(2026, 5, 10, 9),
      ),
      _log(
        'l-2',
        taskId: 't-1',
        logicalChangeId: 'chg-1', // duplicate logical change on same task
        actionType: 'updated',
        occurredAt: DateTime(2026, 5, 10, 9, 1),
      ),
      _log(
        'l-3',
        taskId: 't-2',
        logicalChangeId: 'chg-2',
        actionType: 'completed',
        occurredAt: DateTime(2026, 4, 20, 12), // inside 30d, outside 7d
      ),
    ];

    final d7 = DynamicsAggregator.compute(
      scopeKey: const DynamicsScopeKey.project('p-1'),
      scopeTitle: 'Проект',
      period: DynamicsPeriod.days7,
      today: today,
      allTasks: const <Task>[],
      allProjects: const <Project>[],
      allSections: const <Section>[],
      allActivityLogs: logs,
      projectMembers: const <ProjectMemberModel>[],
      access: const MultiworkAccessEvaluator.solo(),
    );
    expect(d7.kpis.changesCount, 1);
    expect(d7.trendBuckets.length, 7);

    final d30 = DynamicsAggregator.compute(
      scopeKey: const DynamicsScopeKey.project('p-1'),
      scopeTitle: 'Проект',
      period: DynamicsPeriod.days30,
      today: today,
      allTasks: const <Task>[],
      allProjects: const <Project>[],
      allSections: const <Section>[],
      allActivityLogs: logs,
      projectMembers: const <ProjectMemberModel>[],
      access: const MultiworkAccessEvaluator.solo(),
    );
    expect(d30.kpis.changesCount, 2);
    expect(d30.trendBuckets, isNotEmpty);

    final d90 = DynamicsAggregator.compute(
      scopeKey: const DynamicsScopeKey.project('p-1'),
      scopeTitle: 'Проект',
      period: DynamicsPeriod.days90,
      today: today,
      allTasks: const <Task>[],
      allProjects: const <Project>[],
      allSections: const <Section>[],
      allActivityLogs: logs,
      projectMembers: const <ProjectMemberModel>[],
      access: const MultiworkAccessEvaluator.solo(),
    );
    expect(d90.trendBuckets, isNotEmpty);
  });
}
