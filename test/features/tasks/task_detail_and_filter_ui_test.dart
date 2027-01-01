import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_filter_panel.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_detail_panel.dart';

Future<
    ({
      AppDatabase db,
      SyncCoordinator sync,
      ProviderContainer container,
      Directory tempDir,
    })> _createEnv() async {
  final tempDir = await Directory.systemTemp.createTemp('task_ui_fixes_test_');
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

  group('TaskDetailPanel description initial mode', () {
    testWidgets(
      'opens non-empty description in read mode, empty/whitespace in edit mode, and resets when switching tasks',
      (tester) async {
        final env = (await tester.runAsync(_createEnv))!;
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        try {
          final repo = env.container.read(taskRepositoryProvider);
          final withDescId = (await tester.runAsync(
            () => repo.createTask(
              title: 'С описанием',
              descriptionMd: '# Заголовок\nТекст **жирный**',
            ),
          ))!;
          final emptyDescId = (await tester.runAsync(
            () => repo.createTask(title: 'Без описания'),
          ))!;
          final wsDescId = (await tester.runAsync(
            () => repo.createTask(
              title: 'Пробелы в описании',
              descriptionMd: '   \n\t  ',
            ),
          ))!;

          Widget buildPanel(String id, {bool fullPage = false}) =>
              UncontrolledProviderScope(
                container: env.container,
                child: MaterialApp(
                  theme: buildAppTheme(),
                  home: Scaffold(
                    body: TaskDetailPanel(
                      taskId: id,
                      fullPage: fullPage,
                      onClose: () {},
                    ),
                  ),
                ),
              );

          // 1) Non-empty description opens in read mode (MarkdownBody visible).
          await tester.pumpWidget(buildPanel(withDescId));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();

          expect(find.byType(MarkdownBody), findsOneWidget);
          expect(find.text('Редактор'), findsOneWidget);
          expect(find.text('Markdown'), findsNothing);

          // Switching to fullPage on a non-empty task also opens in read mode.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pumpWidget(buildPanel(withDescId, fullPage: true));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();

          expect(find.byType(MarkdownBody), findsOneWidget);
          expect(find.text('Редактор'), findsOneWidget);

          // 2) Switch in-place to empty description task -> edit mode.
          await tester.pumpWidget(buildPanel(emptyDescId));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();

          expect(find.byType(MarkdownBody), findsNothing);
          expect(find.text('Markdown'), findsOneWidget);
          expect(find.text('Редактор'), findsNothing);

          // Edit description on empty task (debounced pending save), then switch
          // immediately to task with description -> flushes previous task save
          // AND displays the newly selected task in read mode.
          final descField = find.widgetWithText(
            TextField,
            'Заметки, ссылки, контекст...',
          );
          await tester.enterText(descField, 'Сохранено при переключении');
          await tester.pump();

          await tester.pumpWidget(buildPanel(withDescId));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)),
          );
          await tester.pump();

          expect(find.byType(MarkdownBody), findsOneWidget);
          expect(find.text('Редактор'), findsOneWidget);
          final savedEmpty = await tester.runAsync(
            () => (env.db.select(env.db.tasks)
                  ..where((t) => t.id.equals(emptyDescId)))
                .getSingle(),
          );
          expect(savedEmpty!.descriptionMd, 'Сохранено при переключении');

          // 3) Whitespace-only description opens in edit mode.
          await tester.pumpWidget(buildPanel(wsDescId));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();

          expect(find.byType(MarkdownBody), findsNothing);
          expect(find.text('Markdown'), findsOneWidget);
        } finally {
          await _disposeEnv(tester, env);
        }
      },
    );
  });

  group('ProjectFilterPanel mobile safe-area and group ordering', () {
    List<Section> makeSections(int count) => <Section>[
          for (var i = 0; i < count; i++)
            Section(
              id: 'sec-$i',
              projectId: 'p-1',
              name: 'Секция $i',
              sortOrder: i.toString().padLeft(2, '0'),
              createdAt: 1000,
              deletedAt: null,
            ),
        ];

    List<Tag> makeTags(int count) => <Tag>[
          for (var i = 0; i < count; i++)
            Tag(
              id: 'tag-$i',
              name: 'тег-$i',
              colorToken: 'accent',
              createdAt: 1000,
              deletedAt: null,
            ),
        ];

    testWidgets(
      'mobile filter bottom sheet keeps "Фильтры" header comfortably below top safe-area inset',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const topInset = 48.0;
        const bottomInset = 34.0;
        final link = LayerLink();

        Future<void> pumpHost({double keyboardBottom = 0}) => tester.pumpWidget(
              MaterialApp(
                theme: buildAppTheme(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: const Size(390, 844),
                    padding: EdgeInsets.only(
                      top: topInset,
                      bottom: keyboardBottom > 0 ? 0 : bottomInset,
                    ),
                    viewPadding: const EdgeInsets.only(
                      top: topInset,
                      bottom: bottomInset,
                    ),
                    viewInsets: EdgeInsets.only(bottom: keyboardBottom),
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
                              projectSections: makeSections(10),
                              tags: makeTags(12),
                              projectTasks: const <Task>[],
                              tagIdsByTask: const <String, Set<String>>{},
                              today: LocalDate(2026, 6, 1),
                              autoUrgentDays: 2,
                              showCompleted: false,
                              isMultiwork: true,
                              members: const <ProjectMemberModel>[
                                ProjectMemberModel(
                                  id: 'm-1',
                                  projectId: 'p-1',
                                  nickname: 'Анна',
                                  isOwner: true,
                                  permissions: MultiworkPermissions.owner(),
                                  inviteVersion: 1,
                                  isRemoved: false,
                                  createdAt: 1000,
                                  updatedAt: 1000,
                                ),
                                ProjectMemberModel(
                                  id: 'm-2',
                                  projectId: 'p-1',
                                  nickname: 'Иван',
                                  isOwner: false,
                                  permissions: MultiworkPermissions.restricted(),
                                  inviteVersion: 1,
                                  isRemoved: false,
                                  createdAt: 1000,
                                  updatedAt: 1000,
                                ),
                              ],
                              accessEvaluator: const MultiworkAccessEvaluator(
                                isMultiwork: true,
                                isOwner: true,
                                currentMemberId: 'm-1',
                                currentNickname: 'Анна',
                                permissions: MultiworkPermissions.owner(),
                              ),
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

        await pumpHost();
        await tester.tap(find.text('Открыть'));
        await tester.pumpAndSettle();

        final headerTop = tester.getTopLeft(find.text('Фильтры')).dy;
        final panelTop = tester.getTopLeft(find.byType(ProjectFilterPanel)).dy;
        expect(panelTop, greaterThanOrEqualTo(topInset));
        expect(headerTop, greaterThanOrEqualTo(topInset + 24));
        expect(tester.takeException(), isNull);

        // With software keyboard open, header remains below notch without overflow.
        await pumpHost(keyboardBottom: 300);
        await tester.pumpAndSettle();
        final headerTopWithKeyboard =
            tester.getTopLeft(find.text('Фильтры')).dy;
        expect(headerTopWithKeyboard, greaterThanOrEqualTo(topInset + 24));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'orders Исполнители and Статус first and Секции near the end (multiwork)',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: ProjectFilterPanel(
                isSheet: true,
                initialConfig: ProjectFilterConfig.empty,
                projectSections: makeSections(2),
                tags: makeTags(2),
                projectTasks: const <Task>[],
                tagIdsByTask: const <String, Set<String>>{},
                today: LocalDate(2026, 6, 1),
                autoUrgentDays: 2,
                showCompleted: false,
                isMultiwork: true,
                members: const <ProjectMemberModel>[
                  ProjectMemberModel(
                    id: 'm-1',
                    projectId: 'p-1',
                    nickname: 'Анна',
                    isOwner: true,
                    permissions: MultiworkPermissions.owner(),
                    inviteVersion: 1,
                    isRemoved: false,
                    createdAt: 1000,
                    updatedAt: 1000,
                  ),
                  ProjectMemberModel(
                    id: 'm-2',
                    projectId: 'p-1',
                    nickname: 'Иван',
                    isOwner: false,
                    permissions: MultiworkPermissions.restricted(),
                    inviteVersion: 1,
                    isRemoved: false,
                    createdAt: 1000,
                    updatedAt: 1000,
                  ),
                ],
                accessEvaluator: const MultiworkAccessEvaluator(
                  isMultiwork: true,
                  isOwner: true,
                  currentMemberId: 'm-1',
                  currentNickname: 'Анна',
                  permissions: MultiworkPermissions.owner(),
                ),
                onApply: (_) {},
                onCancel: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        double yOf(String label) => tester.getTopLeft(find.text(label)).dy;

        expect(yOf('Исполнители'), lessThan(yOf('Статус')));
        expect(yOf('Статус'), lessThan(yOf('Приоритет')));
        expect(yOf('Приоритет'), lessThan(yOf('Теги')));
        expect(yOf('Теги'), lessThan(yOf('Дата')));
        expect(yOf('Дата'), lessThan(yOf('Создатель')));
        expect(yOf('Создатель'), lessThan(yOf('Секции')));
        expect(yOf('Секции'), lessThan(yOf('Отображение')));
      },
    );

    testWidgets(
      'orders Статус first and Секции near the end (solo project)',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: ProjectFilterPanel(
                isSheet: true,
                initialConfig: ProjectFilterConfig.empty,
                projectSections: makeSections(2),
                tags: makeTags(2),
                projectTasks: const <Task>[],
                tagIdsByTask: const <String, Set<String>>{},
                today: LocalDate(2026, 6, 1),
                autoUrgentDays: 2,
                showCompleted: false,
                isMultiwork: false,
                members: const <ProjectMemberModel>[],
                accessEvaluator: const MultiworkAccessEvaluator.solo(),
                onApply: (_) {},
                onCancel: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        double yOf(String label) => tester.getTopLeft(find.text(label)).dy;

        expect(find.text('Исполнители'), findsNothing);
        expect(find.text('Создатель'), findsNothing);
        expect(yOf('Статус'), lessThan(yOf('Приоритет')));
        expect(yOf('Приоритет'), lessThan(yOf('Теги')));
        expect(yOf('Теги'), lessThan(yOf('Дата')));
        expect(yOf('Дата'), lessThan(yOf('Секции')));
        expect(yOf('Секции'), lessThan(yOf('Отображение')));
      },
    );
  });
}
