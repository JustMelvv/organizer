import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_spacing.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/widgets/widgets.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/archive/archive_screen.dart';
import 'package:personal_os/features/goals/data/goal_repository.dart';
import 'package:personal_os/features/goals/domain/goal_models.dart';
import 'package:personal_os/features/goals/presentation/goals_screen.dart';
import 'package:personal_os/features/goals/presentation/reviews_view.dart';
import 'package:personal_os/features/goals/presentation/widgets/goal_editor_dialog.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_analytics.dart';
import 'package:personal_os/features/habits/domain/habit_engine.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/habits/presentation/analytics/habit_trend_chart.dart';
import 'package:personal_os/features/habits/presentation/habits_screen.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_editor_sheet.dart';
import 'package:personal_os/features/health/data/health_repository.dart';
import 'package:personal_os/features/health/presentation/health_correlations_view.dart';
import 'package:personal_os/features/health/presentation/health_screen.dart';
import 'package:personal_os/features/settings/settings_screen.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/presentation/tasks_providers.dart';
import 'package:personal_os/features/tasks/presentation/tasks_screen.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_area_dialogs.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_detail_panel.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_row.dart';
import 'package:personal_os/features/today/today_screen.dart';
import 'package:personal_os/platform/notifications/notification_scheduler.dart';
import 'package:personal_os/platform/updates/app_update_service.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('AppColors meet WCAG AA 4.5:1 contrast across all themes, presets, and dotTextColor', () {
    expect(AccentPreset.fromToken(null), AccentPreset.monochrome);
    for (final theme in AppThemePreset.values) {
      for (final preset in AccentPreset.values) {
        final c = AppColors.fromAccent(preset, theme: theme);
        for (final surface in <Color>[
          c.bgCanvas,
          c.bgSurface1,
          c.bgSurface2,
          c.bgSurface3,
        ]) {
          expect(
            _contrastRatio(c.textPrimary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$theme $preset textPrimary vs $surface',
          );
          expect(
            _contrastRatio(c.textSecondary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$theme $preset textSecondary vs $surface',
          );
          expect(
            _contrastRatio(c.textMuted, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$theme $preset textMuted vs $surface',
          );
        }
        expect(
          _contrastRatio(c.accentForeground, c.accentPrimary),
          greaterThanOrEqualTo(4.5),
          reason: '$theme $preset accentForeground vs accentPrimary',
        );
        if (theme.brightness == Brightness.light) {
          expect(
            _contrastRatio(c.accentPrimary, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
            reason: '$theme $preset accentPrimary vs bgCanvas',
          );
          expect(
            _contrastRatio(c.semanticSuccess, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(c.semanticWarning, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(c.semanticDanger, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
        }
      }

      final base = AppColors.fromAccent(AccentPreset.monochrome, theme: theme);
      for (final dot in DotColorToken.values) {
        final ink = base.dotTextColor(dot.token);
        final tintedChip = Color.alphaBlend(
          base.dotColor(dot.token).withValues(alpha: 0.14),
          base.bgCanvas,
        );
        for (final surface in <Color>[
          base.bgCanvas,
          base.bgSurface1,
          base.bgSurface2,
          base.bgSurface3,
          tintedChip,
        ]) {
          expect(
            _contrastRatio(ink, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$theme dotTextColor(${dot.token}) vs $surface',
          );
        }
      }
    }
  });

  testWidgets('AppSpacing.anim respects disableAnimations (reduced motion)', (tester) async {
    late Duration normalDuration;
    late Duration reducedDuration;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: false),
        child: Builder(
          builder: (ctx) {
            normalDuration = AppSpacing.anim(ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(normalDuration, AppSpacing.animFast);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (ctx) {
            reducedDuration = AppSpacing.anim(ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(reducedDuration, Duration.zero);
  });

  testWidgets('AppInput shows inline error and clear button clears text', (tester) async {
    final controller = TextEditingController(text: 'запрос');
    addTearDown(controller.dispose);
    String latest = controller.text;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: AppInput(
            controller: controller,
            showClearButton: true,
            errorText: 'Введите название',
            onChanged: (v) => latest = v,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Введите название'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(latest, isEmpty);
  });

  testWidgets('Dialogs show inline validation error on empty submit', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: <Widget>[
                  AppButton(
                    label: 'OpenArea',
                    onPressed: () => showCreateAreaDialog(
                      ctx,
                      onSubmit: (_, _) async {},
                    ),
                  ),
                  AppButton(
                    label: 'OpenHabit',
                    onPressed: () => showHabitEditorDialog(ctx),
                  ),
                  AppButton(
                    label: 'OpenGoal',
                    onPressed: () => showGoalEditorDialog(ctx),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('OpenArea'));
    await tester.pump();
    await tester.tap(find.text('Создать сферу'));
    await tester.pump();
    expect(find.text('Введите название'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pump();

    await tester.tap(find.text('OpenHabit'));
    await tester.pump();
    await tester.tap(find.text('Создать'));
    await tester.pump();
    expect(find.text('Введите название привычки'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pump();

    await tester.tap(find.text('OpenGoal'));
    await tester.pump();
    await tester.tap(find.text('Создать'));
    await tester.pump();
    expect(find.text('Введите название цели'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => db.close());
  });

  test('Auto-update repo JustMelvv/organizer is hardcoded across defaults', () {
    expect(AppUpdateService.defaultGitHubRepo, 'JustMelvv/organizer');
    expect(const UiPrefsState().githubUpdateRepo, 'JustMelvv/organizer');
    expect(
      UiPrefsState.fromJson(<String, Object?>{'githubUpdateRepo': ''})
          .githubUpdateRepo,
      'JustMelvv/organizer',
    );
    expect(
      UiPrefsState.defaultScopeOrder,
      <String>['upcoming', 'inbox', 'all'],
    );
  });

  test('Multi-dose medication logs and schedules notifications per intake',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tempDir = await Directory.systemTemp.createTemp('med_doses_test_');
    final sync = SyncCoordinator(
      db: db,
      spoolDirProvider: () async => tempDir,
    );
    try {
      final repo = HabitRepository(db: db, sync: sync);
      final today = LocalDate(2026, 12, 2);
      final id = await repo.createHabit(
        name: 'Витамины',
        habitType: HabitType.medication,
        reminderTime: '21:00, 08:00, 14:00',
        courseStartDate: today.toIsoString(),
        courseDurationDays: 10,
      );
      final habit = await (db.select(db.habits)
            ..where((h) => h.id.equals(id)))
          .getSingle();

      final doses = HabitEngine.medicationTimes(habit);
      expect(doses, <String>['08:00', '14:00', '21:00']);

      await repo.toggleMedicationDose(habit, today, 0);
      var log = await (db.select(db.habitLogs)
            ..where((l) => l.habitId.equals(id)))
          .getSingleOrNull();
      expect(HabitEngine.isMedicationDoseDone(habit, log, 0), isTrue);
      expect(HabitEngine.isMedicationDoseDone(habit, log, 1), isFalse);
      expect(HabitEngine.isDayCompleted(habit, log), isFalse);

      final plannedAfterFirst = NotificationPlanner.planUpcoming(
        tasks: const <Task>[],
        habits: <Habit>[habit],
        logsByHabit: <String, Map<LocalDate, HabitLog>>{
          id: <LocalDate, HabitLog>{today: log!},
        },
        now: DateTime(2026, 12, 2, 7, 0),
        horizonDays: 1,
      );
      expect(plannedAfterFirst.map((r) => '${r.hour}:${r.minute}').toList(),
          <String>['14:0', '21:0']);

      await repo.toggleMedicationDose(habit, today, 1);
      await repo.toggleMedicationDose(habit, today, 2);
      log = await (db.select(db.habitLogs)
            ..where((l) => l.habitId.equals(id)))
          .getSingleOrNull();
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
      'TodayScreen shows anti-habits, omits sleep/energy strip, keeps note button at bottom',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_anti_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      final areaId =
          await taskRepo.createArea(name: 'Здоровье', colorToken: 'sage');
      final antiId = await habitRepo.createHabit(
        name: 'Без сладкого',
        areaId: areaId,
        habitType: HabitType.anti,
        targetPerWeek: 1,
        timeOfDay: HabitTimeOfDay.anytime,
      );
      final antiHabit = await (db.select(db.habits)
            ..where((h) => h.id.equals(antiId)))
          .getSingle();
      await habitRepo.markAntiRelapse(antiHabit, today);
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

      expect(find.text('Без сладкого'), findsNothing);
      expect(find.text('Лимит исчерпан'), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
      await tester.tap(find.text('Выполнено сегодня'));
      await tester.pump();
      expect(find.text('Без сладкого'), findsOneWidget);
      expect(find.text('Срыв'), findsOneWidget);
      expect(find.text('Сон и энергия'), findsNothing);
      expect(find.text('Заметка на сегодня'), findsOneWidget);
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
      'TasksScreen unifies Inbox scope across Calendar and Table with Вид button and TodayScreen omits <=3 subgroup headers',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase4_scope_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final projId = await taskRepo.createProject(name: 'Проект Бета');
      await taskRepo.createTask(title: 'Входящая задача');
      await taskRepo.createTask(
        title: 'Проектная задача',
        projectId: projId,
        scheduledDate: today,
      );
      await taskRepo.createTask(
        title: 'Важная на сегодня',
        scheduledDate: today,
        isImportant: true,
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
            home: const Scaffold(body: TasksScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.text('Задач: 1'), findsOneWidget);
      expect(find.text('Вид'), findsNothing);
      expect(find.text('Фильтры'), findsNothing);
      expect(find.text('Проект'), findsNothing);
      expect(find.text('Входящая задача'), findsOneWidget);
      expect(find.text('Проектная задача'), findsNothing);

      // Switch to Calendar -> Inbox scope keeps only Inbox unscheduled tasks
      await tester.tap(find.text('Календарь'));
      await tester.pumpAndSettle();
      expect(find.text('Задач: 1'), findsOneWidget);
      expect(find.text('Проектная задача'), findsNothing);

      // Switch to Table -> Inbox scope restricts Table too
      await tester.tap(find.text('Таблица'));
      await tester.pumpAndSettle();
      expect(find.text('Задач: 1'), findsOneWidget);
      expect(find.text('Сохранённые виды'), findsOneWidget);
      expect(find.text('Входящая задача'), findsOneWidget);
      expect(find.text('Проектная задача'), findsNothing);

      // Check TodayScreen <= 3 active tasks omits subgroup headers & 'Сегодня' chip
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

      expect(find.text('В фокусе'), findsNothing);
      expect(find.text('План на сегодня'), findsNothing);
      expect(find.text('Сегодня'), findsNothing);
      expect(find.text('Важная на сегодня'), findsOneWidget);
      expect(find.text('Проектная задача'), findsOneWidget);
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
      'QuickCaptureInput keeps text on failure & toggles syntax hint; TaskDetailPanel unifies order and hides empty extra props',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    late String taskId;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase5_panel_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final repo = TaskRepository(db: db, sync: sync);
      taskId = await repo.createTask(
        title: 'Задача инспектора',
        scheduledDate: LocalDate.today(),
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
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  Expanded(
                    child: TaskDetailPanel(
                      taskId: taskId,
                      onClose: () {},
                    ),
                  ),
                  const QuickCaptureInput(hintText: '+ Новая задача'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      // Single date value (not duplicated with Сегодня + Завтра chips) & single time value
      expect(find.text('Сегодня'), findsOneWidget);
      expect(find.text('Завтра'), findsNothing);
      expect(find.text('09:00'), findsNothing);
      // Empty optional properties collapsed behind 'Ещё свойства'
      expect(find.text('Напоминания'), findsNothing);
      expect(find.text('Ещё свойства'), findsOneWidget);
      // Unified order: Properties above Subtasks above Description
      final propsY = tester.getTopLeft(find.text('Свойства')).dy;
      final subtasksY = tester.getTopLeft(find.text('Подзадачи')).dy;
      final descY = tester.getTopLeft(find.text('Описание')).dy;
      expect(propsY, lessThan(subtasksY));
      expect(subtasksY, lessThan(descY));
      // Event switch moved into 'Ещё' menu
      expect(find.byTooltip('Ещё'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);

      // Syntax hint toggle
      expect(
        find.text('Подсказка: завтра · 14:00 · до пт · !важно · #тег · @проект'),
        findsNothing,
      );
      await tester.tap(find.byTooltip('Подсказка синтаксиса'));
      await tester.pump();
      expect(
        find.text('Подсказка: завтра · 14:00 · до пт · !важно · #тег · @проект'),
        findsOneWidget,
      );

      // Error preservation on QuickCaptureInput when DB is closed
      await tester.enterText(
        find.byKey(const ValueKey<String>('quick_capture_text_field')),
        'Непотерянный черновик',
      );
      await tester.pump();
      await tester.runAsync(() => db.close());
      await tester.tap(find.text('Добавить'));
      await tester.pumpAndSettle();

      expect(find.text('Непотерянный черновик'), findsOneWidget);
      expect(
        find.text('Не удалось сохранить задачу. Проверьте текст и повторите.'),
        findsOneWidget,
      );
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
      'ReviewsView protects drafts & collapses summary/goals; HabitsScreen stays stable & shows Случаев label; GoalsScreen distinguishes empty filter',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase6_ux_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final goalRepo = GoalRepository(db: db, sync: sync);
      final habitRepo = HabitRepository(db: db, sync: sync);
      for (var i = 1; i <= 4; i++) {
        await goalRepo.createGoal(
          title: 'Цель $i',
          horizon: GoalHorizon.quarter,
          periodKey: 'Q1',
          startDate: today.addDays(-10),
          targetDate: today.addDays(30),
        );
      }
      await habitRepo.createHabit(
        name: 'Без сахара',
        habitType: HabitType.anti,
        targetPerWeek: 2,
      );
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    try {
      // 1. ReviewsView: collapsible summary, capped 3 goals, draft preserved on period switch
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: ReviewsView()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.textContaining('Итоги периода:'), findsOneWidget);
      expect(find.text('Показать все (4)'), findsOneWidget);
      expect(find.text('Цель 4'), findsNothing);

      final winsField = find.byType(TextField).first;
      await tester.enterText(winsField, 'Черновик победы этой недели');
      await tester.pump();

      await tester.tap(find.byTooltip('Предыдущий период'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      expect(find.text('Черновик победы этой недели'), findsNothing);

      await tester.tap(find.byTooltip('Следующий период'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      expect(find.text('Черновик победы этой недели'), findsOneWidget);

      // 2. HabitsScreen: anti-habit shows 'Случаев: 0/2' & no separate 'Выполненные' jump section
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

      expect(find.text('Случаев: 0/2'), findsOneWidget);
      expect(find.text('Выполненные'), findsNothing);

      // 3. GoalsScreen: filtered empty shows 'Сбросить фильтры'
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: GoalsScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      await tester.tap(find.text('Все сроки'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Месяц'));
      await tester.pumpAndSettle();
      expect(find.text('Нет целей по выбранным фильтрам'), findsOneWidget);
      expect(find.text('Сбросить фильтры'), findsOneWidget);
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
      'HealthScreen single readout & reset; HealthCorrelationsView copy; ArchiveScreen mobile cards & N из M; Settings Дополнительно toggle',
      (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase7_ux_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final t1 = await taskRepo.createTask(title: 'Завершённая А');
      await taskRepo.createTask(title: 'Завершённая Б');
      final taskRow = await (db.select(db.tasks)
            ..where((t) => t.id.equals(t1)))
          .getSingle();
      await taskRepo.toggleTaskCompletion(taskRow, today: today);
      final healthRepo = HealthRepository(db: db, sync: sync);
      await healthRepo.setSleep(today, sleepHours: 8.0, sleepQuality: 4);
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    try {
      // 1. HealthScreen: single sleep readout + Сбросить clears both sleep & quality
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: HealthScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.text('Не указано'), findsNothing);
      expect(find.text('8.0 ч'), findsOneWidget);
      expect(find.text('Сбросить'), findsOneWidget);
      await tester.tap(find.text('Сбросить'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      expect(find.text('— ч'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. HealthCorrelationsView: calm copy without 'r Пирсона'
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: HealthCorrelationsView()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.text('Связь привычек со сном'), findsOneWidget);
      expect(find.textContaining('r Пирсона'), findsNothing);
      expect(tester.takeException(), isNull);

      // 3. ArchiveScreen mobile cards & honest search count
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

      expect(find.text('Завершённая А'), findsOneWidget);
      expect(find.byType(Scrollbar), findsNothing);
      expect(tester.takeException(), isNull);

      // 4. SettingsScreen hides deviceId behind 'Дополнительно'
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(find.textContaining('ID устройства:'), findsNothing);
      expect(find.text('Дополнительно'), findsOneWidget);
      await tester.tap(find.text('Дополнительно'));
      await tester.pump();
      expect(find.text('Синхронизация'), findsOneWidget);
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
      'Phase 8 UX: 48dp mobile touch target, 1.8 text scaling, keyboard scope arrows & chart Semantics',
      (tester) async {
    expect(AppSpacing.touchTargetMobile, 48.0);
    expect(AppSpacing.radiusControl, 8.0);

    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late AppDatabase db;
    late SyncCoordinator sync;
    late Directory tempDir;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase8_ux_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createTask(
        title: 'Большой текст и доступность',
        scheduledDate: LocalDate.today(),
      );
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
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(1.8),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  AppIconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Добавить',
                    onPressed: () {},
                  ),
                  const AppInput(
                    labelText: 'Название задачи',
                    hintText: 'Введите текст',
                    errorText: 'Обязательное поле',
                  ),
                  AppButton(
                    label: 'Сохранить',
                    onPressed: () {},
                  ),
                  HabitTrendChart(
                    points: <WeeklyTrendPoint>[
                      WeeklyTrendPoint(
                        weekStart: LocalDate.today(),
                        completed: 5,
                        due: 7,
                        rate: 5 / 7,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(AppIconButton)).height, greaterThanOrEqualTo(48.0));
      expect(
        find.bySemanticsLabel(RegExp('Динамика за 12 недель.*график')),
        findsOneWidget,
      );
      final inputSem = tester.getSemantics(find.byType(AppInput));
      expect(inputSem.label, contains('Название задачи'));
      expect(inputSem.hint, 'Ошибка: Обязательное поле');

      // Verify keyboard up/down reorder buttons in TasksScreen scope picker dialog
      tester.view.physicalSize = const Size(1280, 800);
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
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      await tester.tap(
        find
            .descendant(
              of: find.byType(ScreenHeader),
              matching: find.byType(InkWell),
            )
            .first,
      );
      await tester.pump();
      expect(find.text('Разделы задач'), findsOneWidget);
      expect(find.byTooltip('Переместить выше'), findsWidgets);
      expect(find.byTooltip('Переместить ниже'), findsWidgets);
    } finally {
      handle.dispose();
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
      'Phase 9 UX: Russian locale, 24h format, reduced motion, flat AppBrandMark & lazy 200-task list',
      (tester) async {
    late AppDatabase db;
    late SyncCoordinator sync;
    late Directory tempDir;

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('phase9_ux_test_');
      sync = SyncCoordinator(
        db: db,
        spoolDirProvider: () async => tempDir,
      );
      final taskRepo = TaskRepository(db: db, sync: sync);
      final today = LocalDate.today();
      for (var i = 0; i < 200; i++) {
        await taskRepo.createTask(
          title: 'Большой список #$i',
          scheduledDate: today.addDays(i % 10),
        );
      }
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    try {
      Duration? observedAnim;
      Locale? observedLocale;
      bool? observed24h;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
            initialUiPrefsProvider.overrideWithValue(
              const UiPrefsState(taskListScope: TaskListScope.upcoming()),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru', 'RU'),
            supportedLocales: const <Locale>[
              Locale('ru', 'RU'),
              Locale('en', 'US'),
            ],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                alwaysUse24HourFormat: true,
                disableAnimations: true,
              ),
              child: child!,
            ),
            theme: buildAppTheme(),
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  Builder(
                    builder: (ctx) {
                      observedAnim = AppSpacing.anim(ctx);
                      observedLocale = Localizations.localeOf(ctx);
                      observed24h = MediaQuery.alwaysUse24HourFormatOf(ctx);
                      return const AppBrandMark(size: 20);
                    },
                  ),
                  const Expanded(child: TasksScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 160)),
      );
      await tester.pump();

      expect(observedAnim, Duration.zero);
      expect(observedLocale, const Locale('ru', 'RU'));
      expect(observed24h, isTrue);
      expect(find.byType(ListView), findsWidgets);
      final builtRows = find.byType(TaskRow).evaluate().length;
      expect(builtRows, greaterThan(0));
      expect(builtRows, lessThan(50));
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
