import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/features/tasks/domain/project_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/domain/task_selection_controller.dart';

Task _task(
  String id, {
  String? areaId,
  String? projectId = 'p-1',
  String? sectionId,
  String status = 'todo',
  bool isImportant = false,
  bool isUrgent = false,
  bool isEvent = false,
  String? scheduledDate,
  String? deadline,
  String? assigneeMemberId,
  String? creatorMemberId,
}) {
  return Task(
    id: id,
    title: 'Task $id',
    descriptionMd: null,
    areaId: areaId,
    projectId: projectId,
    sectionId: sectionId,
    status: status,
    isImportant: isImportant,
    isUrgent: isUrgent,
    suppressAutoUrgent: false,
    isEvent: isEvent,
    scheduledDate: scheduledDate,
    scheduledTime: null,
    deadline: deadline,
    recurrenceJson: null,
    reminderOffsetsJson: null,
    sortOrder: id,
    completedAt: status == 'done' ? 5000 : null,
    assigneeMemberId: assigneeMemberId,
    creatorMemberId: creatorMemberId,
    completedByMemberId: null,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

void main() {
  final today = LocalDate(2026, 5, 10);

  group('TaskFilterConfig.includeUnassignedArea OR semantics', () {
    final tasks = <Task>[
      _task('none', areaId: null),
      _task('work', areaId: 'a-work'),
      _task('home', areaId: 'a-home'),
    ];

    test('includeUnassignedArea alone returns only unassigned tasks', () {
      const cfg = TaskFilterConfig(includeUnassignedArea: true);
      expect(cfg.hasActiveFilters, isTrue);
      final res = cfg.apply(
        tasks,
        tagIdsByTask: const <String, Set<String>>{},
        today: today,
        autoUrgentDays: 2,
      );
      expect(res.map((t) => t.id), <String>['none']);
    });

    test('areaIds + includeUnassignedArea uses OR semantics', () {
      const cfg = TaskFilterConfig(
        areaIds: <String>{'a-work'},
        includeUnassignedArea: true,
      );
      final res = cfg.apply(
        tasks,
        tagIdsByTask: const <String, Set<String>>{},
        today: today,
        autoUrgentDays: 2,
      );
      expect(res.map((t) => t.id).toSet(), <String>{'none', 'work'});
    });

    test('JSON round-trip preserves includeUnassignedArea', () {
      const cfg = TaskFilterConfig(
        areaIds: <String>{'a-work'},
        includeUnassignedArea: true,
      );
      final restored = TaskFilterConfig.fromJsonString(cfg.toJsonString());
      expect(restored.includeUnassignedArea, isTrue);
      expect(restored.areaIds, <String>{'a-work'});
    });
  });

  group('ProjectFilterConfig', () {
    final tasks = <Task>[
      _task('t1', sectionId: null, status: 'todo', assigneeMemberId: 'me'),
      _task(
        't2',
        sectionId: 's-1',
        status: 'in_progress',
        assigneeMemberId: null,
        isImportant: true,
        scheduledDate: today.toIsoString(),
      ),
      _task(
        't3',
        sectionId: 's-2',
        status: 'done',
        assigneeMemberId: 'other',
        isUrgent: true,
        deadline: today.subtractDays(1).toIsoString(),
      ),
    ];

    test('explicit statuses override default hide-closed gate', () {
      const cfg = ProjectFilterConfig(statuses: <TaskStatus>{TaskStatus.done});
      final res = cfg.apply(
        tasks,
        tagIdsByTask: const <String, Set<String>>{},
        today: today,
        autoUrgentDays: 2,
        showCompleted: false,
      );
      expect(res.map((t) => t.id), <String>['t3']);
    });

    test('OR within section & assignee families, AND across families', () {
      const cfg = ProjectFilterConfig(
        sectionIds: <String>{'s-1'},
        includeUnassignedSection: true,
        includeMine: true,
        includeUnassignedAssignee: true,
      );
      expect(cfg.activeFamilyCount, 2);
      final res = cfg.apply(
        tasks,
        tagIdsByTask: const <String, Set<String>>{},
        today: today,
        autoUrgentDays: 2,
        currentMemberId: 'me',
        showCompleted: true,
      );
      expect(res.map((t) => t.id).toSet(), <String>{'t1', 't2'});
    });

    test('reconcile drops stale section/member/tag IDs', () {
      const cfg = ProjectFilterConfig(
        sectionIds: <String>{'s-1', 'deleted-sec'},
        assigneeIds: <String>{'m-1', 'deleted-m'},
        tagIds: <String>{'tag-1', 'deleted-tag'},
      );
      final reconciled = cfg.reconcile(
        validSectionIds: <String>{'s-1'},
        validMemberIds: <String>{'m-1'},
        validTagIds: <String>{'tag-1'},
      );
      expect(reconciled.sectionIds, <String>{'s-1'});
      expect(reconciled.assigneeIds, <String>{'m-1'});
      expect(reconciled.tagIds, <String>{'tag-1'});
    });

    test('toJsonString / fromJsonString round-trips cleanly and handles null/invalid JSON', () {
      const cfg = ProjectFilterConfig(
        sectionIds: <String>{'s-1', 's-2'},
        includeUnassignedSection: true,
        assigneeIds: <String>{'m-1'},
        includeMine: true,
        includeUnassignedAssignee: true,
        creatorIds: <String>{'c-1'},
        statuses: <TaskStatus>{TaskStatus.todo, TaskStatus.done},
        isImportant: true,
        isUrgent: true,
        tagIds: <String>{'tag-1'},
        datePreset: ProjectDatePreset.week,
      );

      final restored = ProjectFilterConfig.fromJsonString(cfg.toJsonString());
      expect(restored.sectionIds, cfg.sectionIds);
      expect(restored.includeUnassignedSection, isTrue);
      expect(restored.assigneeIds, cfg.assigneeIds);
      expect(restored.includeMine, isTrue);
      expect(restored.includeUnassignedAssignee, isTrue);
      expect(restored.creatorIds, cfg.creatorIds);
      expect(restored.statuses, cfg.statuses);
      expect(restored.isImportant, isTrue);
      expect(restored.isUrgent, isTrue);
      expect(restored.tagIds, cfg.tagIds);
      expect(restored.datePreset, ProjectDatePreset.week);
      expect(restored.activeFamilyCount, 7);

      expect(
        ProjectFilterConfig.fromJsonString(null).hasActiveFilters,
        isFalse,
      );
      expect(
        ProjectFilterConfig.fromJsonString('{broken-json').hasActiveFilters,
        isFalse,
      );
    });
  });

  group('TaskSelectionController', () {
    test('toggle, range, selectAll (excluding events), and freeze guard', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(taskSelectionControllerProvider.notifier);

      // Simulate renderer passing visible IDs with eligibleIds excluding event 'e1'
      ctrl.setVisibleOrderedIds(
        <String>['a', 'e1', 'b', 'c', 'b'],
        eligibleIds: <String>{'a', 'b', 'c'},
      );
      expect(
        container.read(taskSelectionControllerProvider).visibleOrderedIds,
        <String>['a', 'b', 'c'],
      );

      // Toggle 'a' -> anchor 'a'
      ctrl.toggle('a');
      expect(container.read(taskSelectionControllerProvider).selectedOrder, <String>['a']);

      // Range to 'c' -> selects a, b, c
      ctrl.selectRange('c');
      expect(container.read(taskSelectionControllerProvider).selectedIds, <String>{'a', 'b', 'c'});

      // Toggle 'b' off
      ctrl.toggle('b');
      expect(container.read(taskSelectionControllerProvider).selectedIds, <String>{'a', 'c'});

      // SelectAll restores all eligible visible IDs (excludes 'e1')
      ctrl.selectAll();
      expect(container.read(taskSelectionControllerProvider).selectedIds, <String>{'a', 'b', 'c'});

      // Freeze protects active selection from toggle / range / selectAll / visible shrinking
      ctrl.setFrozen(true);
      ctrl.toggle('a');
      ctrl.selectRange('a');
      ctrl.setVisibleOrderedIds(<String>['a']);
      expect(container.read(taskSelectionControllerProvider).selectedCount, 3);

      // clear() explicitly clears selection and resets freeze
      ctrl.clear();
      expect(container.read(taskSelectionControllerProvider).isActive, isFalse);
      expect(container.read(taskSelectionControllerProvider).isFrozen, isFalse);
    });
  });
}
