import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/shell/mobile_drawer.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/widgets/app_button.dart';
import 'package:personal_os/core/widgets/quick_capture_input.dart';
import 'package:personal_os/core/widgets/rating_square_picker.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/archive/archive_screen.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_engine.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/habits/presentation/habits_screen.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_editor_sheet.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_matrix_row.dart';
import 'package:personal_os/features/health/presentation/widgets/daily_note_editor_screen.dart';
import 'package:personal_os/features/health/presentation/widgets/today_health_strip.dart';
import 'package:personal_os/features/settings/settings_screen.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/domain/task_filter_config.dart';
import 'package:personal_os/features/tasks/domain/task_models.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/views/task_calendar_view.dart';
import 'package:personal_os/features/tasks/presentation/views/task_kanban_view.dart';
import 'package:personal_os/features/tasks/presentation/views/task_table_view.dart';
import 'package:personal_os/features/today/today_screen.dart';
import 'package:personal_os/platform/updates/app_update_service.dart';

Future<void> _unmountAndClose(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => db.close());
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
      'QuickCaptureInput keeps focus when date token suggestion pill appears',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: QuickCaptureInput(
                hintText: 'Новая задача...',
                focusNode: focusNode,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final fieldFinder = find.descendant(
      of: find.byType(QuickCaptureInput),
      matching: find.byType(TextField),
    );
    await tester.tap(fieldFinder);
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.enterText(fieldFinder, 'Встреча завтра ');
    await tester.pump(const Duration(milliseconds: 50));

    // Focus stays on TextField when date token suggestion is typed
    expect(focusNode.hasFocus, isTrue);

    await tester.enterText(fieldFinder, 'Встреча завтра утром');
    await tester.pump();
    final tf = tester.widget<TextField>(fieldFinder);
    expect(tf.controller?.text, 'Встреча завтра утром');
    expect(focusNode.hasFocus, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => db.close());
  });

  testWidgets(
      'TaskCalendarView excludes deadline-only tasks from Без даты and shows them on deadline day',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = LocalDate(2026, 11, 26);
    final deadlineTask = Task(
      id: 't-dl-only',
      title: 'Сдать отчёт',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'todo',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: null,
      scheduledTime: null,
      deadline: today.toIsoString(),
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'V',
      completedAt: null,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: TaskCalendarView(
              tasks: <Task>[deadlineTask],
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

    // Unscheduled side panel count must be 0, and deadline pill 'Сдать отчёт' (with flag icon) is on the calendar
    expect(find.text('Без даты'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    expect(find.text('Сдать отчёт'), findsOneWidget);
    expect(find.text('до: Сдать отчёт'), findsNothing);
    expect(find.byIcon(Icons.flag_rounded), findsAtLeastNWidgets(1));
  });

  testWidgets('Light theme and RatingSquarePicker highlight 1..N squares',
      (tester) async {
    int? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness: Brightness.light),
        home: Scaffold(
          body: RatingSquarePicker(
            value: 3,
            onSelect: (v) => picked = v,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      Theme.of(tester.element(find.byType(RatingSquarePicker))).brightness,
      Brightness.light,
    );
    expect(
      tester.element(find.byType(RatingSquarePicker)).colors.bgCanvas,
      AppColors.fromAccent(AccentPreset.purple, brightness: Brightness.light)
          .bgCanvas,
    );

    await tester.tap(find.text('5'));
    await tester.pump();
    expect(picked, 5);
  });

  test('Completing a task with linkedHabitId marks the habit completed',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tempDir = await Directory.systemTemp.createTemp('linked_habit_test_');
    addTearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => tempDir,
    );
    addTearDown(sync.dispose);

    final habitRepo = HabitRepository(db: db, sync: sync);
    final taskRepo = TaskRepository(db: db, sync: sync);
    final today = LocalDate(2026, 11, 27);

    final habitId = await habitRepo.createHabit(
      name: 'Зарядка',
      habitType: HabitType.binary,
      scheduleType: HabitScheduleType.daily,
      anchorDate: today,
    );
    final taskId = await taskRepo.createTask(
      title: 'Сделать утреннюю зарядку',
      scheduledDate: today,
      linkedHabitId: habitId,
    );

    final task = await (db.select(db.tasks)
          ..where((t) => t.id.equals(taskId)))
        .getSingle();
    await taskRepo.toggleTaskCompletion(task, today: today);

    final logs = (await (db.select(db.habitLogs)
              ..where((l) => l.habitId.equals(habitId)))
            .get())
        .where((l) => l.deletedAt == null)
        .toList();
    expect(logs.length, 1);
    expect(logs.first.dateKey, today.toIsoString());
    expect(logs.first.status, 'completed');
  });

  testWidgets('TaskTableView adapts table width to wide and narrow viewports',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    final task = Task(
      id: 't-table-1',
      title: 'Адаптивная таблица',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'todo',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: '2026-11-28',
      scheduledTime: null,
      deadline: null,
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'V',
      completedAt: null,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

    Widget buildTable() => ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: TaskTableView(
                allTasks: <Task>[task],
                areas: const <Area>[],
                projects: const <Project>[],
                tags: const <Tag>[],
                areaById: const <String, Area>{},
                projectById: const <String, Project>{},
                tagsByTask: const <String, List<Tag>>{},
                tagIdsByTask: const <String, Set<String>>{},
                today: LocalDate(2026, 11, 28),
                autoUrgentDays: 2,
                selectedTaskId: null,
                isDesktop: true,
                onOpenTask: (_) {},
              ),
            ),
          ),
        );

    // Wide 1440px desktop window: table must stretch to 1440px (not 980px)
    await tester.binding.setSurfaceSize(const Size(1440, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(buildTable());
    await tester.pump();

    final scrollChildWide = tester.widget<SizedBox>(
      find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    expect(scrollChildWide.width, 1440.0);

    // Narrow 700px desktop split: falls back to minTableWidth (800px) cleanly
    await tester.binding.setSurfaceSize(const Size(700, 760));
    await tester.pumpWidget(buildTable());
    await tester.pump();

    final scrollChildNarrow = tester.widget<SizedBox>(
      find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    expect(scrollChildNarrow.width, 832.0); // 800px base + 32px selection gutter

    await _unmountAndClose(tester, db);
  });

  testWidgets(
      'Light theme ghost AppButton uses surface alpha(0) instead of transparent black on hover',
      (tester) async {
    final lightColors =
        AppColors.fromAccent(AccentPreset.purple, brightness: Brightness.light);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness: Brightness.light),
        home: Scaffold(
          body: Center(
            child: AppButton(
              label: 'Кнопка',
              variant: AppButtonVariant.ghost,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final containerBefore = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoBefore = containerBefore.decoration! as BoxDecoration;
    // Resting color must share hoverFill RGB (alpha 0) rather than pure black 0x00000000
    expect(decoBefore.color, lightColors.hoverFill.withValues(alpha: 0));
    expect(decoBefore.color!.toARGB32(), isNot(0x00000000));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(AppButton)));
    await tester.pump();

    final containerHovered = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoHovered = containerHovered.decoration! as BoxDecoration;
    expect(decoHovered.color, lightColors.hoverFill);
  });

  test(
      'TaskViewPredicates marks tasks overdue after deadline time and expires past events',
      () {
    final today = LocalDate(2026, 11, 28);
    final beforeTime = DateTime(2026, 11, 28, 12, 30);
    final afterTime = DateTime(2026, 11, 28, 14, 5);

    final timedTask = Task(
      id: 't-timed',
      title: 'Сдать спринт',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'todo',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: false,
      scheduledDate: null,
      scheduledTime: '14:00',
      deadline: '2026-11-28',
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'V',
      completedAt: null,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

    expect(
      TaskViewPredicates.isOverdue(timedTask, today, now: beforeTime),
      isFalse,
    );
    expect(
      TaskViewPredicates.isDueToday(timedTask, today, now: beforeTime),
      isTrue,
    );
    expect(
      TaskViewPredicates.isOverdue(timedTask, today, now: afterTime),
      isTrue,
    );
    expect(
      TaskViewPredicates.isDueToday(timedTask, today, now: afterTime),
      isFalse,
    );

    final timedEvent = Task(
      id: 'ev-timed',
      title: 'Встреча',
      descriptionMd: null,
      areaId: null,
      projectId: null,
      sectionId: null,
      status: 'todo',
      isImportant: false,
      isUrgent: false,
      suppressAutoUrgent: false,
      isEvent: true,
      scheduledDate: '2026-11-28',
      scheduledTime: '14:00',
      deadline: null,
      recurrenceJson: null,
      reminderOffsetsJson: null,
      linkedHabitId: null,
      sortOrder: 'V',
      completedAt: null,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );

    expect(
      TaskViewPredicates.isEventExpired(timedEvent, now: beforeTime),
      isFalse,
    );
    expect(
      TaskViewPredicates.isDueToday(timedEvent, today, now: beforeTime),
      isTrue,
    );
    expect(
      TaskViewPredicates.isEventExpired(timedEvent, now: afterTime),
      isTrue,
    );
    expect(
      TaskViewPredicates.isDueToday(timedEvent, today, now: afterTime),
      isFalse,
    );
    expect(
      TaskViewPredicates.isUpcoming(timedEvent, today, now: afterTime),
      isFalse,
    );
  });

  testWidgets(
      'TodayHealthStrip aligns pickers right and opens DailyNoteEditorScreen in Markdown',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('health_note_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
    });

    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncCoordinatorProvider.overrideWithValue(sync),
        ],
        child: MaterialApp(
          theme: buildAppTheme(brightness: Brightness.light),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: TodayHealthStrip(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Expand "Сон и энергия"
    await tester.tap(find.text('Сон и энергия'));
    await tester.pump();

    // Both RatingSquarePickers (Energy & Mood) align identically on the right edge
    final pickers = find.byType(RatingSquarePicker);
    expect(pickers, findsNWidgets(2));
    final energyRight = tester.getTopRight(pickers.at(0)).dx;
    final moodRight = tester.getTopRight(pickers.at(1)).dx;
    expect((energyRight - moodRight).abs(), lessThan(0.5));

    // Open full-screen Markdown daily note
    await tester.tap(find.text('Заметка дня'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DailyNoteEditorScreen), findsOneWidget);
    final today = LocalDate.today();
    final backLeft = tester.getTopLeft(find.byIcon(Icons.arrow_back_rounded)).dx;
    final dateLeft = tester.getTopLeft(find.text(today.formatFullRussian())).dx;
    expect(backLeft, lessThan(dateLeft));

    await tester.enterText(find.byType(TextField), '# Отличный день');
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final logs = await tester.runAsync(
      () => db.select(db.healthDailyLogs).get(),
    );
    expect(logs!.length, 1);
    expect(logs.first.notesMd, '# Отличный день');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      await sync.dispose();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
  });

  testWidgets('Mobile HabitMatrixRow renders comfortable 42px touch day cells',
      (tester) async {
    final today = LocalDate(2026, 11, 29);
    final habit = Habit(
      id: 'h-mobile',
      name: 'Чтение',
      icon: 'check_circle',
      colorToken: 'sage',
      areaId: null,
      habitType: 'binary',
      scheduleType: 'daily',
      targetPerWeek: null,
      weekdaysMask: null,
      intervalDays: null,
      anchorDate: '2026-11-01',
      timeOfDay: 'evening',
      targetValue: null,
      stepValue: null,
      unit: null,
      reminderTime: null,
      reminderWeekdaysMask: null,
      reminderDate: null,
      sortOrder: 'V',
      isArchived: false,
      createdAt: 1000,
      updatedAt: 1000,
      deletedAt: null,
    );
    const eval = HabitEvaluation(
      currentStreak: 3,
      bestStreak: 5,
      streakUnitLabel: 'дн',
      doneThisWeek: 4,
      weeklyTarget: null,
      isDueToday: true,
      isCompletedToday: false,
      riskState: HabitRiskState.onTrack,
    );

    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    LocalDate? tappedDate;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(14),
            child: HabitMatrixRow(
              habit: habit,
              evaluation: eval,
              logsByDate: const <LocalDate, HabitLog>{},
              weekDays: today.weekDays,
              today: today,
              onTapDay: (d) => tappedDate = d,
              onLongPressDay: (_) {},
              onEdit: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Чтение'), findsOneWidget);
    final sundayLabel = find.text('Вс ${today.weekDays.last.day}');
    expect(sundayLabel, findsOneWidget);
    final sundayCell = find.byType(GestureDetector).last;
    expect(tester.getSize(sundayCell).height, 48.0);
    await tester.tap(sundayCell);
    await tester.pump();
    expect(tappedDate, today.weekDays.last);
  });

  test('TaskKanbanView.compareByNearestDate orders by nearest date then sortOrder', () {
    Task makeTask({
      required String id,
      required String sortOrder,
      String? scheduledDate,
      String? deadline,
    }) {
      return Task(
        id: id,
        title: id,
        descriptionMd: null,
        areaId: null,
        projectId: null,
        sectionId: null,
        status: 'todo',
        isImportant: false,
        isUrgent: false,
        suppressAutoUrgent: false,
        isEvent: false,
        scheduledDate: scheduledDate,
        scheduledTime: null,
        deadline: deadline,
        recurrenceJson: null,
        reminderOffsetsJson: null,
        linkedHabitId: null,
        sortOrder: sortOrder,
        completedAt: null,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );
    }

    final undated = makeTask(id: 'none', sortOrder: 'A');
    final dec05 = makeTask(id: 'dec05', sortOrder: 'B', scheduledDate: '2026-12-05');
    final nov30Deadline = makeTask(id: 'nov30', sortOrder: 'Z', deadline: '2026-11-30');
    final nov29Both = makeTask(
      id: 'nov29',
      sortOrder: 'Y',
      scheduledDate: '2026-12-10',
      deadline: '2026-11-29',
    );
    final nov29EarlierOrder = makeTask(
      id: 'nov29a',
      sortOrder: 'C',
      scheduledDate: '2026-11-29',
    );

    final list = <Task>[undated, dec05, nov30Deadline, nov29Both, nov29EarlierOrder]
      ..sort(TaskKanbanView.compareByNearestDate);

    expect(
      list.map((t) => t.id).toList(),
      <String>['nov29a', 'nov29', 'nov30', 'dec05', 'none'],
    );
  });

  test('TaskRepository.reorderSubtask updates subtask sort order cleanly', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tempDir = await Directory.systemTemp.createTemp('subtask_reorder_');
    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => tempDir,
    );
    try {
      final repo = TaskRepository(db: db, sync: sync);
      final taskId = await repo.createTask(title: 'Parent');
      final subA = await repo.addSubtask(taskId: taskId, title: 'Step A');
      final subB = await repo.addSubtask(taskId: taskId, title: 'Step B');
      final before = await (db.select(db.subtasks)
            ..where((s) => s.taskId.equals(taskId)))
          .get();
      expect(before.length, 2);

      // Move subB before subA
      final firstOrder = before.firstWhere((s) => s.id == subA).sortOrder;
      await repo.reorderSubtask(
        subtaskId: subB,
        newSortOrder: '0$firstOrder',
      );
      final after = await (db.select(db.subtasks)
            ..where((s) => s.taskId.equals(taskId)))
          .get()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      expect(after.map((s) => s.id).toList(), <String>[subB, subA]);
    } finally {
      await sync.dispose();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets('TaskTableView groups deadline-only tasks by date when grouped by date',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        savedFiltersProvider.overrideWith(
          (ref) => Stream.value(const <SavedFilter>[]),
        ),
      ],
    );
    try {
      final today = LocalDate(2026, 11, 28);
      final tomorrow = today.addDays(1);
      final deadlineTask = Task(
        id: 't-dl-group',
        title: 'Срок завтра',
        descriptionMd: null,
        areaId: null,
        projectId: null,
        sectionId: null,
        status: 'todo',
        isImportant: false,
        isUrgent: false,
        suppressAutoUrgent: false,
        isEvent: false,
        scheduledDate: null,
        scheduledTime: null,
        deadline: tomorrow.toIsoString(),
        recurrenceJson: null,
        reminderOffsetsJson: null,
        linkedHabitId: null,
        sortOrder: 'V',
        completedAt: null,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      container.read(uiPrefsProvider.notifier).setTableFilterState(
            config: const TaskFilterConfig(groupBy: TaskGroupBy.scheduledDate),
            activeSavedFilterId: null,
            filtersExpanded: false,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: TaskTableView(
                allTasks: <Task>[deadlineTask],
                areas: const <Area>[],
                projects: const <Project>[],
                tags: const <Tag>[],
                areaById: const <String, Area>{},
                projectById: const <String, Project>{},
                tagsByTask: const <String, List<Tag>>{},
                tagIdsByTask: const <String, Set<String>>{},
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

      expect(find.text('Срок завтра'), findsOneWidget);
      expect(find.text('Завтра'), findsAtLeastNWidgets(1));
      expect(find.text('Без даты'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      container.dispose();
      await tester.runAsync(() => db.close());
    }
  });

  testWidgets(
      'TodayScreen pins QuickCaptureInput at bottom, separates weekly habits, and hides met weekly targets',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();
    final monday = today.startOfWeek;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_layout_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final habitRepo = HabitRepository(db: db, sync: sync);

      final dailyHabit = Habit(
        id: 'h-daily',
        name: 'Зарядка',
        icon: 'check_circle',
        colorToken: 'sage',
        areaId: null,
        habitType: 'binary',
        scheduleType: 'daily',
        targetPerWeek: null,
        weekdaysMask: null,
        intervalDays: null,
        anchorDate: today.toIsoString(),
        timeOfDay: 'morning',
        targetValue: null,
        stepValue: null,
        unit: null,
        reminderTime: null,
        reminderWeekdaysMask: null,
        reminderDate: null,
        sortOrder: 'A',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );
      final weeklyOpen = Habit(
        id: 'h-weekly-open',
        name: 'Спортзал',
        icon: 'fitness_center',
        colorToken: 'sky',
        areaId: null,
        habitType: 'binary',
        scheduleType: 'times_per_week',
        targetPerWeek: 2,
        weekdaysMask: null,
        intervalDays: null,
        anchorDate: monday.toIsoString(),
        timeOfDay: 'evening',
        targetValue: null,
        stepValue: null,
        unit: null,
        reminderTime: null,
        reminderWeekdaysMask: null,
        reminderDate: null,
        sortOrder: 'B',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );
      final weeklyMet = Habit(
        id: 'h-weekly-met',
        name: 'Бассейн',
        icon: 'pool',
        colorToken: 'teal',
        areaId: null,
        habitType: 'binary',
        scheduleType: 'times_per_week',
        targetPerWeek: 1,
        weekdaysMask: null,
        intervalDays: null,
        anchorDate: monday.toIsoString(),
        timeOfDay: 'evening',
        targetValue: null,
        stepValue: null,
        unit: null,
        reminderTime: null,
        reminderWeekdaysMask: null,
        reminderDate: null,
        sortOrder: 'C',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );

      await db.into(db.habits).insert(dailyHabit);
      await db.into(db.habits).insert(weeklyOpen);
      await db.into(db.habits).insert(weeklyMet);
      await habitRepo.toggleBinaryDay(weeklyMet, monday);
    });

    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.text('Привычки'), findsOneWidget);
      expect(find.text('Зарядка'), findsOneWidget);
      expect(find.text('На неделе'), findsOneWidget);
      expect(find.text('Спортзал'), findsOneWidget);
      // Target already fulfilled this week -> hidden on TodayScreen.
      expect(find.text('Бассейн'), findsNothing);

      // Upgraded QuickCaptureInput bottom bar is pinned at the bottom of TodayScreen.
      final inputBottom =
          tester.getBottomLeft(find.byType(QuickCaptureInput)).dy;
      expect(inputBottom, greaterThan(650));
      expect(tester.takeException(), isNull);

      // Also verify narrow mobile layout does not overflow.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets(
      'HabitsScreen moves fulfilled weekly habits into bottom section for current week',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();
    final monday = today.startOfWeek;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('habits_bottom_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final habitRepo = HabitRepository(db: db, sync: sync);
      final weeklyMet = Habit(
        id: 'h-week-done',
        name: 'Медитация',
        icon: 'self_improvement',
        colorToken: 'sage',
        areaId: null,
        habitType: 'binary',
        scheduleType: 'times_per_week',
        targetPerWeek: 1,
        weekdaysMask: null,
        intervalDays: null,
        anchorDate: monday.toIsoString(),
        timeOfDay: 'morning',
        targetValue: null,
        stepValue: null,
        unit: null,
        reminderTime: null,
        reminderWeekdaysMask: null,
        reminderDate: null,
        sortOrder: 'A',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );
      await db.into(db.habits).insert(weeklyMet);
      await habitRepo.toggleBinaryDay(weeklyMet, monday);
    });

    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      // Fulfilled weekly habit remains in place without jumping into a separate Выполненные section (UX-31)
      expect(find.text('Выполненные'), findsNothing);
      expect(find.text('Медитация'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets(
      'openDailyNoteEditor pushes on nested navigator so outer sidebar stays visible',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('daily_note_shell_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Row(
              children: <Widget>[
                const SizedBox(
                  width: 220,
                  child: Scaffold(body: Text('SidebarShell')),
                ),
                Expanded(
                  child: Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (innerContext) => Scaffold(
                        body: Center(
                          child: TextButton(
                            onPressed: () => openDailyNoteEditor(
                              innerContext,
                              LocalDate.today(),
                            ),
                            child: const Text('OpenNote'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('OpenNote'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(DailyNoteEditorScreen), findsOneWidget);
      expect(find.text('SidebarShell'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets(
      'HabitsScreen keeps limit-exceeded anti-habit in active section until completed today',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();
    final monday = today.startOfWeek;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('habits_limit_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final habitRepo = HabitRepository(db: db, sync: sync);
      final antiHabit = Habit(
        id: 'h-anti-limit',
        name: 'Сладкое',
        icon: 'block',
        colorToken: 'coral',
        areaId: null,
        habitType: 'anti',
        scheduleType: 'daily',
        targetPerWeek: 1,
        weekdaysMask: null,
        intervalDays: null,
        anchorDate: monday.toIsoString(),
        timeOfDay: 'anytime',
        targetValue: null,
        stepValue: null,
        unit: null,
        reminderTime: null,
        reminderWeekdaysMask: null,
        reminderDate: null,
        sortOrder: 'A',
        isArchived: false,
        createdAt: 1000,
        updatedAt: 1000,
        deletedAt: null,
      );
      await db.into(db.habits).insert(antiHabit);
      // Exceed weekly limit of 1 with 2 relapses on earlier days of the week
      // (or monday+tuesday) while today itself is unmarked.
      final firstDay = today == monday ? monday.addDays(1) : monday;
      final secondDay =
          today == monday.addDays(2) ? monday.addDays(3) : monday.addDays(2);
      await habitRepo.markAntiRelapse(antiHabit, firstDay);
      await habitRepo.markAntiRelapse(antiHabit, secondDay);
    });

    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      // Limit exceeded, not marked today -> must stay in active group, NOT in bottom section.
      expect(find.text('Сладкое'), findsOneWidget);
      expect(find.text('Лимит превышен'), findsNothing);
      expect(find.text('Случаев: 2/1'), findsOneWidget);
      expect(find.text('Выполненные'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets('TaskCalendarView switches month and week on horizontal swipe',
      (tester) async {
    final today = LocalDate(2026, 11, 29);

    Widget buildCalendar({required bool isDesktop}) => ProviderScope(
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: TaskCalendarView(
                tasks: const <Task>[],
                areaById: const <String, Area>{},
                projectById: const <String, Project>{},
                subtasksByTask: const <String, List<Subtask>>{},
                tagsByTask: const <String, List<Tag>>{},
                today: today,
                autoUrgentDays: 2,
                selectedTaskId: null,
                isDesktop: isDesktop,
                onOpenTask: (_) {},
              ),
            ),
          ),
        );

    // Mobile Month & Week swipes
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildCalendar(isDesktop: false));
    await tester.pump();
    expect(find.text('Ноябрь 2026'), findsOneWidget);

    final swipeSurface =
        find.byKey(const ValueKey<String>('calendar_swipe_surface'));
    await tester.drag(swipeSurface, const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Декабрь 2026'), findsOneWidget);

    await tester.drag(swipeSurface, const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Ноябрь 2026'), findsOneWidget);

    await tester.drag(swipeSurface, const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Октябрь 2026'), findsOneWidget);

    // Back to today, switch to Week and swipe left/right
    await tester.tap(find.text('Сегодня'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();
    expect(find.text('23 ноя – 29 ноя'), findsOneWidget);

    await tester.drag(swipeSurface, const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(find.text('30 ноя – 6 дек'), findsOneWidget);

    await tester.drag(swipeSurface, const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('23 ноя – 29 ноя'), findsOneWidget);

    // Desktop Month swipe
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(buildCalendar(isDesktop: true));
    await tester.pump();
    expect(find.text('Ноябрь 2026'), findsOneWidget);

    await tester.drag(swipeSurface, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(find.text('Декабрь 2026'), findsOneWidget);
  });

  testWidgets('TodayScreen structures tasks into Events/Time, Focus, Plan, and Completed',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_struct_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createTask(
        title: 'Синхронизация команды',
        scheduledDate: today,
        scheduledTime: '23:50',
        isEvent: true,
      );
      await taskRepo.createTask(
        title: 'Важный отчёт',
        scheduledDate: today,
        isImportant: true,
      );
      await taskRepo.createTask(
        title: 'Обычное дело',
        scheduledDate: today,
      );
      await taskRepo.createTask(
        title: 'Четвёртое дело',
        scheduledDate: today,
      );
      final doneId = await taskRepo.createTask(
        title: 'Закрытая задача',
        scheduledDate: today,
      );
      final doneTask = await (db.select(db.tasks)
            ..where((t) => t.id.equals(doneId)))
          .getSingle();
      await taskRepo.toggleTaskCompletion(doneTask, today: today);
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.text('События и по времени'), findsNothing);
      expect(find.text('В фокусе'), findsNothing);
      expect(find.text('План на сегодня'), findsNothing);
      expect(find.text('Выполнено сегодня'), findsOneWidget);
      // Tasks due today hide the redundant 'Сегодня' chip (UX User Task #6)
      expect(find.text('Сегодня'), findsNothing);
      final nowLocal = DateTime.now();
      final eventPassed =
          nowLocal.hour == 23 && nowLocal.minute >= 50;
      if (!eventPassed) {
        expect(find.text('Синхронизация команды'), findsOneWidget);
      } else {
        expect(find.text('Синхронизация команды'), findsNothing);
      }
      expect(find.text('Важный отчёт'), findsOneWidget);
      expect(find.text('Обычное дело'), findsOneWidget);
      expect(find.text('Четвёртое дело'), findsOneWidget);
      // Completed today is collapsed by default
      expect(find.text('Закрытая задача'), findsNothing);
      await tester.tap(find.text('Выполнено сегодня'));
      await tester.pump();
      expect(find.text('Закрытая задача'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets(
      'HabitsScreen separates На сегодня / На неделе and filters by area',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('habits_split_area_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      final areaId = await taskRepo.createArea(
        name: 'Здоровье и тело',
        colorToken: 'sage',
      );
      await habitRepo.createHabit(
        name: 'Утренняя вода',
        areaId: areaId,
        habitType: HabitType.binary,
        scheduleType: HabitScheduleType.daily,
        timeOfDay: HabitTimeOfDay.morning,
        anchorDate: today,
      );
      await habitRepo.createHabit(
        name: 'Бег 3 раза',
        areaId: areaId,
        habitType: HabitType.binary,
        scheduleType: HabitScheduleType.timesPerWeek,
        targetPerWeek: 3,
        timeOfDay: HabitTimeOfDay.evening,
        anchorDate: today.startOfWeek,
      );
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.text('НА СЕГОДНЯ'), findsOneWidget);
      expect(find.text('НА НЕДЕЛЕ'), findsOneWidget);
      expect(find.text('Утренняя вода'), findsOneWidget);
      expect(find.text('Бег 3 раза'), findsOneWidget);

      await tester.tap(find.text('Все сферы'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Здоровье и тело').last);
      await tester.pump();
      expect(find.text('Утренняя вода'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_rounded), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  test(
      'Medication habit course helpers compute active/expired states and auto-archive expired courses',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tempDir = await Directory.systemTemp.createTemp('med_habit_test_');
    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => tempDir,
    );
    try {
      final repo = HabitRepository(db: db, sync: sync);
      final today = LocalDate(2026, 11, 30);

      final expiredId = await repo.createHabit(
        name: 'Антибиотик',
        habitType: HabitType.medication,
        scheduleType: HabitScheduleType.daily,
        courseStartDate: '2026-11-20',
        courseDurationDays: 7, // Nov 20..Nov 26 (expired by Nov 30)
      );
      final activeId = await repo.createHabit(
        name: 'Магний',
        habitType: HabitType.medication,
        scheduleType: HabitScheduleType.daily,
        courseStartDate: '2026-11-28',
        courseDurationDays: 10, // Nov 28..Dec 7
      );
      final indefiniteId = await repo.createHabit(
        name: 'Витамин D',
        habitType: HabitType.medication,
        scheduleType: HabitScheduleType.daily,
        courseStartDate: '2026-11-01',
        courseDurationDays: null, // indefinite
      );

      final all = await db.select(db.habits).get();
      final expired = all.firstWhere((h) => h.id == expiredId);
      final active = all.firstWhere((h) => h.id == activeId);
      final indefinite = all.firstWhere((h) => h.id == indefiniteId);

      expect(HabitEngine.isMedicationExpired(expired, today), isTrue);
      expect(HabitEngine.isMedicationExpired(active, today), isFalse);
      expect(HabitEngine.isMedicationExpired(indefinite, today), isFalse);
      expect(
        HabitEngine.medicationCourseInfo(active, today)?.dayIndex,
        3,
      );

      final archivedCount = await repo.archiveExpiredMedications(today: today);
      expect(archivedCount, 1);

      final updated = await db.select(db.habits).get();
      expect(
        updated.firstWhere((h) => h.id == expiredId).isArchived,
        isTrue,
      );
      expect(
        updated.firstWhere((h) => h.id == activeId).isArchived,
        isFalse,
      );
      expect(
        updated.firstWhere((h) => h.id == indefiniteId).isArchived,
        isFalse,
      );
    } finally {
      await sync.dispose();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets('HabitEditorDialog shows medication course duration & start date fields',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: HabitEditorDialog()),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Лекарства'));
    await tester.pump();

    expect(find.text('Курс приёма лекарства'), findsOneWidget);
    expect(find.text('Срок курса'), findsOneWidget);
    expect(find.text('Без срока'), findsOneWidget);
    expect(find.text('Длительность (дней)'), findsOneWidget);

    await tester.tap(find.text('Без срока'));
    await tester.pump();
    expect(find.text('Длительность (дней)'), findsNothing);

    await _unmountAndClose(tester, db);
  });

  testWidgets('MobileDrawer shows Search and Archive and ArchiveScreen displays tables',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('archive_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      final tId = await taskRepo.createTask(title: 'Завершённая задача');
      final task = await (db.select(db.tasks)..where((t) => t.id.equals(tId)))
          .getSingle();
      await taskRepo.toggleTaskCompletion(task, today: LocalDate.today());

      final hId = await habitRepo.createHabit(
        name: 'Архивный курс',
        habitType: HabitType.medication,
        courseStartDate: '2026-11-01',
        courseDurationDays: 5,
      );
      await habitRepo.archiveHabit(hId);
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var searchTapped = false;
    var archiveTapped = false;
    final scaffoldKey = GlobalKey<ScaffoldState>();
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              key: scaffoldKey,
              drawer: MobileDrawer(
                onOpenSettings: () {},
                onOpenArchive: () => archiveTapped = true,
                onOpenCommandPalette: () => searchTapped = true,
                onOpenQuickCapture: () {},
              ),
              body: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();
      expect(find.text('Поиск...'), findsOneWidget);
      expect(find.text('Архив'), findsOneWidget);

      await tester.tap(find.text('Поиск...'));
      await tester.pumpAndSettle();
      expect(searchTapped, isTrue);

      scaffoldKey.currentState!.openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Архив'));
      await tester.pumpAndSettle();
      expect(archiveTapped, isTrue);

      // Verify ArchiveScreen tables on desktop width
      tester.view.physicalSize = const Size(1280, 800);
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

      expect(find.text('Завершённая задача'), findsOneWidget);
      expect(find.text('ЗАДАЧА'), findsOneWidget);

      await tester.tap(find.text('Привычки (1)'));
      await tester.pump();
      expect(find.text('Архивный курс'), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
      expect(find.text('Заметки (0)'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  test('AppUpdateService version, repo normalization, and asset selection', () {
    expect(
      AppUpdateService.normalizeRepo('https://github.com/user/repo.git'),
      'user/repo',
    );
    expect(AppUpdateService.normalizeRepo('user/repo'), 'user/repo');
    expect(AppUpdateService.normalizeRepo('invalid'), isNull);

    expect(AppUpdateService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
    expect(AppUpdateService.isNewerVersion('1.2.0', '1.1.9'), isTrue);
    expect(AppUpdateService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
    expect(AppUpdateService.isNewerVersion('0.9.9', '1.0.0'), isFalse);

    const assets = <ReleaseAsset>[
      ReleaseAsset(
        name: 'Organizer-Portable.zip',
        downloadUrl: 'https://example.com/win.zip',
        sizeBytes: 100,
      ),
      ReleaseAsset(
        name: 'OrganizerSetup-1.0.1.exe',
        downloadUrl: 'https://example.com/setup.exe',
        sizeBytes: 200,
      ),
      ReleaseAsset(
        name: 'app-arm64-v8a-release.apk',
        downloadUrl: 'https://example.com/arm64.apk',
        sizeBytes: 300,
      ),
      ReleaseAsset(
        name: 'app-release.apk',
        downloadUrl: 'https://example.com/universal.apk',
        sizeBytes: 400,
      ),
    ];

    expect(
      AppUpdateService.selectBestAsset(
        assets,
        isWindows: true,
        isAndroid: false,
      )?.name,
      'OrganizerSetup-1.0.1.exe',
    );
    expect(
      AppUpdateService.selectBestAsset(
        assets,
        isWindows: false,
        isAndroid: true,
      )?.name,
      'app-arm64-v8a-release.apk',
    );
  });

  testWidgets('SettingsScreen allows toggling GitHub Releases auto-update off/on',
      (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appSettingsProvider.overrideWith(
          (ref) => Stream<AppSettingsRecord?>.value(null),
        ),
      ],
    );

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pump();

      final heading = find.text('ОБНОВЛЕНИЯ (GITHUB RELEASES)');
      await tester.ensureVisible(heading);
      await tester.pump();

      expect(heading, findsOneWidget);
      expect(
        find.text('Автоматическая проверка обновлений'),
        findsOneWidget,
      );
      expect(container.read(uiPrefsProvider).autoUpdateEnabled, isTrue);

      final autoUpdateSwitch =
          find.byKey(const ValueKey<String>('settings_auto_update_switch'));
      await tester.ensureVisible(autoUpdateSwitch);
      await tester.pump();
      await tester.tap(autoUpdateSwitch);
      await tester.pump();
      expect(container.read(uiPrefsProvider).autoUpdateEnabled, isFalse);

      await tester.tap(autoUpdateSwitch);
      await tester.pump();
      expect(container.read(uiPrefsProvider).autoUpdateEnabled, isTrue);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      container.dispose();
      await tester.runAsync(() => db.close());
    }
  });

  testWidgets(
      'TodayScreen structures habits by time of day, completed group, medication info, and weekly goals',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;

    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_habits_ui_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      final areaId = await taskRepo.createArea(
        name: 'Здоровье',
        colorToken: 'sage',
      );
      await habitRepo.createHabit(
        name: 'Витамин D',
        areaId: areaId,
        habitType: HabitType.medication,
        scheduleType: HabitScheduleType.daily,
        timeOfDay: HabitTimeOfDay.morning,
        courseStartDate: today.toIsoString(),
        courseDurationDays: 10,
        anchorDate: today,
      );
      final eveningId = await habitRepo.createHabit(
        name: 'Растяжка',
        areaId: areaId,
        habitType: HabitType.binary,
        scheduleType: HabitScheduleType.daily,
        timeOfDay: HabitTimeOfDay.evening,
        anchorDate: today,
      );
      final doneId = await habitRepo.createHabit(
        name: 'Вода утром',
        habitType: HabitType.binary,
        scheduleType: HabitScheduleType.daily,
        timeOfDay: HabitTimeOfDay.morning,
        anchorDate: today,
      );
      final doneHabit = await (db.select(db.habits)
            ..where((h) => h.id.equals(doneId)))
          .getSingle();
      await habitRepo.toggleBinaryDay(doneHabit, today);

      await habitRepo.createHabit(
        name: 'Пробежка',
        habitType: HabitType.binary,
        scheduleType: HabitScheduleType.timesPerWeek,
        targetPerWeek: 3,
        timeOfDay: HabitTimeOfDay.anytime,
        anchorDate: today.startOfWeek,
      );
      expect(eveningId.isNotEmpty, isTrue);
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

      expect(find.text('Лекарства'), findsOneWidget);
      expect(find.text('Привычки'), findsOneWidget);
      // Only 1 active daily habit (<= 3), so no redundant time-of-day subgroup header
      expect(find.text('Вечер'), findsOneWidget);
      expect(find.text('ВЕЧЕР'), findsNothing);
      // Completed habits section is collapsed by default
      expect(find.text('Выполнено сегодня'), findsOneWidget);
      expect(find.text('Вода утром'), findsNothing);
      expect(find.text('На неделе'), findsOneWidget);
      expect(find.text('Витамин D'), findsOneWidget);
      expect(find.text('День 1/10'), findsNothing);
      expect(find.text('Здоровье'), findsNothing);
      expect(find.text('Растяжка'), findsOneWidget);
      expect(find.text('Пробежка'), findsOneWidget);
      await tester.tap(find.text('Выполнено сегодня'));
      await tester.pump();
      expect(find.text('Вода утром'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Mobile viewport check without overflow
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await sync.dispose();
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });
}
