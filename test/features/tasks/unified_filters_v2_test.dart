import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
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
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/tasks_screen.dart';
import 'package:personal_os/features/tasks/presentation/views/task_table_view.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_area_dialogs.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_filter_panel.dart';

Future<
    ({
      AppDatabase db,
      SyncCoordinator sync,
      ProviderContainer container,
      Directory tempDir,
    })> _createEnv() async {
  final tempDir = await Directory.systemTemp.createTemp('unified_filters_v2_');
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
  ({
    AppDatabase db,
    SyncCoordinator sync,
    ProviderContainer container,
    Directory tempDir,
  }) env,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await env.sync.dispose();
  env.container.dispose();
  await tester.pump(Duration.zero);
  await tester.runAsync(() => env.db.close());
  try {
    if (env.tempDir.existsSync()) env.tempDir.deleteSync(recursive: true);
  } catch (_) {}
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('ProjectFilterConfig new fields (showCompleted, groupByDate, areas/projects)', () {
    test('defaults, display overrides, equality, and JSON round-trip', () {
      const def = ProjectFilterConfig.empty;
      expect(def.showCompleted, isFalse);
      expect(def.groupByDate, isTrue);
      expect(def.areaIds, isEmpty);
      expect(def.includeUnassignedArea, isFalse);
      expect(def.projectIds, isEmpty);
      expect(def.hasDisplayOverrides, isFalse);
      expect(def.isDefault, isTrue);

      final custom = def.copyWith(
        showCompleted: true,
        groupByDate: false,
        areaIds: const <String>{'a-1'},
        includeUnassignedArea: true,
        projectIds: const <String>{'p-1'},
      );
      expect(custom.hasDisplayOverrides, isTrue);
      expect(custom.isDefault, isFalse);
      expect(custom.activeFamilyCount, 2);

      final restored = ProjectFilterConfig.fromJsonString(custom.toJsonString());
      expect(restored, custom);
      expect(restored.showCompleted, isTrue);
      expect(restored.groupByDate, isFalse);
      expect(restored.areaIds, const <String>{'a-1'});
      expect(restored.includeUnassignedArea, isTrue);
      expect(restored.projectIds, const <String>{'p-1'});

      // Legacy JSON defaults groupByDate to true and showCompleted to false.
      final legacy = ProjectFilterConfig.fromJsonString('{"isUrgent":true}');
      expect(legacy.groupByDate, isTrue);
      expect(legacy.showCompleted, isFalse);
      expect(legacy.isUrgent, isTrue);
    });

    test('TaskFilterConfig round-trips unifiedFilter and converts legacy presets', () {
      const unified = ProjectFilterConfig(
        statuses: <TaskStatus>{TaskStatus.inProgress},
        isImportant: true,
        areaIds: <String>{'a-work'},
        showCompleted: true,
        groupByDate: false,
      );
      const preset = TaskFilterConfig(
        searchQuery: 'релиз',
        groupBy: TaskGroupBy.status,
        sortBy: TaskSortBy.title,
        sortAscending: false,
        unifiedFilter: unified,
      );
      final decoded = TaskFilterConfig.fromJsonString(preset.toJsonString());
      expect(decoded.unifiedFilter, unified);
      expect(decoded.toUnifiedFilter(), unified);
      expect(decoded.searchQuery, 'релиз');
      expect(decoded.groupBy, TaskGroupBy.status);
      expect(decoded.sortBy, TaskSortBy.title);
      expect(decoded.sortAscending, isFalse);

      // Legacy preset without unifiedFilter migrates cleanly.
      const legacy = TaskFilterConfig(
        statuses: <TaskStatus>{TaskStatus.done},
        areaIds: <String>{'a-1'},
        includeUnassignedArea: true,
        projectIds: <String>{'p-1'},
        tagIds: <String>{'t-1'},
        isImportant: true,
        isEffectiveUrgent: true,
        showCompleted: true,
      );
      final migrated =
          TaskFilterConfig.fromJsonString(legacy.toJsonString()).toUnifiedFilter();
      expect(migrated.statuses, const <TaskStatus>{TaskStatus.done});
      expect(migrated.areaIds, const <String>{'a-1'});
      expect(migrated.includeUnassignedArea, isTrue);
      expect(migrated.projectIds, const <String>{'p-1'});
      expect(migrated.tagIds, const <String>{'t-1'});
      expect(migrated.isImportant, isTrue);
      expect(migrated.isUrgent, isTrue);
      expect(migrated.showCompleted, isTrue);
    });
  });

  group('TaskTableView unified filters & saved presets (general scope)', () {
    testWidgets(
      'general scope has no table filter button, ignores stale table filters, and applies unified scope filters',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          await tester.runAsync(() async {
            await repo.createTask(title: 'Важная задача', isImportant: true);
            await repo.createTask(title: 'Обычная задача', isImportant: false);
            final doneId = await repo.createTask(title: 'Готовая задача');
            final doneTask = await (env.db.select(env.db.tasks)
                  ..where((t) => t.id.equals(doneId)))
                .getSingle();
            await repo.toggleTaskCompletion(doneTask, today: LocalDate.today());
          });

          // Stale table-only filter MUST NOT apply even in general ('all') scope.
          env.container.read(uiPrefsProvider.notifier).setTableFilterState(
                config: const TaskFilterConfig(
                  isImportant: true,
                  groupBy: TaskGroupBy.none,
                ),
                activeSavedFilterId: null,
                filtersExpanded: true,
              );

          final tasks = await tester.runAsync(
            () => env.db.select(env.db.tasks).get(),
          );

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: TaskTableView(
                    allTasks: tasks!,
                    areas: const <Area>[],
                    projects: const <Project>[],
                    tags: const <Tag>[],
                    areaById: const <String, Area>{},
                    projectById: const <String, Project>{},
                    tagsByTask: const <String, List<Tag>>{},
                    tagIdsByTask: const <String, Set<String>>{},
                    today: LocalDate.today(),
                    autoUrgentDays: 2,
                    selectedTaskId: null,
                    generalScopeKey: 'all',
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

          // No separate table filter controls exist.
          expect(find.byIcon(Icons.filter_list_rounded), findsNothing);
          expect(find.text('Статусы:'), findsNothing);
          expect(find.text('Сферы:'), findsNothing);

          // Both open tasks visible; completed hidden by default.
          expect(find.text('Важная задача'), findsOneWidget);
          expect(find.text('Обычная задача'), findsOneWidget);
          expect(find.text('Готовая задача'), findsNothing);

          // Unified generalScope filter applies immediately (including showCompleted).
          await tester.runAsync(
            () => env.container
                .read(generalScopeFiltersProvider.notifier)
                .setFor(
                  'all',
                  const ProjectFilterConfig(
                    isImportant: true,
                    showCompleted: true,
                  ),
                ),
          );
          await tester.pump();
          expect(find.text('Важная задача'), findsOneWidget);
          expect(find.text('Обычная задача'), findsNothing);
          expect(find.text('Готовая задача'), findsNothing);

          // Clearing isImportant while keeping showCompleted reveals completed task too.
          await tester.runAsync(
            () => env.container
                .read(generalScopeFiltersProvider.notifier)
                .setFor('all', const ProjectFilterConfig(showCompleted: true)),
          );
          await tester.pump();
          expect(find.text('Важная задача'), findsOneWidget);
          expect(find.text('Обычная задача'), findsOneWidget);
          expect(find.text('Готовая задача'), findsOneWidget);

          // Inbox scope keeps its own independent filter config.
          expect(
            env.container.read(generalScopeFilterForProvider('inbox')),
            ProjectFilterConfig.empty,
          );
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );

    testWidgets(
      'saving and loading a table preset saves and restores unified top-right filters',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          await tester.runAsync(() async {
            await repo.createTask(title: 'Важная альфа', isImportant: true);
            await repo.createTask(title: 'Обычная бета', isImportant: false);
          });

          await tester.runAsync(
            () => env.container
                .read(generalScopeFiltersProvider.notifier)
                .setFor('all', const ProjectFilterConfig(isImportant: true)),
          );

          final tasks = await tester.runAsync(
            () => env.db.select(env.db.tasks).get(),
          );

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: TaskTableView(
                    allTasks: tasks!,
                    areas: const <Area>[],
                    projects: const <Project>[],
                    tags: const <Tag>[],
                    areaById: const <String, Area>{},
                    projectById: const <String, Project>{},
                    tagsByTask: const <String, List<Tag>>{},
                    tagIdsByTask: const <String, Set<String>>{},
                    today: LocalDate.today(),
                    autoUrgentDays: 2,
                    selectedTaskId: null,
                    generalScopeKey: 'all',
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

          // Open saved views menu and save current view.
          await tester.tap(find.text('Сохранённые виды'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Сохранить текущий вид…'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextField, 'Например: Важные на этой неделе'),
            'Только важные',
          );
          await tester.tap(find.text('Сохранить'));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pumpAndSettle();

          // Reset unified filter -> both tasks visible.
          await tester.runAsync(
            () => env.container
                .read(generalScopeFiltersProvider.notifier)
                .resetFor('all'),
          );
          await tester.pump();
          expect(find.text('Важная альфа'), findsOneWidget);
          expect(find.text('Обычная бета'), findsOneWidget);

          // Apply saved preset -> restores unified isImportant filter!
          await tester.tap(find.text('Только важные').first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Только важные').last);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pumpAndSettle();

          expect(
            env.container.read(generalScopeFilterForProvider('all')).isImportant,
            isTrue,
          );
          expect(find.text('Важная альфа'), findsOneWidget);
          expect(find.text('Обычная бета'), findsNothing);
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );
  });

  group('Project date grouping, showCompleted in filters & removed from 3-dots', () {
    testWidgets(
      'project list groups by date without "Без даты" header, toggles off cleanly, shows completed across views, and removes toggle from 3-dots menu',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final today = LocalDate.today();
          final tomorrow = today.addDays(1);
          final projId = (await tester.runAsync(
            () => repo.createProject(name: 'Релиз v2'),
          ))!;
          final secId = (await tester.runAsync(
            () => repo.createSection(projectId: projId, name: 'Основное'),
          ))!;

          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Задача сегодня',
              projectId: projId,
              sectionId: secId,
              scheduledDate: today,
            );
            await repo.createTask(
              title: 'Задача завтра',
              projectId: projId,
              sectionId: secId,
              scheduledDate: tomorrow,
            );
            await repo.createTask(
              title: 'Задача без срока',
              projectId: projId,
              sectionId: secId,
            );
            final doneId = await repo.createTask(
              title: 'Завершённая в проекте',
              projectId: projId,
              sectionId: secId,
              scheduledDate: today,
            );
            final doneTask = await (env.db.select(env.db.tasks)
                  ..where((t) => t.id.equals(doneId)))
                .getSingle();
            await repo.toggleTaskCompletion(doneTask, today: today);
          });

          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(projId));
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
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          // Dated headers appear in project list by default; undated tasks have NO header.
          expect(find.text(today.formatFullRussian()), findsOneWidget);
          expect(find.text(tomorrow.formatFullRussian()), findsOneWidget);
          expect(find.text('Без даты'), findsNothing);
          expect(find.text('Задача без срока'), findsOneWidget);
          // Completed task hidden by default.
          expect(find.text('Завершённая в проекте'), findsNothing);

          // 3-dots menu opens and omits 'Показывать готовые', 'По секциям', and solo 'Уведомления…'.
          await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('Новая секция'), findsOneWidget);
          expect(find.text('Показывать готовые'), findsNothing);
          expect(find.text('По секциям'), findsNothing);
          expect(find.text('Уведомления…'), findsNothing);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          // Turn ON showCompleted and turn OFF groupByDate via project filter.
          await tester.runAsync(
            () => env.container.read(projectFiltersProvider.notifier).setFor(
                  projId,
                  const ProjectFilterConfig(
                    showCompleted: true,
                    groupByDate: false,
                  ),
                ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          // Date headers gone; completed task visible in List!
          expect(find.text(today.formatFullRussian()), findsNothing);
          expect(find.text('Без даты'), findsNothing);
          expect(find.text('Завершённая в проекте'), findsOneWidget);

          // Also visible in Kanban!
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.kanban);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Завершённая в проекте'), findsOneWidget);

          // Also visible in Calendar!
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.calendar);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Завершённая в проекте'), findsOneWidget);

          // Also visible in Table!
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.table);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          expect(find.text('Завершённая в проекте'), findsOneWidget);
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );

    testWidgets(
      'ProjectFilterPanel shows showCompleted & groupByDate switches and updates live match count',
      (tester) async {
        final doneTask = Task(
          id: 'done-1',
          title: 'Готово',
          descriptionMd: null,
          areaId: null,
          projectId: 'p-1',
          sectionId: null,
          status: 'done',
          isImportant: false,
          isUrgent: false,
          suppressAutoUrgent: false,
          isEvent: false,
          scheduledDate: null,
          scheduledTime: null,
          deadline: null,
          recurrenceJson: null,
          reminderOffsetsJson: null,
          linkedHabitId: null,
          assigneeMemberId: null,
          creatorMemberId: null,
          completedByMemberId: null,
          sortOrder: 'a',
          completedAt: 5000,
          createdAt: 1000,
          updatedAt: 1000,
          deletedAt: null,
        );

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
                projectTasks: <Task>[doneTask],
                tagIdsByTask: const <String, Set<String>>{},
                today: LocalDate(2026, 6, 1),
                autoUrgentDays: 2,
                isMultiwork: false,
                members: const <ProjectMemberModel>[],
                accessEvaluator: const MultiworkAccessEvaluator.solo(),
                onApply: (next) => applied = next,
                onCancel: () {},
              ),
            ),
          ),
        );

        expect(find.text('Показывать готовые'), findsOneWidget);
        expect(find.text('Группировать по датам'), findsOneWidget);
        expect(find.text('Показать 0'), findsOneWidget);

        final showCompletedFinder = find.byKey(
          const ValueKey<String>('filter_toggle_show_completed'),
        );
        await tester.scrollUntilVisible(showCompletedFinder, 120);
        await tester.tap(showCompletedFinder);
        await tester.pump();
        expect(find.text('Показать 1'), findsOneWidget);

        final groupByDateFinder = find.byKey(
          const ValueKey<String>('filter_toggle_group_by_date'),
        );
        await tester.scrollUntilVisible(groupByDateFinder, 120);
        await tester.tap(groupByDateFinder);
        await tester.pump();
        await tester.tap(find.text('Показать 1'));
        await tester.pump();

        expect(applied, isNotNull);
        expect(applied!.showCompleted, isTrue);
        expect(applied!.groupByDate, isFalse);
      },
    );

    testWidgets(
      'mobile filter bottom sheet respects viewPadding.top even when padding.top is stripped to 0',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const viewTopInset = 52.0;
        final link = LayerLink();
        final sections = <Section>[
          for (var i = 0; i < 12; i++)
            Section(
              id: 'sec-$i',
              projectId: 'p-1',
              name: 'Секция $i',
              sortOrder: i.toString().padLeft(2, '0'),
              createdAt: 1000,
              deletedAt: null,
            ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                padding: EdgeInsets.zero, // stripped by ancestor SafeArea
                viewPadding: EdgeInsets.only(top: viewTopInset, bottom: 34),
              ),
              child: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (ctx) => TextButton(
                      onPressed: () {
                        showProjectFilterPanel(
                          context: ctx,
                          layerLink: link,
                          isDesktop: false,
                          initialConfig: ProjectFilterConfig.empty,
                          projectSections: sections,
                          tags: const <Tag>[],
                          projectTasks: const <Task>[],
                          tagIdsByTask: const <String, Set<String>>{},
                          today: LocalDate(2026, 6, 1),
                          autoUrgentDays: 2,
                          isMultiwork: false,
                          members: const <ProjectMemberModel>[],
                          accessEvaluator: const MultiworkAccessEvaluator.solo(),
                        );
                      },
                      child: const Text('Открыть'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Открыть'));
        await tester.pumpAndSettle();

        final panelTop = tester.getTopLeft(find.byType(ProjectFilterPanel)).dy;
        final headerTop = tester.getTopLeft(find.text('Фильтры')).dy;
        expect(panelTop, greaterThanOrEqualTo(viewTopInset + 16.0));
        expect(headerTop, greaterThanOrEqualTo(viewTopInset + 40.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Wave 4 targeted filter & menu fixes', () {
    testWidgets(
      'general "all" list omits "Без даты" header while keeping dated headers and undated tasks',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final today = LocalDate.today();
          await tester.runAsync(() async {
            await repo.createTask(title: 'С датой', scheduledDate: today);
            await repo.createTask(title: 'Без срока задача');
          });

          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(const TaskListScope.all());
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
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          expect(find.text(today.formatFullRussian()), findsOneWidget);
          expect(find.text('Без даты'), findsNothing);
          expect(find.text('Без срока задача'), findsOneWidget);
          expect(
            tester.getTopLeft(find.text('С датой')).dy,
            lessThan(tester.getTopLeft(find.text('Без срока задача')).dy),
          );
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );

    testWidgets(
      'project notifications shown only for multiwork in 3-dots menu & ProjectSettingsDialog; Kanban 3-dots omits По секциям and Filters controls kanbanGrouping',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final soloId = (await tester.runAsync(
            () => repo.createProject(name: 'Личный проект'),
          ))!;
          final mwId = (await tester.runAsync(
            () => repo.createProject(name: 'Командный проект'),
          ))!;
          await tester.runAsync(() async {
            await (env.db.update(env.db.projects)
                  ..where((p) => p.id.equals(mwId)))
                .write(const ProjectsCompanion(isMultiwork: Value(true)));
          });

          // 1. Multiwork project shows 'Уведомления…' in 3-dots menu,
          //    and in Kanban view 3-dots omits 'По секциям'.
          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(mwId));
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.kanban);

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
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('Уведомления…'), findsOneWidget);
          expect(find.text('По секциям'), findsNothing);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          // Open Filters in Kanban -> toggle 'Отображать по секциям' -> updates kanbanGrouping
          // without clobbering list view's groupBySections.
          expect(
            env.container.read(uiPrefsProvider).kanbanGrouping,
            'byStatus',
          );
          await tester.tap(find.byIcon(Icons.tune_rounded).first);
          await tester.pumpAndSettle();
          final sectionToggle = find.byKey(
            const ValueKey<String>('filter_toggle_group_by_sections'),
          );
          await tester.scrollUntilVisible(
            sectionToggle,
            120,
            scrollable: find.descendant(
              of: find.byType(ProjectFilterPanel),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.ensureVisible(sectionToggle);
          await tester.pumpAndSettle();
          await tester.tap(sectionToggle);
          await tester.pump();
          await tester.tap(find.textContaining('Показать '));
          await tester.pumpAndSettle();
          expect(
            env.container.read(uiPrefsProvider).kanbanGrouping,
            'bySection',
          );
          expect(
            env.container.read(projectFilterForProvider(mwId)).groupBySections,
            isTrue,
          );

          // 2. ProjectSettingsDialog: solo hides 'Уведомления проекта', multiwork shows it.
          final soloProject = await tester.runAsync(
            () => (env.db.select(env.db.projects)
                  ..where((p) => p.id.equals(soloId)))
                .getSingle(),
          );
          final mwProject = await tester.runAsync(
            () => (env.db.select(env.db.projects)
                  ..where((p) => p.id.equals(mwId)))
                .getSingle(),
          );

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: ProjectSettingsDialog(
                    project: soloProject!,
                    areas: const <Area>[],
                    onSubmit: (_, _, _) async {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Уведомления проекта'), findsNothing);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: Scaffold(
                  body: ProjectSettingsDialog(
                    project: mwProject!,
                    areas: const <Area>[],
                    onSubmit: (_, _, _) async {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Уведомления проекта'), findsOneWidget);
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );

    testWidgets(
      'Table filters hide groupByDate and groupBySections; table grouping stays independent from projectFilter',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final projId = (await tester.runAsync(
            () => repo.createProject(name: 'Табличный проект'),
          ))!;
          final secId = (await tester.runAsync(
            () => repo.createSection(projectId: projId, name: 'Секция А'),
          ))!;
          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Задача 1',
              projectId: projId,
              sectionId: secId,
            );
          });

          env.container
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(projId));
          env.container
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.table);

          // Project list has groupBySections: true (default).
          expect(
            env.container.read(projectFilterForProvider(projId)).groupBySections,
            isTrue,
          );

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
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          // Open Filters from Table mode: no date or section grouping toggles.
          await tester.tap(find.byIcon(Icons.tune_rounded).first);
          await tester.pumpAndSettle();
          expect(find.text('Показывать готовые'), findsOneWidget);
          expect(find.text('Показывать пустые секции'), findsOneWidget);
          expect(find.text('Группировать по датам'), findsNothing);
          expect(find.text('Отображать по секциям'), findsNothing);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();

          // Table starts ungrouped (TaskGroupBy.none) despite projectFilter.groupBySections == true.
          expect(find.text('Секция А · 1'), findsNothing);

          // Change table grouping to "По секции" -> groups table, does NOT mutate projectFilter.
          await tester.runAsync(
            () => env.container.read(projectFiltersProvider.notifier).setFor(
                  projId,
                  const ProjectFilterConfig(groupBySections: false),
                ),
          );
          await tester.tap(find.byTooltip('Группировка: Без группировки'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('По секции').last);
          await tester.pumpAndSettle();

          expect(find.text('Секция А · 1'), findsOneWidget);
          expect(
            env.container.read(projectFilterForProvider(projId)).groupBySections,
            isFalse,
          );
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );
  });
}
