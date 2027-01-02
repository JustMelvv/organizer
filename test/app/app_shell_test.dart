import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/app.dart';
import 'package:personal_os/app/shell/desktop_sidebar.dart';
import 'package:personal_os/app/shell/mobile_bottom_nav.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_spacing.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/presentation/analytics/habit_detail_panel.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_detail_panel.dart';

ProviderScope _buildTestApp(AppDatabase db) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
    ],
    child: const PersonalOsApp(),
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _unmountAndClose(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => db.close());
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('Desktop shell (>= 840px) renders Pure Black canvas and navigates all 4 modules + Settings',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);

    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(MobileBottomNav), findsNothing);
    expect(tester.getSize(find.byType(DesktopSidebar)).width, 236);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFF000000));

    expect(find.text('Поиск...'), findsOneWidget);
    expect(find.text('Ctrl+K'), findsOneWidget);
    expect(find.text('Сегодня'), findsOneWidget);
    expect(find.descendant(of: find.byType(DesktopSidebar), matching: find.text('Задачи')), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(find.text('Цели'), findsOneWidget);
    expect(find.text('Здоровье'), findsNothing);
    expect(find.text('Локальный режим'), findsOneWidget);
    expect(find.byTooltip('Синхронизировать'), findsOneWidget);
    expect(find.text('Настройки'), findsOneWidget);

    // Switch to Tasks
    await tester.tap(find.descendant(of: find.byType(DesktopSidebar), matching: find.text('Задачи')));
    await _pumpFrames(tester);
    expect(find.text('Нет задач в разделе «Входящие»'), findsOneWidget);

    // Switch to Habits
    await tester.tap(find.descendant(of: find.byType(DesktopSidebar), matching: find.text('Привычки')));
    await _pumpFrames(tester);
    expect(find.text('Нет активных привычек'), findsOneWidget);

    // Switch to Goals & Reviews
    await tester.tap(find.text('Цели'));
    await _pumpFrames(tester);
    expect(find.text('Цели и ревью'), findsOneWidget);
    expect(find.text('Нет целей'), findsOneWidget);

    // Switch to Settings and change accent preset
    await tester.tap(find.text('Настройки'));
    await _pumpFrames(tester);
    expect(find.text('Акцентный цвет'), findsOneWidget);
    await tester.ensureVisible(find.text('Шалфей'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Шалфей'));
    await _pumpFrames(tester);

    final context = tester.element(find.text('Акцентный цвет'));
    expect(context.colors.accentPrimary, AccentPreset.sage.color);

    // Collapse sidebar
    await tester.tap(find.byIcon(Icons.keyboard_double_arrow_left_rounded));
    await _pumpFrames(tester);
    expect(tester.getSize(find.byType(DesktopSidebar)).width, 56);

    await _unmountAndClose(tester, db);
  });

  testWidgets('Mobile shell (< 840px) renders bottom nav with 4 modules and drawer',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);

    expect(find.byType(DesktopSidebar), findsNothing);
    expect(find.byType(MobileBottomNav), findsOneWidget);

    expect(find.text('Сегодня'), findsOneWidget);
    expect(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Задачи')), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(find.text('Цели'), findsOneWidget);
    expect(find.text('Здоровье'), findsNothing);

    await tester.tap(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Задачи')));
    await _pumpFrames(tester);
    expect(find.text('Нет задач в разделе «Входящие»'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Привычки')));
    await _pumpFrames(tester);
    expect(find.text('Нет активных привычек'), findsOneWidget);

    await tester.tap(find.text('Цели'));
    await _pumpFrames(tester);
    expect(find.text('Цели и ревью'), findsOneWidget);

    // Open drawer and navigate to Settings
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await _pumpFrames(tester);
    expect(find.text('Сферы и проекты'), findsOneWidget);

    await tester.tap(find.text('Настройки'));
    await _pumpFrames(tester);
    expect(find.text('Акцентный цвет'), findsOneWidget);
    expect(find.byType(MobileBottomNav), findsNothing);

    await _unmountAndClose(tester, db);
  });

  testWidgets('Deleting open task in mobile bottom sheet asks confirmation and never double-pops',
      (tester) async {
    late AppDatabase db;
    late SyncCoordinator sync;
    late String taskId;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      sync = SyncCoordinator(db: db);
      final repo = TaskRepository(db: db, sync: sync);
      taskId = await repo.createTask(
        title: 'Удалить с подтверждением',
        scheduledDate: LocalDate.today(),
      );
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncCoordinatorProvider.overrideWithValue(sync),
        ],
        child: const PersonalOsApp(),
      ),
    );
    await _pumpFrames(tester);

    expect(find.text('Удалить с подтверждением'), findsOneWidget);

    await tester.tap(find.text('Удалить с подтверждением'));
    await _pumpFrames(tester);
    expect(find.byType(TaskDetailPanel), findsOneWidget);

    // Open header 'Ещё' menu -> 'Удалить' -> confirmation dialog appears
    await tester.tap(find.byTooltip('Ещё'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Удалить'));
    await _pumpFrames(tester);
    expect(find.text('Удалить задачу «Удалить с подтверждением»?'), findsOneWidget);

    // Confirm deletion
    await tester.tap(find.text('Удалить'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await _pumpFrames(tester);

    // Bottom sheet closed cleanly, TodayScreen remains visible (no black screen!)
    expect(find.byType(TaskDetailPanel), findsNothing);
    expect(find.text('Сегодня'), findsOneWidget);
    expect(find.text('Удалить с подтверждением'), findsNothing);

    final remaining = await tester.runAsync(
      () => (db.select(db.tasks)..where((t) => t.id.equals(taskId))).get(),
    );
    expect(remaining!.first.deletedAt, isNotNull);

    await _unmountAndClose(tester, db);
  });

  testWidgets(
      'Mobile system Back closes open task page, bottom sheet, and drawer instead of exiting',
      (tester) async {
    late AppDatabase db;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      sync = SyncCoordinator(db: db);
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      await taskRepo.createTask(
        title: 'Проверить кнопку назад',
        scheduledDate: LocalDate.today(),
      );
      await habitRepo.createHabit(
        name: 'Утренняя зарядка',
        anchorDate: LocalDate.today(),
      );
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncCoordinatorProvider.overrideWithValue(sync),
        ],
        child: const PersonalOsApp(),
      ),
    );
    await _pumpFrames(tester);

    // 1. Open Obsidian full-page task -> system Back pops task, keeps app open
    await tester.tap(find.text('Проверить кнопку назад'));
    await _pumpFrames(tester);
    expect(find.byType(TaskDetailPanel), findsOneWidget);

    await tester.runAsync(() => tester.binding.handlePopRoute());
    await _pumpFrames(tester);
    expect(find.byType(TaskDetailPanel), findsNothing);
    expect(find.text('Проверить кнопку назад'), findsOneWidget);

    // 2. Open Drawer -> system Back closes drawer
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await _pumpFrames(tester);
    expect(find.text('Сферы и проекты'), findsOneWidget);

    await tester.runAsync(() => tester.binding.handlePopRoute());
    await _pumpFrames(tester);
    expect(find.text('Сферы и проекты'), findsNothing);
    expect(find.byType(MobileBottomNav), findsOneWidget);

    // 3. Switch to Привычки, open HabitDetailPanel bottom sheet -> system Back closes sheet
    await tester.tap(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Привычки')));
    await _pumpFrames(tester);
    await tester.tap(find.text('Утренняя зарядка'));
    await _pumpFrames(tester);
    expect(find.byType(HabitDetailPanel), findsOneWidget);

    await tester.runAsync(() => tester.binding.handlePopRoute());
    await _pumpFrames(tester);
    expect(find.byType(HabitDetailPanel), findsNothing);
    expect(find.text('Утренняя зарядка'), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  testWidgets(
      'Mobile deleting habit, archiving habit, or deleting area never causes black screen',
      (tester) async {
    late AppDatabase db;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      sync = SyncCoordinator(db: db);
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      await taskRepo.createArea(name: 'Работа', colorToken: 'sage');
      await habitRepo.createHabit(
        name: 'Привычка удалить',
        anchorDate: LocalDate.today(),
      );
      await habitRepo.createHabit(
        name: 'Привычка архив',
        anchorDate: LocalDate.today(),
      );
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncCoordinatorProvider.overrideWithValue(sync),
        ],
        child: const PersonalOsApp(),
      ),
    );
    await _pumpFrames(tester);

    // 1. Delete habit from mobile HabitDetailPanel -> HabitEditorDialog
    await tester.tap(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Привычки')));
    await _pumpFrames(tester);
    await tester.tap(find.text('Привычка удалить'));
    await _pumpFrames(tester);
    expect(find.byType(HabitDetailPanel), findsOneWidget);

    await tester.drag(
      find.descendant(
        of: find.byType(HabitDetailPanel),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await _pumpFrames(tester);
    await tester.tap(find.text('Редактировать'));
    await _pumpFrames(tester);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await _pumpFrames(tester);
    await tester.tap(find.text('Удалить'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HabitDetailPanel), findsNothing);
    expect(find.byType(MobileBottomNav), findsOneWidget);
    expect(find.text('Привычка удалить'), findsNothing);
    expect(find.text('Привычка архив'), findsOneWidget);

    // 2. Archive habit from mobile HabitDetailPanel
    await tester.tap(find.text('Привычка архив'));
    await _pumpFrames(tester);
    await tester.drag(
      find.descendant(
        of: find.byType(HabitDetailPanel),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await _pumpFrames(tester);
    await tester.tap(find.text('В архив'));
    await _pumpFrames(tester);
    // Confirm dialog also has 'В архив' button (last match)
    await tester.tap(find.text('В архив').last);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HabitDetailPanel), findsNothing);
    expect(find.byType(MobileBottomNav), findsOneWidget);
    expect(find.text('Привычка архив'), findsNothing);

    // 3. Delete area from MobileDrawer (via Edit dialog -> Удалить)
    await tester.tap(find.descendant(of: find.byType(MobileBottomNav), matching: find.text('Задачи')));
    await _pumpFrames(tester);
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await _pumpFrames(tester);
    expect(find.text('Работа'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await _pumpFrames(tester);
    await tester.tap(find.text('Удалить'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Удалить').last);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Работа'), findsNothing);

    await tester.runAsync(() => tester.binding.handlePopRoute());
    await _pumpFrames(tester);
    expect(find.byType(MobileBottomNav), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  test('AppSpacing.canShowSideInspector enforces >= 560px content width', () {
    // At 840 / 900 / 1024px with expanded 236px sidebar -> remaining <= 788px,
    // minus 380px inspector < 560px => false.
    expect(AppSpacing.canShowSideInspector(840 - 236), isFalse);
    expect(AppSpacing.canShowSideInspector(900 - 236), isFalse);
    expect(AppSpacing.canShowSideInspector(1024 - 236), isFalse);
    // At 1024px with collapsed 56px sidebar -> 968 - 380 = 588 >= 560 => true.
    expect(AppSpacing.canShowSideInspector(1024 - 56), isTrue);
    // At 1280px with expanded 236px sidebar -> 1044 - 380 = 664 >= 560 => true.
    expect(AppSpacing.canShowSideInspector(1280 - 236), isTrue);
  });

  testWidgets(
      'UX-25: Command Palette puts matching tasks first and create at bottom unless > prefix',
      (tester) async {
    late AppDatabase db;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      sync = SyncCoordinator(db: db);
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createTask(title: 'Купить молоко');
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncCoordinatorProvider.overrideWithValue(sync),
        ],
        child: const PersonalOsApp(),
      ),
    );
    await _pumpFrames(tester);

    // Open Command Palette via sidebar button
    await tester.tap(find.text('Поиск...'));
    await _pumpFrames(tester);

    await tester.enterText(find.byType(TextField).last, 'молоко');
    await _pumpFrames(tester);

    // Match appears AND fallback create appears at bottom (not 'Добавить: «молоко»')
    expect(find.text('Купить молоко'), findsOneWidget);
    expect(find.text('Создать задачу: «молоко»'), findsOneWidget);

    // Pressing Enter opens the matched task instead of creating a duplicate
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _pumpFrames(tester);
    expect(find.byType(TaskDetailPanel), findsOneWidget);
    final tasksAfterSearch = await tester.runAsync(
      () => db.select(db.tasks).get(),
    );
    expect(tasksAfterSearch!.length, 1);

    // With explicit '>' prefix, create appears first
    await tester.tap(find.text('Поиск...'));
    await _pumpFrames(tester);
    await tester.enterText(find.byType(TextField).last, '> Новая с >');
    await _pumpFrames(tester);
    expect(find.text('Добавить: «Новая с >»'), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  testWidgets('Enter opens a habit from search without recording a check-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      final sync = SyncCoordinator(db: db);
      await HabitRepository(
        db: db,
        sync: sync,
      ).createHabit(name: 'Читать перед сном');
      await sync.dispose();
    });
    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);
    await tester.tap(find.text('Поиск...'));
    await _pumpFrames(tester);
    await tester.enterText(find.byType(TextField).last, 'перед сном');
    await _pumpFrames(tester);
    expect(find.byTooltip('Отметить за сегодня'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _pumpFrames(tester);
    expect(find.byType(HabitDetailPanel), findsOneWidget);
    expect(await db.select(db.habitLogs).get(), isEmpty);
    await _unmountAndClose(tester, db);
  });

  testWidgets('Resetting a failed archive search restores completed tasks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      final sync = SyncCoordinator(db: db);
      await TaskRepository(
        db: db,
        sync: sync,
      ).createTask(title: 'Купить билеты', status: TaskStatus.done);
      await sync.dispose();
    });
    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);
    await tester.tap(find.text('Архив'));
    await _pumpFrames(tester);
    expect(find.text('Купить билеты'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'яблоки');
    await _pumpFrames(tester);
    expect(find.text('Ничего не найдено'), findsOneWidget);
    await tester.tap(find.text('Сбросить поиск'));
    await _pumpFrames(tester);
    expect(find.text('яблоки'), findsNothing);
    expect(find.text('Купить билеты'), findsOneWidget);
    await _unmountAndClose(tester, db);
  });

  testWidgets('Invalid WebDAV settings keep sync disabled and can be closed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);
    await tester.tap(find.text('Настройки'));
    await _pumpFrames(tester);
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(DesktopSidebar)),
    );
    await tester.tap(find.text('Настроить сервер'));
    await _pumpFrames(tester);
    await tester.enterText(find.byType(TextField).first, 'не адрес');
    for (final label in ['Сохранить и подключить', 'Проверить подключение']) {
      await tester.ensureVisible(find.text(label));
      await _pumpFrames(tester);
      await tester.tap(find.text(label));
      await _pumpFrames(tester);
      expect(
        find.text('Введите адрес сервера с https:// или http://'),
        findsOneWidget,
      );
      expect(find.text('Введите логин'), findsOneWidget);
      expect(find.text('Введите пароль'), findsOneWidget);
      expect(scope.read(uiPrefsProvider).webDavEnabled, isFalse);
      expect(scope.read(uiPrefsProvider).webDavUrl, isEmpty);
    }
    await tester.ensureVisible(find.text('Скрыть настройки'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Скрыть настройки'));
    await _pumpFrames(tester);
    expect(find.text('Настроить сервер'), findsOneWidget);
    expect(find.text('Сохранить и подключить'), findsNothing);
    await _unmountAndClose(tester, db);
  });

  testWidgets('Landscape keyboard leaves table search and quick entry usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(812, 375);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(_buildTestApp(db));
    await _pumpFrames(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(MobileBottomNav),
        matching: find.text('Задачи'),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(find.text('Таблица'));
    await _pumpFrames(tester);
    await tester.enterText(find.byType(TextField).last, 'Подготовить отчёт');
    tester.view.viewInsets = const FakeViewPadding(bottom: 185);
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Подготовить отчёт'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(TextField).last).dy,
      lessThanOrEqualTo(190),
    );
    tester.view.resetViewInsets();
    await _pumpFrames(tester);
    expect(find.text('Подготовить отчёт'), findsOneWidget);
    expect(find.text('Календарь'), findsOneWidget);
    await _unmountAndClose(tester, db);
  });

  testWidgets(
    'UI scale and font size scale preserve accurate button hit-testing',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialUiPrefsProvider.overrideWithValue(
            const UiPrefsState(uiScale: 1.20, fontSizeScale: 1.15),
          ),
        ],
        child: const PersonalOsApp(),
      ),
    );
    await _pumpFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(DesktopSidebar),
        matching: find.text('Задачи'),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('Нет задач в разделе «Входящие»'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(DesktopSidebar),
        matching: find.text('Настройки'),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('Масштаб интерфейса'), findsOneWidget);

      // Dynamically switch UI scale to 85% via Settings chip and verify hit-testing still works.
      await tester.tap(find.byTooltip('Разделы настроек'));
      await _pumpFrames(tester);
      await tester.tap(find.text('Оформление').last);
      await _pumpFrames(tester);
      await tester.scrollUntilVisible(
        find.text('85%').last,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(find.text('85%').last);
      await _pumpFrames(tester);
      await tester.tap(find.text('85%').last);
      await _pumpFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(DesktopSidebar),
        matching: find.text('Привычки'),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('Нет активных привычек'), findsOneWidget);

    await _unmountAndClose(tester, db);
  });
}
