import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/widgets/widgets.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';
import 'package:personal_os/features/multiwork/multiwork_providers.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/tasks_screen.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_area_dialogs.dart';

Future<
    ({
      AppDatabase db,
      SyncCoordinator sync,
      ProviderContainer container,
      Directory tempDir,
    })> _createEnv() async {
  final tempDir = await Directory.systemTemp.createTemp('section_mgmt_test_');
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

Future<void> _waitStreams(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('TaskRepository section rename & reorder', () {
    test('renameSection trims, persists, emits patch sync event, skips no-ops',
        () async {
      final env = await _createEnv();
      try {
        final repo = TaskRepository(db: env.db, sync: env.sync);
        final projId = await repo.createProject(name: 'Проект');
        final secId = await repo.createSection(projectId: projId, name: 'План');

        final eventsBefore = await env.db.select(env.db.appliedEvents).get();
        await repo.renameSection(secId, '  Бэклог  ');
        final renamed = await (env.db.select(env.db.sections)
              ..where((s) => s.id.equals(secId)))
            .getSingle();
        expect(renamed.name, 'Бэклог');
        final eventsAfterRename = await env.db.select(env.db.appliedEvents).get();
        expect(eventsAfterRename.length, eventsBefore.length + 1);

        final nameClock = await (env.db.select(env.db.fieldClocks)
              ..where(
                (fc) =>
                    fc.entityType.equals('section') &
                    fc.entityId.equals(secId) &
                    fc.fieldName.equals('name'),
              ))
            .getSingleOrNull();
        expect(nameClock, isNotNull);

        // Empty / unchanged names must not overwrite or emit extra patches.
        await repo.renameSection(secId, '   ');
        await repo.renameSection(secId, 'Бэклог');
        final eventsAfterNoOp = await env.db.select(env.db.appliedEvents).get();
        expect(eventsAfterNoOp.length, eventsAfterRename.length);
      } finally {
        env.sync.dispose();
        env.container.dispose();
        await env.db.close();
        if (env.tempDir.existsSync()) env.tempDir.deleteSync(recursive: true);
      }
    });

    test('reorderSections persists strict sortOrder and emits sync patches',
        () async {
      final env = await _createEnv();
      try {
        final repo = TaskRepository(db: env.db, sync: env.sync);
        final projId = await repo.createProject(name: 'Релиз');
        final s1 = await repo.createSection(projectId: projId, name: 'Один');
        final s2 = await repo.createSection(projectId: projId, name: 'Два');
        final s3 = await repo.createSection(projectId: projId, name: 'Три');

        // Force identical legacy sortOrder keys to verify clean re-indexing.
        await (env.db.update(env.db.sections)
              ..where((s) => s.projectId.equals(projId)))
            .write(const SectionsCompanion(sortOrder: Value('V')));

        final eventsBefore = await env.db.select(env.db.appliedEvents).get();
        await repo.reorderSections(<String>[s3, s1, s2]);

        final rows = await (env.db.select(env.db.sections)
              ..where((s) => s.projectId.equals(projId))
              ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
            .get();
        expect(rows.map((s) => s.id).toList(), <String>[s3, s1, s2]);

        final eventsAfter = await env.db.select(env.db.appliedEvents).get();
        expect(eventsAfter.length, greaterThan(eventsBefore.length));
        final sortClocks = await (env.db.select(env.db.fieldClocks)
              ..where(
                (fc) =>
                    fc.entityType.equals('section') &
                    fc.entityId.isIn(<String>[s1, s2, s3]) &
                    fc.fieldName.equals('sortOrder'),
              ))
            .get();
        expect(sortClocks.length, 3);
      } finally {
        env.sync.dispose();
        env.container.dispose();
        await env.db.close();
        if (env.tempDir.existsSync()) env.tempDir.deleteSync(recursive: true);
      }
    });
  });

  group('CollapsedSectionsNotifier persistence', () {
    test('persists toggle, collapseAll, and expandAll across container restart',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('collapse_prefs_');
      final db = AppDatabase(NativeDatabase.memory());
      final sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      try {
        final c1 = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
        );
        final notifier = c1.read(collapsedSectionsProvider.notifier);
        await notifier.collapseAll('proj-1', <String>['s1', 's2']);
        await notifier.toggle('proj-2', 'sA');
        expect(c1.read(collapsedSectionsForProvider('proj-1')), {'s1', 's2'});
        expect(c1.read(collapsedSectionsForProvider('proj-2')), {'sA'});
        c1.dispose();

        // Simulate app restart with a fresh ProviderContainer on the same DB.
        final c2 = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
        );
        c2.read(collapsedSectionsProvider);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(c2.read(collapsedSectionsForProvider('proj-1')), {'s1', 's2'});
        expect(c2.read(collapsedSectionsForProvider('proj-2')), {'sA'});

        await c2.read(collapsedSectionsProvider.notifier).expandAll('proj-1');
        final rows = await db.select(db.localPrefs).get();
        expect(
          rows.any((r) => r.key == 'collapsed_sections:proj-1'),
          isFalse,
        );
        expect(
          rows.any((r) => r.key == 'collapsed_sections:proj-2'),
          isTrue,
        );
        c2.dispose();
      } finally {
        sync.dispose();
        await db.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });
  });

  group('ManageSectionsDialog widget', () {
    Section mkSec(String id, String name, String sortOrder) => Section(
          id: id,
          projectId: 'p1',
          name: name,
          sortOrder: sortOrder,
          createdAt: 1000,
          deletedAt: null,
        );

    testWidgets('reorders via arrow buttons and drag, renames inline, deletes',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final reorderedCalls = <List<String>>[];
      final renamedCalls = <(String, String)>[];
      final deletedCalls = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showManageSectionsDialog(
                  ctx,
                  title: 'Секции проекта',
                  deleteMessage: 'Задачи останутся в проекте без секции',
                  initialSections: <Section>[
                    mkSec('s1', 'Первая', 'A'),
                    mkSec('s2', 'Вторая', 'B'),
                    mkSec('s3', 'Третья', 'C'),
                  ],
                  onRename: (id, name) async => renamedCalls.add((id, name)),
                  onReorder: (ids) async => reorderedCalls.add(ids),
                  onDelete: (id) async => deletedCalls.add(id),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Move "Вторая" up via button -> [s2, s1, s3].
      await tester.tap(find.byKey(const ValueKey<String>('manage_sec_up_s2')));
      await tester.pumpAndSettle();
      expect(reorderedCalls.last, <String>['s2', 's1', 's3']);
      expect(
        tester.getTopLeft(find.text('Вторая')).dy,
        lessThan(tester.getTopLeft(find.text('Первая')).dy),
      );

      // Drag "Третья" above "Вторая" via handle.
      final dragHandle = find.descendant(
        of: find.byKey(const ValueKey<String>('manage_sec_row_s3')),
        matching: find.byIcon(Icons.drag_indicator_rounded),
      );
      final targetTop = tester.getCenter(
        find.byKey(const ValueKey<String>('manage_sec_row_s2')),
      );
      await tester.timedDrag(
        dragHandle,
        targetTop - tester.getCenter(dragHandle) + const Offset(0, -20),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(reorderedCalls.last.first, 's3');

      // Inline rename "Первая": empty validation -> valid save.
      await tester.tap(find.byKey(const ValueKey<String>('manage_sec_edit_s1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('manage_sec_input_s1')),
        '   ',
      );
      await tester.tap(find.byKey(const ValueKey<String>('manage_sec_save_s1')));
      await tester.pumpAndSettle();
      expect(find.text('Введите название'), findsOneWidget);
      expect(renamedCalls, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey<String>('manage_sec_input_s1')),
        'Обновлённая',
      );
      await tester.tap(find.byKey(const ValueKey<String>('manage_sec_save_s1')));
      await tester.pumpAndSettle();
      expect(renamedCalls, <(String, String)>[('s1', 'Обновлённая')]);
      expect(find.text('Обновлённая'), findsOneWidget);

      // Delete "Вторая".
      await tester
          .tap(find.byKey(const ValueKey<String>('manage_sec_delete_s2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(deletedCalls, <String>['s2']);
      expect(find.text('Вторая'), findsNothing);
    });

    testWidgets('hides edit, reorder, and delete controls when canManage=false',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showManageSectionsDialog(
                  ctx,
                  title: 'Секции проекта',
                  deleteMessage: 'msg',
                  canManage: false,
                  initialSections: <Section>[
                    mkSec('s1', 'Первая', 'A'),
                    mkSec('s2', 'Вторая', 'B'),
                  ],
                  onRename: (_, _) async {},
                  onReorder: (_) async {},
                  onDelete: (_) async {},
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Первая'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('manage_sec_edit_s1')), findsNothing);
      expect(find.byKey(const ValueKey<String>('manage_sec_up_s2')), findsNothing);
      expect(find.byKey(const ValueKey<String>('manage_sec_delete_s1')), findsNothing);
    });
  });

  group('TasksScreen collapse all / expand all & section menus', () {
    testWidgets('project without sections hides collapse/expand items',
        (tester) async {
      final env = (await tester.runAsync(_createEnv))!;
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        final repo = env.container.read(taskRepositoryProvider);
        final projId = await tester.runAsync(
          () => repo.createProject(name: 'Без секций проект'),
        );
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
        await _waitStreams(tester);

        await tester.tap(find.byTooltip('Ещё'));
        await tester.pumpAndSettle();
        expect(find.text('Свернуть все секции'), findsNothing);
        expect(find.text('Развернуть все секции'), findsNothing);
      } finally {
        await _disposeEnv(tester, env.container, env.db, env.sync, env.tempDir);
      }
    });

    testWidgets(
      'project with sections collapses all, persists across restart, expands all, and renames from section header menu',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        ProviderContainer? activeContainer = env.container;
        try {
          final repo = env.container.read(taskRepositoryProvider);
          final projId = await tester.runAsync(
            () => repo.createProject(name: 'Органайзер'),
          );
          final s1 = await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Бэкенд'),
          );
          final s2 = await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Фронтенд'),
          );
          await tester.runAsync(() async {
            await repo.createTask(
              title: 'API эндпоинт',
              projectId: projId,
              sectionId: s1,
            );
            await repo.createTask(
              title: 'Кнопка меню',
              projectId: projId,
              sectionId: s2,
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
          await _waitStreams(tester);

          expect(find.text('API эндпоинт'), findsOneWidget);
          expect(find.text('Кнопка меню'), findsOneWidget);

          // Collapse all via 3-dots menu.
          final headerMore = find.descendant(
            of: find.byType(ScreenHeader),
            matching: find.byTooltip('Ещё'),
          );
          await tester.tap(headerMore);
          await tester.pumpAndSettle();
          expect(find.text('Свернуть все секции'), findsOneWidget);
          expect(find.text('Развернуть все секции'), findsOneWidget);
          await tester.tap(find.text('Свернуть все секции'));
          await _waitStreams(tester);
          await tester.pumpAndSettle();

          expect(find.text('API эндпоинт'), findsNothing);
          expect(find.text('Кнопка меню'), findsNothing);

          // Verify written to local_prefs before simulating restart.
          final savedPrefs = await tester.runAsync(
            () => env.db.select(env.db.localPrefs).get(),
          );
          expect(
            savedPrefs!.any((r) => r.key == 'collapsed_sections:$projId'),
            isTrue,
          );

          // Simulate restart: unmount old widget tree & container, then mount fresh container on same DB.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 20));
          env.container.dispose();
          activeContainer = null;

          final restarted = ProviderContainer(
            overrides: [
              databaseProvider.overrideWithValue(env.db),
              syncCoordinatorProvider.overrideWithValue(env.sync),
            ],
          );
          activeContainer = restarted;
          restarted
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(projId));
          restarted
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.list);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              key: const ValueKey<String>('restarted_scope'),
              container: restarted,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: const Scaffold(body: TasksScreen()),
              ),
            ),
          );
          await _waitStreams(tester);
          await _waitStreams(tester);

          // Collapsed choice survived restart!
          expect(find.text('API эндпоинт'), findsNothing);
          expect(find.text('Кнопка меню'), findsNothing);

          // Expand all via 3-dots menu.
          await tester.tap(headerMore);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Развернуть все секции'));
          await _waitStreams(tester);

          expect(find.text('API эндпоинт'), findsOneWidget);
          expect(find.text('Кнопка меню'), findsOneWidget);

          // Rename section from section header 3-dots menu.
          await tester
              .tap(find.byKey(ValueKey<String>('sec_menu_${projId}_$s1')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Переименовать'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(TextField),
            ),
            'Сервер',
          );
          await tester.tap(find.text('Сохранить'));
          await _waitStreams(tester);
          await tester.pumpAndSettle();
          expect(find.text('Сервер'), findsOneWidget);
          expect(find.text('Бэкенд'), findsNothing);
        } finally {
          await _disposeEnv(
            tester,
            activeContainer ?? env.container,
            env.db,
            env.sync,
            env.tempDir,
          );
        }
      },
    );

    testWidgets(
      'Multiwork member without canManageSections has no section edit menu but can collapse/expand all',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        ProviderContainer activeContainer = env.container;
        try {
          final repo = env.container.read(taskRepositoryProvider);
          final projId = await tester.runAsync(
            () => repo.createProject(name: 'Команда'),
          );
          final s1 = await tester.runAsync(
            () => repo.createSection(projectId: projId!, name: 'Общее'),
          );
          await tester.runAsync(
            () => repo.createTask(
              title: 'Командная задача',
              projectId: projId,
              sectionId: s1,
            ),
          );

          final restricted = ProviderContainer(
            overrides: [
              databaseProvider.overrideWithValue(env.db),
              syncCoordinatorProvider.overrideWithValue(env.sync),
              projectAccessEvaluatorProvider(projId!).overrideWithValue(
                const MultiworkAccessEvaluator(
                  isMultiwork: true,
                  isOwner: false,
                  currentMemberId: 'm-1',
                  isRevoked: false,
                  permissions: MultiworkPermissions(
                    canCreate: true,
                    canEdit: true,
                    canManageSections: false,
                  ),
                ),
              ),
            ],
          );
          activeContainer = restricted;
          restricted
              .read(taskListScopeProvider.notifier)
              .setScope(TaskListScope.project(projId));
          restricted
              .read(taskViewModeProvider.notifier)
              .setMode(TaskViewMode.list);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: restricted,
              child: MaterialApp(
                theme: buildAppTheme(),
                home: const Scaffold(body: TasksScreen()),
              ),
            ),
          );
          await _waitStreams(tester);

          // Section header 3-dots menu is hidden when canManageSections=false.
          expect(
            find.byKey(ValueKey<String>('sec_menu_${projId}_$s1')),
            findsNothing,
          );

          // Collapse all still works because it's a local preference.
          await tester.tap(
            find.descendant(
              of: find.byType(ScreenHeader),
              matching: find.byTooltip('Ещё'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Свернуть все секции'));
          await _waitStreams(tester);
          expect(find.text('Командная задача'), findsNothing);
        } finally {
          if (activeContainer != env.container) {
            env.container.dispose();
          }
          await _disposeEnv(
            tester,
            activeContainer,
            env.db,
            env.sync,
            env.tempDir,
          );
        }
      },
    );

    testWidgets(
      'area scope supports rename on custom area sections only and collapse/expand all across nested projects and custom sections',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final areaId = await tester.runAsync(
            () => repo.createArea(name: 'Работа'),
          );
          final nestedProjId = await tester.runAsync(
            () => repo.createProject(name: 'Вложенный', areaId: areaId),
          );
          final customSecId = await tester.runAsync(
            () => repo.createSection(
              projectId: AreaSectionHelper.scopeKeyForArea(areaId!),
              name: 'Свои дела',
            ),
          );
          await tester.runAsync(() async {
            await repo.createTask(
              title: 'Задача проекта',
              areaId: areaId,
              projectId: nestedProjId,
            );
            await repo.createTask(
              title: 'Задача секции сферы',
              areaId: areaId,
              sectionId: customSecId,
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
          await _waitStreams(tester);

          // Nested project virtual section does NOT have section rename menu.
          expect(
            find.byKey(
              ValueKey<String>(
                'area_sec_menu_${areaId}_${AreaSectionHelper.projectSectionId(nestedProjId!)}',
              ),
            ),
            findsNothing,
          );
          // Custom area section DOES have menu -> rename it.
          final customMenuKey =
              ValueKey<String>('area_sec_menu_${areaId}_$customSecId');
          await tester.tap(find.byKey(customMenuKey));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Переименовать'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(TextField),
            ),
            'Личные дела',
          );
          await tester.tap(find.text('Сохранить'));
          await _waitStreams(tester);
          await tester.pumpAndSettle();
          expect(find.text('Личные дела'), findsOneWidget);

          // Collapse all in area hides both nested project & custom section tasks.
          await tester.tap(
            find.descendant(
              of: find.byType(ScreenHeader),
              matching: find.byTooltip('Ещё'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Свернуть все секции'));
          await _waitStreams(tester);
          expect(find.text('Задача проекта'), findsNothing);
          expect(find.text('Задача секции сферы'), findsNothing);
        } finally {
          await _disposeEnv(
            tester,
            env.container,
            env.db,
            env.sync,
            env.tempDir,
          );
        }
      },
    );
  });
}
