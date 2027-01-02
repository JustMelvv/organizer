import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/tasks_screen.dart';
import 'package:personal_os/features/tasks/presentation/views/task_table_view.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_filter_panel.dart';

Task _mkTask(
  String id, {
  String? title,
  String? areaId,
  String? projectId = 'p-1',
  String? sectionId,
  String status = 'todo',
  bool isImportant = false,
  String? scheduledDate,
  String? deadline,
  String? sortOrder,
}) {
  return Task(
    id: id,
    title: title ?? 'Task $id',
    descriptionMd: null,
    areaId: areaId,
    projectId: projectId,
    sectionId: sectionId,
    status: status,
    isImportant: isImportant,
    isUrgent: false,
    suppressAutoUrgent: false,
    isEvent: false,
    scheduledDate: scheduledDate,
    scheduledTime: null,
    deadline: deadline,
    recurrenceJson: null,
    reminderOffsetsJson: null,
    linkedHabitId: null,
    assigneeMemberId: null,
    creatorMemberId: null,
    completedByMemberId: null,
    sortOrder: sortOrder ?? id,
    completedAt: status == 'done' ? 5000 : null,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
  );
}

Future<({AppDatabase db, SyncCoordinator sync, ProviderContainer container, Directory tempDir})>
    _createEnv() async {
  final tempDir = await Directory.systemTemp.createTemp('sections_filter_test_');
  final db = AppDatabase(NativeDatabase.memory());
  final sync = SyncCoordinator(
    db: db,
    spoolDirProvider: () async => tempDir,
  );
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      syncCoordinatorProvider.overrideWithValue(sync),
    ],
  );
  return (db: db, sync: sync, container: container, tempDir: tempDir);
}

