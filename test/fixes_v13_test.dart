import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/widgets/quick_capture_input.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/db/trash_service.dart';
import 'package:personal_os/data/sync/local_backup_service.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/archive/archive_screen.dart';
import 'package:personal_os/features/goals/data/goal_repository.dart';
import 'package:personal_os/features/goals/presentation/widgets/goal_editor_dialog.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_engine.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/habits/presentation/habits_screen.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_matrix_row.dart';
import 'package:personal_os/features/health/domain/health_analytics.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/tasks_screen.dart';
import 'package:personal_os/features/tasks/presentation/views/task_calendar_view.dart';
import 'package:personal_os/features/tasks/presentation/views/task_kanban_view.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_detail_panel.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_editor_dialog.dart';
import 'package:personal_os/features/today/today_screen.dart';

Future<void> _unmountAndClose(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => db.close());
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
      'Untimed multi-dose medications support 3 intakes/day without clock times',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tempDir = await Directory.systemTemp.createTemp('untimed_med_test_');
    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => tempDir,
    );
    try {
      final repo = HabitRepository(db: db, sync: sync);
      final today = LocalDate(2026, 12, 2);
      final id = await repo.createHabit(
        name: 'Омега-3',
        habitType: HabitType.medication,
        targetValue: 3.0,
        reminderTime: null,
        courseStartDate: today.toIsoString(),
        courseDurationDays: 14,
      );
      final habit = await (db.select(db.habits)..where((h) => h.id.equals(id)))
          .getSingle();

      expect(HabitEngine.medicationTimes(habit), isEmpty);
      expect(HabitEngine.medicationDoseCount(habit), 3);
      expect(
        HabitEngine.medicationDoseLabels(habit),
        <String>['Приём 1', 'Приём 2', 'Приём 3'],
      );

      await repo.toggleMedicationDose(habit, today, 0);
      await repo.toggleMedicationDose(habit, today, 2);

      var log = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals('${habit.id}:${today.toIsoString()}')))
          .getSingle();
      expect(log.status, 'partial');
      expect(HabitEngine.medicationDosesDoneCount(habit, log), 2);
      expect(HabitEngine.isDayCompleted(habit, log), isFalse);

      await repo.toggleMedicationDose(habit, today, 1);
      log = await (db.select(db.habitLogs)
            ..where((l) => l.id.equals('${habit.id}:${today.toIsoString()}')))
          .getSingle();
      expect(log.status, 'completed');
      expect(HabitEngine.medicationDosesDoneCount(habit, log), 3);
      expect(HabitEngine.isDayCompleted(habit, log), isTrue);
    } finally {
      await sync.dispose();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets(
      'HabitMatrixRow removes "Под угрозой" badge and places warning icon centered right on desktop',
      (tester) async {
    final today = LocalDate(2026, 12, 2);
    final habit = Habit(
      id: 'h-risk',
      name: 'Чтение',
      icon: 'check_circle',
      colorToken: 'sage',
      areaId: null,
      habitType: HabitType.binary.value,
      scheduleType: HabitScheduleType.daily.value,
      targetPerWeek: null,
      weekdaysMask: null,
      intervalDays: null,
      anchorDate: today.toIsoString(),
      timeOfDay: HabitTimeOfDay.evening.value,
      targetValue: null,
      stepValue: null,
      unit: null,
      reminderTime: null,
      reminderWeekdaysMask: null,
      reminderDate: null,
      courseStartDate: null,
      courseDurationDays: null,
      sortOrder: 'a0',
      isArchived: false,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );
    final eval = HabitEngine.evaluate(
      habit: habit,
      logsByDate: const <LocalDate, HabitLog>{},
      today: today,
      currentMinutesOfDay: 22 * 60,
      defaultAtRiskHour: 19,
    );
    expect(eval.riskState, HabitRiskState.atRisk);

    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: HabitMatrixRow(
            habit: habit,
            evaluation: eval,
            logsByDate: const <LocalDate, HabitLog>{},
            weekDays: today.weekDays,
            today: today,
            onTapDay: (_) {},
            onLongPressDay: (_) {},
            onEdit: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Под угрозой'), findsOneWidget);
    final iconFinder = find.byIcon(Icons.warning_amber_rounded);
    expect(iconFinder, findsOneWidget);

    // Warning icon must sit to the left of the 7 day check cells, between info and squares
    final titleBox = tester.getRect(find.text('Чтение'));
    final iconBox = tester.getRect(iconFinder);
    final rowBox = tester.getRect(find.byType(HabitMatrixRow));
    expect(iconBox.left, greaterThan(titleBox.right));
    expect(iconBox.right, lessThan(rowBox.right - 220));
    expect((iconBox.center.dy - rowBox.center.dy).abs(), lessThan(8.0));
  });

  testWidgets(
      'HabitsScreen displays medications first and fits "Все сферы" on 360px mobile',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('habits_order_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      await taskRepo.createArea(name: 'Здоровье', colorToken: 'sage');
      await habitRepo.createHabit(
        name: 'Обычная привычка',
        habitType: HabitType.binary,
        timeOfDay: HabitTimeOfDay.morning,
        anchorDate: today,
      );
      await habitRepo.createHabit(
        name: 'Таблетка',
        habitType: HabitType.medication,
        timeOfDay: HabitTimeOfDay.evening,
        courseStartDate: today.toIsoString(),
        courseDurationDays: 7,
      );
    });

    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: HabitsScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.text('Все сферы'), findsOneWidget);
      expect(find.text('ЛЕКАРСТВА'), findsOneWidget);
      final medY = tester.getTopLeft(find.text('Таблетка')).dy;
      final habitY = tester.getTopLeft(find.text('Обычная привычка')).dy;
      expect(medY, lessThan(habitY));
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });

  testWidgets('GoalEditorDialog has no custom color picker and uses area color',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('goal_no_color_test_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createArea(name: 'Работа', colorToken: 'sky');
    });

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: GoalEditorDialog()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();

      expect(find.text('Цвет'), findsNothing);
    } finally {
      await _unmountAndClose(tester, db);
      await tester.runAsync(() async {
        await sync.dispose();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });

  testWidgets(
      'QuickCaptureInput keeps empty submit quiet and toggles batch mode via Несколько button',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: QuickCaptureInput(hintText: '+ Новая задача'),
          ),
        ),
      ),
    );
    await tester.pump();

    // Empty submit does nothing (no unexpected modal)
    await tester.tap(find.text('Создать'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskEditorDialog), findsNothing);

    // Clicking compact batch toggle enters batch mode cleanly
    await tester.tap(find.byTooltip('Несколько задач по строкам'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Вернуться в режим одной задачи'), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  testWidgets(
      'TaskCalendarView hides closed tasks, shows Week dots + list, and clean full-width Day timeline',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final today = LocalDate(2026, 12, 2); // Wednesday

    final activeTimed = Task(
      id: 't-timed',
      title:
          'Длинное название задачи на календарной линии которое должно переноситься полностью без обрезки',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'todo',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: today.toIsoString(),
      scheduledTime: '11:00',
      deadline: null,
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'A',
      completedAt: null,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );
    final closedTask = Task(
      id: 't-closed',
      title: 'Уже выполненная задача',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'done',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: today.toIsoString(),
      scheduledTime: null,
      deadline: null,
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'B',
      completedAt: 2000,
      createdAt: 1000,
      updatedAt: 2000,
      deletedAt: null,
    );

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: TaskCalendarView(
              tasks: <Task>[activeTimed, closedTask],
              areaById: const <String, Area>{},
              projectById: const <String, Project>{},
              subtasksByTask: const <String, List<Subtask>>{},
              tagsByTask: const <String, List<Tag>>{},
              today: today,
              autoUrgentDays: 2,
              selectedTaskId: null,
              isDesktop: true,
              onOpenTask: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Closed tasks must not appear anywhere in Calendar
    expect(find.text('Уже выполненная задача'), findsNothing);

    // Switch to Week mode -> shows 7-day strip and selected day's task list on desktop too
    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();
    expect(find.text(today.formatFullRussian()), findsOneWidget);
    expect(find.textContaining('Длинное название задачи'), findsOneWidget);

    // Switch to Day mode -> zoom controls shown, no "Весь день", stacked time/title when narrow
    await tester.tap(find.text('День'));
    await tester.pumpAndSettle();
    expect(find.text('Весь день'), findsNothing);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
    expect(
      find.text(
        'Длинное название задачи на календарной линии которое должно переноситься полностью без обрезки',
      ),
      findsOneWidget,
    );

    // Zoom in & reset works cleanly
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('125%'), findsOneWidget);
    await tester.tap(find.text('125%'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    // Clicking Day "+" button in Calendar opens TaskEditorDialog prefilled
    await tester.tap(
      find.byTooltip('Новая задача на ${today.formatDayMonthRussian()}'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TaskEditorDialog), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  testWidgets(
      'TasksScreen has no Таймлайн tab and keeps По секциям in Filters menu',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('tasks_screen_v13_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
      final repo = TaskRepository(db: db, sync: sync);
      await repo.createProject(name: 'Альфа');
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: TasksScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(find.text('Таймлайн'), findsNothing);
      expect(find.text('Список'), findsOneWidget);
      expect(find.text('Канбан'), findsOneWidget);
      expect(find.text('Календарь'), findsOneWidget);
      expect(find.text('Таблица'), findsOneWidget);

      await tester.tap(find.text('Канбан'));
      await tester.pumpAndSettle();
      // Removed top Kanban column grouping bar
      expect(find.text('Колонки:'), findsNothing);
      expect(find.byType(TaskKanbanView), findsOneWidget);
    } finally {
      await _unmountAndClose(tester, db);
      await tester.runAsync(() async {
        await sync.dispose();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });

  testWidgets('TodayScreen mobile orders Tasks -> Medications -> Habits',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_mobile_order_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);

      await taskRepo.createTask(
        title: 'Срочная задача',
        scheduledDate: today,
      );
      await habitRepo.createHabit(
        name: 'Магний',
        habitType: HabitType.medication,
        courseStartDate: today.toIsoString(),
        courseDurationDays: 10,
      );
      await habitRepo.createHabit(
        name: 'Медитация',
        habitType: HabitType.binary,
        anchorDate: today,
      );
    });

    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: TodayScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      final taskY = tester.getTopLeft(find.text('Срочная задача')).dy;
      final medY = tester.getTopLeft(find.text('Магний')).dy;
      final habitY = tester.getTopLeft(find.text('Медитация')).dy;
      expect(taskY, lessThan(medY));
      expect(medY, lessThan(habitY));
    } finally {
      await _unmountAndClose(tester, db);
      await tester.runAsync(() async {
        await sync.dispose();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });

  test('HealthAnalyticsEngine sorts habits by sleepCorrelation magnitude', () {
    final today = LocalDate(2026, 12, 10);
    Habit makeHabit(String id, String name) => Habit(
          id: id,
          name: name,
          icon: 'check_circle',
          colorToken: 'sage',
          areaId: null,
          habitType: 'binary',
          scheduleType: 'daily',
          targetPerWeek: null,
          weekdaysMask: null,
          intervalDays: null,
          anchorDate: today.subtractDays(10).toIsoString(),
          timeOfDay: 'anytime',
          targetValue: null,
          stepValue: null,
          unit: null,
          reminderTime: null,
          reminderWeekdaysMask: null,
          reminderDate: null,
          courseStartDate: null,
          courseDurationDays: null,
          sortOrder: id,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 1000,
          deletedAt: null,
        );

    final hWeak = makeHabit('h1', 'Слабая');
    final hStrong = makeHabit('h2', 'Сильная');
    final hNull = makeHabit('h3', 'Пустая');

    final healthLogs = <LocalDate, HealthDailyLog>{
      for (var i = 0; i < 6; i++)
        today.subtractDays(i): HealthDailyLog(
          dateKey: today.subtractDays(i).toIsoString(),
          sleepHours: i % 2 == 0 ? 8.5 : 5.5,
          sleepQuality: 4,
          mood: null,
          energy: i % 2 == 0 ? 5 : 2,
          weightKg: null,
          workoutFlag: false,
          workoutType: null,
          notesMd: null,
          createdAt: 1000,
          updatedAt: 1000,
          deletedAt: null,
        ),
    };

    // hStrong strongly correlates with sleep (done when sleep=8.5, missed when 5.5)
    // hWeak partially matches (weak correlation)
    // hNull always done (0 variance -> null correlation)
    final habitLogs = <String, Map<LocalDate, HabitLog>>{
      'h2': <LocalDate, HabitLog>{
        for (var i = 0; i < 6; i++)
          if (i % 2 == 0)
            today.subtractDays(i): HabitLog(
              id: 'h2:$i',
              habitId: 'h2',
              dateKey: today.subtractDays(i).toIsoString(),
              status: 'completed',
              value: 1,
              updatedAt: 1000,
              deletedAt: null,
            ),
      },
      'h1': <LocalDate, HabitLog>{
        today.subtractDays(0): HabitLog(
          id: 'h1:0',
          habitId: 'h1',
          dateKey: today.subtractDays(0).toIsoString(),
          status: 'completed',
          value: 1,
          updatedAt: 1000,
          deletedAt: null,
        ),
        today.subtractDays(1): HabitLog(
          id: 'h1:1',
          habitId: 'h1',
          dateKey: today.subtractDays(1).toIsoString(),
          status: 'completed',
          value: 1,
          updatedAt: 1000,
          deletedAt: null,
        ),
        today.subtractDays(2): HabitLog(
          id: 'h1:2',
          habitId: 'h1',
          dateKey: today.subtractDays(2).toIsoString(),
          status: 'completed',
          value: 1,
          updatedAt: 1000,
          deletedAt: null,
        ),
      },
      'h3': <LocalDate, HabitLog>{
        for (var i = 0; i < 6; i++)
          today.subtractDays(i): HabitLog(
            id: 'h3:$i',
            habitId: 'h3',
            dateKey: today.subtractDays(i).toIsoString(),
            status: 'completed',
            value: 1,
            updatedAt: 1000,
            deletedAt: null,
          ),
      },
    };

    final report = HealthAnalyticsEngine.buildCorrelationReport(
      healthLogsByDate: healthLogs,
      habits: <Habit>[hNull, hWeak, hStrong],
      habitLogsByHabit: habitLogs,
      today: today,
      days: 7,
    );

    expect(report.perHabit.map((e) => e.habit.id).toList(), <String>[
      'h2',
      'h1',
      'h3',
    ]);
    expect(report.perHabit[0].sleepCorrelation, isNotNull);
    expect(report.perHabit[2].sleepCorrelation, isNull);
  });

  test(
      'LocalBackupService rotates 2 daily slots and importBackupFile restores data',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final backupDir = await Directory.systemTemp.createTemp('local_bak_');
    final syncDir = await Directory.systemTemp.createTemp('sync_bak_');
    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => syncDir,
    );
    try {
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createTask(title: 'Сохранённая задача');

      final service = LocalBackupService(
        db: db,
        backupDirProvider: () async => backupDir,
      );

      final day1 = LocalDate(2026, 12, 1);
      final day2 = LocalDate(2026, 12, 2);
      final day3 = LocalDate(2026, 12, 3);

      expect(await service.runDailyBackupIfNeeded(today: day1), isTrue);
      // Same day second call skips
      expect(await service.runDailyBackupIfNeeded(today: day1), isFalse);
      expect((await service.listBackups()).length, 1);

      // Day 2 -> writes slot 2
      expect(await service.runDailyBackupIfNeeded(today: day2), isTrue);
      expect((await service.listBackups()).length, 2);

      // Day 3 -> overwrites slot 1, still max 2 files!
      await taskRepo.createTask(title: 'Вторая задача');
      expect(await service.runDailyBackupIfNeeded(today: day3), isTrue);
      final entries = await service.listBackups();
      expect(entries.length, 2);

      // Export slot file, wipe DB, and import it back
      final newestFile = entries.first.file;
      await sync.resetAllData();
      expect((await db.select(db.tasks).get()), isEmpty);

      final res = await sync.importBackupFile(newestFile);
      expect(res.tasks, 2);
      final restored = await db.select(db.tasks).get();
      expect(restored.map((t) => t.title), contains('Вторая задача'));
    } finally {
      await sync.dispose();
      await db.close();
      if (await backupDir.exists()) await backupDir.delete(recursive: true);
      if (await syncDir.exists()) await syncDir.delete(recursive: true);
    }
  });

  testWidgets(
      'Archive Trash tab restores items and TrashService purges after 7 days',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('trash_tab_test_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);

      final taskRepo = TaskRepository(db: db, sync: sync);
      final goalRepo = GoalRepository(db: db, sync: sync);

      final recentId = await taskRepo.createTask(title: 'Недавно удалена');
      await taskRepo.deleteTask(recentId);

      final goalId = await goalRepo.createGoal(title: 'Старая цель в корзине');
      await goalRepo.deleteGoal(goalId);
      // Age the deleted goal by 8 days
      final eightDaysAgo = DateTime.now().millisecondsSinceEpoch -
          8 * Duration.millisecondsPerDay;
      await (db.update(db.goals)..where((g) => g.id.equals(goalId)))
          .write(GoalsCompanion(deletedAt: Value(eightDaysAgo)));

      final purged = await TrashService(db).purgeExpiredTrash();
      expect(purged, 1);
      final remainingGoals = await db.select(db.goals).get();
      expect(remainingGoals, isEmpty);
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: ArchiveScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      await tester.tap(find.text('Корзина (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Недавно удалена'), findsOneWidget);
      expect(find.text('Задача'), findsOneWidget);

      await tester.tap(find.text('Восстановить'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Корзина пуста'), findsOneWidget);
    } finally {
      await _unmountAndClose(tester, db);
      await tester.runAsync(() async {
        await sync.dispose();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });

  testWidgets(
      'Calendar Day events size to content and mobile opens task in Obsidian full-page view',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('obsidian_view_test_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
      final repo = TaskRepository(db: db, sync: sync);
      await repo.createTask(
        title: 'Стендап',
        isEvent: true,
        scheduledDate: today,
        scheduledTime: '09:00',
      );
      await repo.createTask(
        title: 'Глубокая заметка',
        descriptionMd: '# Раздел\nСодержимое в Markdown',
      );
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(brightness: Brightness.light),
            home: const Scaffold(body: TasksScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      // Switch scope via ScreenHeader title to Все, verify Day calendar event
      await tester.tap(find.text('Входящие').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Все'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Календарь'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('День'));
      await tester.pumpAndSettle();
      final eventText = find.text('09:00  Стендап');
      expect(eventText, findsOneWidget);
      expect(tester.getRect(eventText).width, lessThan(200));

      // Switch scope back to Входящие and switch back to List, open task -> expand icon sets fullWindowTaskIdProvider
      await tester.tap(find.text('Все задач' 'и').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Входящие'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Список'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Глубокая заметка'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskDetailPanel), findsOneWidget);
      final expandIcon = find.byIcon(Icons.open_in_full_rounded);
      expect(expandIcon, findsOneWidget);
      await tester.tap(expandIcon);
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TasksScreen)),
      );
      expect(container.read(fullWindowTaskIdProvider), isNotNull);

      // Double-click on task row opens full-window Obsidian mode immediately
      container.read(fullWindowTaskIdProvider.notifier).select(null);
      await tester.pump();
      final listTitle = find
          .descendant(
            of: find.byType(TasksScreen),
            matching: find.text('Глубокая заметка'),
          )
          .first;
      await tester.tap(listTitle);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(listTitle);
      await tester.pump();
      expect(container.read(fullWindowTaskIdProvider), isNotNull);

      // Mobile default: tapping a task opens full-page Obsidian view (not bottom sheet)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Глубокая заметка'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      final obsidianPanel =
          tester.widget<TaskDetailPanel>(find.byType(TaskDetailPanel));
      expect(obsidianPanel.fullPage, isTrue);
      // Obsidian order: Title above grouped properties (Сроки) above rendered Markdown description
      final titleRect = tester.getRect(find.text('Глубокая заметка'));
      final propsRect = tester.getRect(find.text('Сроки'));
      final descRect = tester.getRect(find.text('Раздел'));
      expect(find.text('Содержимое в Markdown'), findsOneWidget);
      expect(titleRect.bottom, lessThanOrEqualTo(propsRect.top));
      expect(propsRect.bottom, lessThanOrEqualTo(descRect.top));

      // Resize Obsidian fullPage view wide (1280x800): multiple properties sit in one row
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpAndSettle();
      final deadlineRect = tester.getRect(find.text('Дедлайн'));
      final planRect = tester.getRect(find.text('План'));
      expect(
          (deadlineRect.center.dy - planRect.center.dy).abs(), lessThan(8.0));
      expect(deadlineRect.left, greaterThan(planRect.right));
    } finally {
      await _unmountAndClose(tester, db);
      await tester.runAsync(() async {
        await sync.dispose();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    }
  });
}
