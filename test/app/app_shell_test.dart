import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/app.dart';
import 'package:personal_os/app/shell/desktop_sidebar.dart';
import 'package:personal_os/app/shell/mobile_bottom_nav.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/presentation/analytics/habit_detail_panel.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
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

  testWidgets('Desktop shell (>= 840px) renders Pure Black canvas and navigates all 5 modules + Settings',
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
    expect(find.text('Задачи'), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(find.text('Цели'), findsOneWidget);
    expect(find.text('Здоровье'), findsOneWidget);
    expect(find.text('Локальный режим'), findsOneWidget);
    expect(find.text('Синхронизировать'), findsOneWidget);
    expect(find.text('Настройки'), findsOneWidget);

    // Switch to Tasks
    await tester.tap(find.text('Задачи'));
    await _pumpFrames(tester);
    expect(find.text('Нет задач в разделе «Входящие»'), findsOneWidget);

    // Switch to Habits
    await tester.tap(find.text('Привычки'));
    await _pumpFrames(tester);
    expect(find.text('Нет активных привычек'), findsOneWidget);

    // Switch to Goals & Reviews
    await tester.tap(find.text('Цели'));
    await _pumpFrames(tester);
    expect(find.text('Цели и ревью'), findsOneWidget);
    expect(find.text('Нет целей'), findsOneWidget);

    // Switch to Health & State
    await tester.tap(find.text('Здоровье'));
    await _pumpFrames(tester);
    expect(find.text('Здоровье и состояние'), findsOneWidget);
    expect(find.text('Качество сна (1–5)'), findsOneWidget);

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

  testWidgets('Mobile shell (< 840px) renders bottom nav with 5 modules and drawer',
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
    expect(find.text('Задачи'), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(find.text('Цели'), findsOneWidget);
    expect(find.text('Здоровье'), findsOneWidget);

    await tester.tap(find.text('Задачи'));
    await _pumpFrames(tester);
    expect(find.text('Нет задач в разделе «Входящие»'), findsOneWidget);

    await tester.tap(find.text('Привычки'));
    await _pumpFrames(tester);
    expect(find.text('Нет активных привычек'), findsOneWidget);

    await tester.tap(find.text('Цели'));
    await _pumpFrames(tester);
    expect(find.text('Цели и ревью'), findsOneWidget);

    await tester.tap(find.text('Здоровье'));
    await _pumpFrames(tester);
    expect(find.text('Здоровье и состояние'), findsOneWidget);

    // Open drawer and navigate to Settings
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await _pumpFrames(tester);
    expect(find.text('СФЕРЫ И ПРОЕКТЫ'), findsOneWidget);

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

    // Tap delete icon in TaskDetailPanel -> confirmation dialog appears
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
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
    expect(find.text('СФЕРЫ И ПРОЕКТЫ'), findsOneWidget);

    await tester.runAsync(() => tester.binding.handlePopRoute());
    await _pumpFrames(tester);
    expect(find.text('СФЕРЫ И ПРОЕКТЫ'), findsNothing);
    expect(find.byType(MobileBottomNav), findsOneWidget);

    // 3. Switch to Привычки, open HabitDetailPanel bottom sheet -> system Back closes sheet
    await tester.tap(find.text('Привычки'));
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
}
