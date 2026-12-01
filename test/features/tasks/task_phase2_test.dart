import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';

Task _makeTask({
  required String id,
  required String title,
  String status = 'todo',
  String? areaId,
  String? projectId,
  bool isImportant = false,
  bool isUrgent = false,
  bool suppressAutoUrgent = false,
  String? scheduledDate,
  String? deadline,
  String sortOrder = 'V',
  int updatedAt = 1000,
}) {
  return Task(
    id: id,
    title: title,
    descriptionMd: null,
    areaId: areaId,
    projectId: projectId,
    sectionId: null,
    status: status,
    isImportant: isImportant,
    isUrgent: isUrgent,
    suppressAutoUrgent: suppressAutoUrgent,
    isEvent: false,
    scheduledDate: scheduledDate,
    scheduledTime: null,
    deadline: deadline,
    recurrenceJson: null,
    reminderOffsetsJson: null,
    sortOrder: sortOrder,
    completedAt: null,
    createdAt: 1000,
    updatedAt: updatedAt,
    deletedAt: null,
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final today = LocalDate(2026, 11, 26);

  group('TaskFilterConfig', () {
    final tasks = <Task>[
      _makeTask(
        id: 't1',
        title: 'Сдать отчёт',
        status: 'in_progress',
        areaId: 'a-work',
        projectId: 'p-q4',
        isImportant: true,
        deadline: '2026-11-27', // auto-urgent
        scheduledDate: '2026-11-26',
        sortOrder: 'B',
      ),
      _makeTask(
        id: 't2',
        title: 'Купить продукты',
        status: 'todo',
        areaId: 'a-life',
        scheduledDate: '2026-11-28',
        sortOrder: 'A',
      ),
      _makeTask(
        id: 't3',
        title: 'Закрытая задача',
        status: 'done',
        areaId: 'a-work',
        isImportant: true,
        sortOrder: 'C',
      ),
    ];

    final tagMap = <String, Set<String>>{
      't1': <String>{'tag-urgent'},
      't2': <String>{'tag-home'},
    };

    test('filters by status, area, tags, flags, date range, and search', () {
      // Default hides completed
      final openOnly = const TaskFilterConfig().apply(
        tasks,
        tagIdsByTask: tagMap,
        today: today,
        autoUrgentDays: 2,
      );
      expect(openOnly.map((t) => t.id), <String>['t2', 't1']);

      // Filter by effectiveUrgent & tag
      final urgentWork = const TaskFilterConfig(
        areaIds: <String>{'a-work'},
        tagIds: <String>{'tag-urgent'},
        isEffectiveUrgent: true,
      ).apply(
        tasks,
        tagIdsByTask: tagMap,
        today: today,
        autoUrgentDays: 2,
      );
      expect(urgentWork.map((t) => t.id), <String>['t1']);

      // Filter with explicit status including done + search query
      final doneSearch = const TaskFilterConfig(
        statuses: <TaskStatus>{TaskStatus.done},
        searchQuery: 'закрыт',
      ).apply(
        tasks,
        tagIdsByTask: tagMap,
        today: today,
        autoUrgentDays: 2,
      );
      expect(doneSearch.map((t) => t.id), <String>['t3']);

      // Filter by date window
      final ranged = TaskFilterConfig(
        dateFrom: LocalDate(2026, 11, 27),
        dateTo: LocalDate(2026, 11, 30),
      ).apply(
        tasks,
        tagIdsByTask: tagMap,
        today: today,
        autoUrgentDays: 2,
      );
      expect(ranged.map((t) => t.id), <String>['t2']);
    });

    test('JSON serialization round-trip preserves all fields', () {
      final original = TaskFilterConfig(
        statuses: const <TaskStatus>{TaskStatus.todo, TaskStatus.inProgress},
        areaIds: const <String>{'a1'},
        projectIds: const <String>{'p1'},
        tagIds: const <String>{'tag1'},
        isImportant: true,
        isEffectiveUrgent: false,
        dateFrom: LocalDate(2026, 11, 1),
        dateTo: LocalDate(2026, 11, 30),
        searchQuery: 'релиз',
        groupBy: TaskGroupBy.status,
        sortBy: TaskSortBy.deadline,
        sortAscending: false,
        showCompleted: true,
      );

      final decoded = TaskFilterConfig.fromJsonString(original.toJsonString());
      expect(decoded.statuses, original.statuses);
      expect(decoded.areaIds, original.areaIds);
      expect(decoded.projectIds, original.projectIds);
      expect(decoded.tagIds, original.tagIds);
      expect(decoded.isImportant, isTrue);
      expect(decoded.isEffectiveUrgent, isFalse);
      expect(decoded.dateFrom, LocalDate(2026, 11, 1));
      expect(decoded.dateTo, LocalDate(2026, 11, 30));
      expect(decoded.searchQuery, 'релиз');
      expect(decoded.groupBy, TaskGroupBy.status);
      expect(decoded.sortBy, TaskSortBy.deadline);
      expect(decoded.sortAscending, isFalse);
      expect(decoded.showCompleted, isTrue);
    });
  });

  group('Eisenhower Matrix suppressAutoUrgent & SavedFilters CRDT persistence',
      () {
    test(
        'moving auto-urgent task to Q2 suppresses auto-urgency and restores when moved back to Q1',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final id = await repo.createTask(
        title: 'Срочный дедлайн',
        isImportant: true,
        isUrgent: false,
        deadline: today.addDays(1),
      );

      var task = await (db.select(db.tasks)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(TaskUrgencyHelper.isEffectiveUrgent(task, today), isTrue);

      // Drag from Q1 -> Q2 (Important, Not Urgent)
      final res = await repo.moveTaskToMatrixQuadrant(
        task: task,
        targetImportant: true,
        targetUrgent: false,
        today: today,
        autoUrgentDays: 2,
      );
      expect(res.suppressedAutoUrgent, isTrue);

      task = await (db.select(db.tasks)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(task.suppressAutoUrgent, isTrue);
      expect(task.isUrgent, isFalse);
      expect(TaskUrgencyHelper.isEffectiveUrgent(task, today), isFalse);

      // Drag back to urgent clears suppressAutoUrgent
      await repo.moveTaskToMatrixQuadrant(
        task: task,
        targetImportant: true,
        targetUrgent: true,
        today: today,
        autoUrgentDays: 2,
      );
      task = await (db.select(db.tasks)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(task.suppressAutoUrgent, isFalse);
      expect(task.isUrgent, isTrue);
      expect(TaskUrgencyHelper.isEffectiveUrgent(task, today), isTrue);
    });

    test('create, watch, and delete SavedFilter via SyncCoordinator', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final filterId = await repo.createSavedFilter(
        name: 'Важные в работе',
        config: const TaskFilterConfig(
          statuses: <TaskStatus>{TaskStatus.inProgress},
          isImportant: true,
        ),
      );

      var list = await repo.watchSavedFilters().first;
      expect(list.length, 1);
      expect(list.first.id, filterId);
      expect(
        TaskFilterConfig.fromJsonString(list.first.filterConfigJson)
            .isImportant,
        isTrue,
      );

      await repo.deleteSavedFilter(filterId);
      list = await repo.watchSavedFilters().first;
      expect(list, isEmpty);
    });

    test('ProjectStatusConfigHelper & TaskReminderHelper round-trip defaults', () {
      expect(
        ProjectStatusConfigHelper.parseVisibleStatuses(null),
        ProjectStatusConfigHelper.defaultVisibleStatuses,
      );
      final encodedStatuses = ProjectStatusConfigHelper.encodeVisibleStatuses(
        <TaskStatus>[TaskStatus.todo, TaskStatus.done],
      );
      expect(
        ProjectStatusConfigHelper.parseVisibleStatuses(encodedStatuses),
        <TaskStatus>[TaskStatus.todo, TaskStatus.done],
      );

      expect(TaskReminderHelper.parseOffsets(null), isNull);
      expect(TaskReminderHelper.parseDefaultOffsets('invalid'), <int>[0]);
      final remJson = TaskReminderHelper.encodeOffsets(<int>[60, 0, 15, 60]);
      expect(TaskReminderHelper.parseOffsets(remJson), <int>[0, 15, 60]);
      expect(TaskReminderHelper.formatSummary(<int>[0, 60]), 'В момент, За 1 ч');
      expect(TaskReminderHelper.formatSummary(<int>[]), 'Выкл');
    });

    test('updateProject propagates areaId change to project tasks and status config',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = SyncCoordinator(db: db);
      addTearDown(sync.dispose);
      final repo = TaskRepository(db: db, sync: sync);

      final areaA = await repo.createArea(name: 'Работа');
      final areaB = await repo.createArea(name: 'Личное');
      final projectId = await repo.createProject(name: 'Релиз', areaId: areaA);
      final taskId = await repo.createTask(
        title: 'Сборка',
        projectId: projectId,
        areaId: areaA,
      );

      await repo.updateProject(
        projectId,
        areaId: areaB,
        updateAreaId: true,
        useStatusSections: true,
        visibleStatusesJson: ProjectStatusConfigHelper.encodeVisibleStatuses(
          <TaskStatus>[TaskStatus.todo, TaskStatus.inProgress],
        ),
        updateVisibleStatuses: true,
      );

      final updatedProj = await (db.select(db.projects)
            ..where((p) => p.id.equals(projectId)))
          .getSingle();
      final updatedTask = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();

      expect(updatedProj.areaId, areaB);
      expect(updatedProj.useStatusSections, isTrue);
      expect(
        ProjectStatusConfigHelper.parseVisibleStatuses(
            updatedProj.visibleStatusesJson),
        <TaskStatus>[TaskStatus.todo, TaskStatus.inProgress],
      );
      expect(updatedTask.areaId, areaB);
    });
  });
}