Future<void> _disposeEnv(
  WidgetTester tester,
  ProviderContainer container,
  AppDatabase db,
  SyncCoordinator sync,
  Directory tempDir,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  sync.dispose();
  container.dispose();
  await tester.pump(Duration.zero);
  await tester.runAsync(() => db.close());
  try {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  } catch (_) {}
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('TaskDateSorter', () {
    test('sorts by earliest of scheduledDate and deadline, undated last', () {
      final tLate = _mkTask('late', scheduledDate: '2026-06-10', sortOrder: 'a');
      final tDeadlineFirst = _mkTask(
        'dl-first',
        scheduledDate: '2026-06-20',
        deadline: '2026-06-02',
        sortOrder: 'z',
      );
      final tScheduledFirst = _mkTask(
        'sched-first',
        scheduledDate: '2026-06-01',
        deadline: '2026-06-25',
        sortOrder: 'm',
      );
      final tNoDateB = _mkTask('no-b', sortOrder: 'b');
      final tNoDateA = _mkTask('no-a', sortOrder: 'a');

      final list = <Task>[
        tNoDateB,
        tLate,
        tDeadlineFirst,
        tNoDateA,
        tScheduledFirst,
      ]..sort(TaskDateSorter.compareByNearestDate);

      expect(
        list.map((t) => t.id).toList(),
        <String>['sched-first', 'dl-first', 'late', 'no-a', 'no-b'],
      );
    });
  });

  group('ProjectFilterConfig display toggles & AreaSectionHelper', () {
    test('defaults, hasDisplayOverrides, isDefault, and JSON round-trip', () {
      const def = ProjectFilterConfig.empty;
      expect(def.groupBySections, isTrue);
      expect(def.showEmptySections, isTrue);
      expect(def.hasDisplayOverrides, isFalse);
      expect(def.hasActiveFilters, isFalse);
      expect(def.isDefault, isTrue);

      final hiddenEmpty = def.copyWith(showEmptySections: false);
      expect(hiddenEmpty.hasActiveFilters, isFalse);
      expect(hiddenEmpty.hasDisplayOverrides, isTrue);
      expect(hiddenEmpty.isDefault, isFalse);

      final flat = def.copyWith(groupBySections: false, showEmptySections: false);
      final restored = ProjectFilterConfig.fromJsonString(flat.toJsonString());
      expect(restored, flat);
      expect(restored.groupBySections, isFalse);
      expect(restored.showEmptySections, isFalse);

      // Legacy JSON without new keys defaults to true.
      final legacy = ProjectFilterConfig.fromJsonString('{"isImportant":true}');
      expect(legacy.isImportant, isTrue);
      expect(legacy.groupBySections, isTrue);
      expect(legacy.showEmptySections, isTrue);
    });

    test('AreaSectionHelper resolves project sections, custom sections, and direct tasks', () {
      final tDirect = _mkTask('direct', areaId: 'a1', projectId: null);
      final tCustom = _mkTask(
        'custom',
        areaId: 'a1',
        projectId: null,
        sectionId: 'cs-1',
      );
      final tProj = _mkTask(
        'proj',
        areaId: 'a1',
        projectId: 'p-1',
        sectionId: 'cs-1',
      );

      final validProjects = <String>{'p-1'};
      final validCustom = <String>{'cs-1'};

      expect(
        AreaSectionHelper.resolveTaskSectionId(
          tDirect,
          validProjectIds: validProjects,
          validCustomSectionIds: validCustom,
        ),
        isNull,
      );
      expect(
        AreaSectionHelper.resolveTaskSectionId(
          tCustom,
          validProjectIds: validProjects,
          validCustomSectionIds: validCustom,
        ),
        'cs-1',
      );
      expect(
        AreaSectionHelper.resolveTaskSectionId(
          tProj,
          validProjectIds: validProjects,
          validCustomSectionIds: validCustom,
        ),
        AreaSectionHelper.projectSectionId('p-1'),
      );

      final filter = ProjectFilterConfig(
        sectionIds: <String>{AreaSectionHelper.projectSectionId('p-1')},
      );
      final matched = filter.apply(
        <Task>[tDirect, tCustom, tProj],
        tagIdsByTask: const <String, Set<String>>{},
        today: LocalDate(2026, 6, 1),
        autoUrgentDays: 2,
        sectionIdResolver: (t) => AreaSectionHelper.resolveTaskSectionId(
          t,
          validProjectIds: validProjects,
          validCustomSectionIds: validCustom,
        ),
      );
      expect(matched.map((t) => t.id), <String>['proj']);
    });

    test('deleteArea soft-deletes custom area sections and clears task sectionId', () async {
      final env = await _createEnv();
      try {
        final repo = TaskRepository(db: env.db, sync: env.sync);
        final areaId = await repo.createArea(name: 'Работа');
        final secId = await repo.createSection(
          projectId: AreaSectionHelper.scopeKeyForArea(areaId),
          name: 'Рутина',
        );
        final taskId = await repo.createTask(
          title: 'Планёрка',
          areaId: areaId,
          sectionId: secId,
        );

        await repo.deleteArea(areaId);

        final sec = await (env.db.select(env.db.sections)
              ..where((s) => s.id.equals(secId)))
            .getSingle();
        expect(sec.deletedAt, isNotNull);

        final task = await (env.db.select(env.db.tasks)
              ..where((t) => t.id.equals(taskId)))
            .getSingle();
        expect(task.areaId, isNull);
        expect(task.sectionId, isNull);
      } finally {
        env.container.dispose();
        await env.db.close();
        try {
          if (env.tempDir.existsSync()) env.tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });
  });

  group('ProjectFilterPanel display toggles', () {
    testWidgets('toggles groupBySections and showEmptySections, hides empty Секции chips', (tester) async {
      tester.view.physicalSize = const Size(600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ProjectFilterConfig? applied;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: ProjectFilterPanel(
              isSheet: false,
              initialConfig: ProjectFilterConfig.empty,
              projectSections: const <Section>[],
              tags: const <Tag>[],
              projectTasks: const <Task>[],
              tagIdsByTask: const <String, Set<String>>{},
              today: LocalDate(2026, 6, 1),
              autoUrgentDays: 2,
              showCompleted: false,
              isMultiwork: false,
              members: const <ProjectMemberModel>[],
              accessEvaluator: const MultiworkAccessEvaluator.solo(),
              onApply: (next) => applied = next,
              onCancel: () {},
            ),
          ),
        ),
      );

      expect(find.text('Отображение'), findsOneWidget);
      expect(find.text('Отображать по секциям'), findsOneWidget);
      expect(find.text('Показывать пустые секции'), findsOneWidget);
      // No sections exist -> no pointless "Без секции" chip family.
      expect(find.text('Секции'), findsNothing);
      expect(find.text('Без секции'), findsNothing);

      final showEmptyFinder = find.byKey(
        const ValueKey<String>('filter_toggle_show_empty_sections'),
      );
      await tester.scrollUntilVisible(showEmptyFinder, 120);
      await tester.tap(showEmptyFinder);
      await tester.pump();
      final groupBySecFinder = find.byKey(
        const ValueKey<String>('filter_toggle_group_by_sections'),
      );
      await tester.ensureVisible(groupBySecFinder);
      await tester.tap(groupBySecFinder);
      await tester.pump();
      await tester.tap(find.text('Показать 0'));
      await tester.pump();

      expect(applied, isNotNull);
      expect(applied!.showEmptySections, isFalse);
      expect(applied!.groupBySections, isFalse);
    });
  });

  group('TasksScreen project & area sections', () {
    testWidgets(
      'project list hides "Без секции", sorts inside sections by nearest date, and respects display toggles',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final projId = await tester.runAsync(
            () => repo.createProject(name: 'Релиз'),
          );
          final secActiveId = await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Бэкенд'),
          );
          await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Пустая секция'),
          );

          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Безсекции задача',
              projectId: projId,
              scheduledDate: LocalDate(2026, 6, 5),
            );
            await repo.createTask(
              title: 'Поздняя задача',
              projectId: projId,
              sectionId: secActiveId,
              scheduledDate: LocalDate(2026, 6, 20),
            );
            await repo.createTask(
              title: 'Ранняя задача',
              projectId: projId,
              sectionId: secActiveId,
              scheduledDate: LocalDate(2026, 6, 1),
            );
            await repo.createTask(
              title: 'Задача без даты',
              projectId: projId,
              sectionId: secActiveId,
            );
          });

          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(projId!));
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.list);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: const Scaffold(body: TasksScreen()),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          expect(find.text('Без секции'), findsNothing);
          final unsecY = tester.getTopLeft(find.text('Безсекции задача')).dy;
          final secHdrY = tester.getTopLeft(find.text('Бэкенд')).dy;
          expect(unsecY, lessThan(secHdrY));
          expect(find.text('Пустая секция'), findsOneWidget);
          final earlyY = tester.getTopLeft(find.text('Ранняя задача')).dy;
          final lateY = tester.getTopLeft(find.text('Поздняя задача')).dy;
          final noDateY = tester.getTopLeft(find.text('Задача без даты')).dy;
          expect(earlyY, lessThan(lateY));
          expect(lateY, lessThan(noDateY));

          // Turn off showEmptySections -> empty section disappears.
          await tester.runAsync(
            () => env.container.read(projectFiltersProvider.notifier).setFor(
                  projId,
                  const ProjectFilterConfig(showEmptySections: false),
                ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Пустая секция'), findsNothing);
          expect(find.text('Бэкенд'), findsOneWidget);

          // Turn off groupBySections -> flat list, no section headers.
          await tester.runAsync(
            () => env.container.read(projectFiltersProvider.notifier).setFor(
                  projId,
                  const ProjectFilterConfig(groupBySections: false),
                ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Бэкенд'), findsNothing);
          expect(find.text('Пустая секция'), findsNothing);
          expect(find.text('Ранняя задача'), findsOneWidget);
          expect(find.text('Безсекции задача'), findsOneWidget);
        } finally {
          await _disposeEnv(tester, env.container, env.db, env.sync, env.tempDir);
        }
      },
    );

    testWidgets(
      'area list displays nested projects as default sections, direct tasks first with no "Без секции", and custom area sections',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final areaId = await tester.runAsync(
            () => repo.createArea(name: 'Здоровье'),
          );
          final projA = await tester.runAsync(
            () => repo.createProject(name: 'Спорт', areaId: areaId),
          );
          await tester.runAsync(
            () => repo.createProject(name: 'Пустой проект', areaId: areaId),
          );
          final customSec = await tester.runAsync(
            () => repo.createSection(
              projectId: AreaSectionHelper.scopeKeyForArea(areaId!),
              name: 'Анализы',
            ),
          );

          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Прямая задача сферы',
              areaId: areaId,
            );
            await repo.createTask(
              title: 'Пробежка',
              areaId: areaId,
              projectId: projA,
              scheduledDate: LocalDate(2026, 6, 2),
            );
            await repo.createTask(
              title: 'Записаться к врачу',
              areaId: areaId,
              sectionId: customSec,
            );
          });

          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.area(areaId!));
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.list);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: const Scaffold(body: TasksScreen()),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          final sportSecKey = find.byKey(
            ValueKey<String>(
              'area_sec_hdr_${areaId}_${AreaSectionHelper.projectSectionId(projA!)}',
            ),
          );
          final customSecKey = find.byKey(
            ValueKey<String>('area_sec_hdr_${areaId}_${customSec!}'),
          );
          expect(find.text('Без секции'), findsNothing);
          expect(find.text('Прямая задача сферы'), findsOneWidget);
          expect(sportSecKey, findsOneWidget);
          expect(find.text('Пустой проект'), findsOneWidget);
          expect(customSecKey, findsOneWidget);

          final directY = tester.getTopLeft(find.text('Прямая задача сферы')).dy;
          final projY = tester.getTopLeft(sportSecKey).dy;
          final customY = tester.getTopLeft(customSecKey).dy;
          expect(directY, lessThan(projY));
          expect(projY, lessThan(customY));

          // Hide empty sections -> empty nested project disappears.
          await tester.runAsync(
            () => env.container.read(areaFiltersProvider.notifier).setFor(
                  areaId,
                  const ProjectFilterConfig(showEmptySections: false),
                ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Пустой проект'), findsNothing);
          expect(sportSecKey, findsOneWidget);
          expect(customSecKey, findsOneWidget);
        } finally {
          await _disposeEnv(tester, env.container, env.db, env.sync, env.tempDir);
        }
      },
    );
  });

  group('TaskTableView unified filtering & section grouping', () {
    testWidgets(
      'project scope ignores stale table filters, uses projectFilter, and groups by section without "Без секции"',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final projId = await tester.runAsync(
            () => repo.createProject(name: 'Органайзер'),
          );
          final secId = await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Фронтенд'),
          );
          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Общая задача',
              projectId: projId,
              isImportant: false,
            );
            await repo.createTask(
              title: 'Важная из секции',
              projectId: projId,
              sectionId: secId,
              isImportant: true,
              scheduledDate: LocalDate(2026, 6, 3),
            );
            await repo.createTask(
              title: 'Обычная из секции',
              projectId: projId,
              sectionId: secId,
              isImportant: false,
              scheduledDate: LocalDate(2026, 6, 1),
            );
          });

          // Stale divergent table filter (isImportant: true) MUST NOT apply in project scope!
          env.container.read(uiPrefsProvider.notifier).setTableFilterState(
                config: const TaskFilterConfig(
                  isImportant: true,
                  groupBy: TaskGroupBy.section,
                ),
                activeSavedFilterId: null,
                filtersExpanded: false,
              );

          final projects = await tester.runAsync(() => env.db.select(env.db.projects).get());
          final sections = await tester.runAsync(() => env.db.select(env.db.sections).get());
          final tasks = await tester.runAsync(() => env.db.select(env.db.tasks).get());

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: TaskTableView(
                    allTasks: tasks!,
                    areas: const <Area>[],
                    projects: projects!,
                    tags: const <Tag>[],
                    areaById: const <String, Area>{},
                    projectById: <String, Project>{
                      for (final p in projects) p.id: p,
                    },
                    tagsByTask: const <String, List<Tag>>{},
                    tagIdsByTask: const <String, Set<String>>{},
                    today: LocalDate(2026, 6, 1),
                    autoUrgentDays: 2,
                    selectedTaskId: null,
                    projectScopeId: projId,
                    sections: sections!,
                    isDesktop: true,
                    onOpenTask: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          // All 3 tasks visible despite stale tableFilterConfig.isImportant == true.
          expect(find.text('Общая задача'), findsOneWidget);
          expect(find.text('Важная из секции'), findsOneWidget);
          expect(find.text('Обычная из секции'), findsOneWidget);
          // No "Без секции" header and no divergent narrowing banner.
          expect(find.text('Без секции'), findsNothing);
          expect(find.textContaining('дополнительно сужают'), findsNothing);
          // Section header rendered with count.
          expect(find.text('Фронтенд · 2'), findsOneWidget);

          // Unsectioned task rendered before section header.
          expect(
            tester.getTopLeft(find.text('Общая задача')).dy,
            lessThan(tester.getTopLeft(find.text('Фронтенд · 2')).dy),
          );

          // Inside section, earliest date task comes first.
          expect(
            tester.getTopLeft(find.text('Обычная из секции')).dy,
            lessThan(tester.getTopLeft(find.text('Важная из секции')).dy),
          );

          // Setting unified projectFilter applies immediately to Table too!
          await tester.runAsync(
            () => env.container.read(projectFiltersProvider.notifier).setFor(
                  projId!,
                  const ProjectFilterConfig(isImportant: true),
                ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Важная из секции'), findsOneWidget);
          expect(find.text('Общая задача'), findsNothing);
          expect(find.text('Обычная из секции'), findsNothing);
        } finally {
          await _disposeEnv(tester, env.container, env.db, env.sync, env.tempDir);
        }
      },
    );

    testWidgets(
      'area scope groups by nested project sections and custom area sections without "Без секции"',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final areaId = await tester.runAsync(
            () => repo.createArea(name: 'Учеба'),
          );
          final projId = await tester.runAsync(
            () => repo.createProject(name: 'Курс Dart', areaId: areaId),
          );
          final customSec = await tester.runAsync(
            () => repo.createSection(
              projectId: AreaSectionHelper.scopeKeyForArea(areaId!),
              name: 'Конспекты',
            ),
          );
          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Прямая задача',
              areaId: areaId,
            );
            await repo.createTask(
              title: 'Лекция 1',
              areaId: areaId,
              projectId: projId,
            );
            await repo.createTask(
              title: 'Выписать тезисы',
              areaId: areaId,
              sectionId: customSec,
            );
          });

          env.container.read(uiPrefsProvider.notifier).setTableFilterState(
                config: const TaskFilterConfig(groupBy: TaskGroupBy.section),
                activeSavedFilterId: null,
                filtersExpanded: false,
              );

          final areas = await tester.runAsync(() => env.db.select(env.db.areas).get());
          final projects = await tester.runAsync(() => env.db.select(env.db.projects).get());
          final sections = await tester.runAsync(() => env.db.select(env.db.sections).get());
          final tasks = await tester.runAsync(() => env.db.select(env.db.tasks).get());

          final areaScopeKey = AreaSectionHelper.scopeKeyForArea(areaId!);
          final orderedAreaSections = <Section>[
            for (final p in projects!.where((p) => p.areaId == areaId))
              Section(
                id: AreaSectionHelper.projectSectionId(p.id),
                projectId: areaScopeKey,
                name: p.name,
                sortOrder: p.sortOrder,
                createdAt: p.createdAt,
                deletedAt: null,
              ),
            for (final s in sections!.where((s) => s.projectId == areaScopeKey))
              s,
          ];

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: TaskTableView(
                    allTasks: tasks!,
                    areas: areas!,
                    projects: projects,
                    tags: const <Tag>[],
                    areaById: <String, Area>{
                      for (final a in areas) a.id: a,
                    },
                    projectById: <String, Project>{
                      for (final p in projects) p.id: p,
                    },
                    tagsByTask: const <String, List<Tag>>{},
                    tagIdsByTask: const <String, Set<String>>{},
                    today: LocalDate(2026, 6, 1),
                    autoUrgentDays: 2,
                    selectedTaskId: null,
                    areaScopeId: areaId,
                    sections: orderedAreaSections,
                    preserveSectionOrder: true,
                    isDesktop: true,
                    onOpenTask: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();

          expect(find.text('Без секции'), findsNothing);
          expect(find.text('Прямая задача'), findsOneWidget);
          expect(find.text('Курс Dart · 1'), findsOneWidget);
          expect(find.text('Конспекты · 1'), findsOneWidget);

          final directY = tester.getTopLeft(find.text('Прямая задача')).dy;
          final projHdrY = tester.getTopLeft(find.text('Курс Dart · 1')).dy;
          final customHdrY = tester.getTopLeft(find.text('Конспекты · 1')).dy;
          expect(directY, lessThan(projHdrY));
          expect(projHdrY, lessThan(customHdrY));
        } finally {
          await _disposeEnv(tester, env.container, env.db, env.sync, env.tempDir);
        }
      },
    );
  });
}
