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
import 'package:personal_os/features/goals/presentation/widgets/goal_editor_dialog.dart';
import 'package:personal_os/features/habits/data/habit_repository.dart';
import 'package:personal_os/features/habits/domain/habit_engine.dart';
import 'package:personal_os/features/habits/domain/habit_models.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_editor_sheet.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_area_dialogs.dart';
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

  test('AppColors meet WCAG AA 4.5:1 contrast across all presets in light & dark modes', () {
    for (final brightness in Brightness.values) {
      for (final preset in AccentPreset.values) {
        final c = AppColors.fromAccent(preset, brightness: brightness);
        for (final surface in <Color>[
          c.bgCanvas,
          c.bgSurface1,
          c.bgSurface2,
          c.bgSurface3,
        ]) {
          expect(
            _contrastRatio(c.textPrimary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textPrimary vs $surface',
          );
          expect(
            _contrastRatio(c.textSecondary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textSecondary vs $surface',
          );
          expect(
            _contrastRatio(c.textMuted, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textMuted vs $surface',
          );
        }
        expect(
          _contrastRatio(c.accentForeground, c.accentPrimary),
          greaterThanOrEqualTo(4.5),
          reason: '$preset $brightness accentForeground vs accentPrimary',
        );
        if (brightness == Brightness.light) {
          expect(
            _contrastRatio(c.accentPrimary, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
            reason: '$preset light accentPrimary vs bgCanvas',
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

      expect(find.text('Без сладкого'), findsOneWidget);
      expect(find.text('Лимит исчерпан'), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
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
}
