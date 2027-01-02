import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_spacing.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/widgets/app_button.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/presentation/views/task_calendar_view.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_row.dart';
import 'package:personal_os/features/today/today_screen.dart';

Task _makeTask({
  required String id,
  required String title,
  String? scheduledDate,
}) {
  return Task(
    id: id,
    title: title,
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
}

Opacity _overflowOpacity(WidgetTester tester, Finder taskRowFinder) {
  final moreIcon = find.descendant(
    of: taskRowFinder,
    matching: find.byIcon(Icons.more_horiz_rounded),
  );
  final opacityFinder = find.ancestor(
    of: moreIcon,
    matching: find.byType(Opacity),
  );
  return tester.widget<Opacity>(opacityFinder.first);
}

IgnorePointer _overflowIgnorePointer(
  WidgetTester tester,
  Finder taskRowFinder,
) {
  final moreIcon = find.descendant(
    of: taskRowFinder,
    matching: find.byIcon(Icons.more_horiz_rounded),
  );
  final ignoreFinder = find.ancestor(
    of: moreIcon,
    matching: find.byType(IgnorePointer),
  );
  return tester.widget<IgnorePointer>(ignoreFinder.first);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'TodayScreen desktop hides task 3-dots until hovered, menu open, or keyboard focused without layout shift',
    (tester) async {
      late AppDatabase db;
      late Directory tempDir;
      late SyncCoordinator sync;
      final today = LocalDate.today();

      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        tempDir = await Directory.systemTemp.createTemp('today_hover_dots_');
        sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
        final taskRepo = TaskRepository(db: db, sync: sync);
        await taskRepo.createTask(
          title: 'Просроченная задача',
          scheduledDate: today.addDays(-1),
        );
        await taskRepo.createTask(
          title: 'Купить продукты',
          scheduledDate: today,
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
              home: const Scaffold(body: TodayScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();

        final dueRow = find.ancestor(
          of: find.text('Купить продукты'),
          matching: find.byType(TaskRow),
        );
        final overdueRow = find.ancestor(
          of: find.text('Просроченная задача'),
          matching: find.byType(TaskRow),
        );
        expect(dueRow, findsOneWidget);
        expect(overdueRow, findsOneWidget);

        // Overdue section header 3-dots stays visible permanently.
        final overdueSectionMenu = find.byTooltip('Просроченные задачи');
        expect(overdueSectionMenu, findsOneWidget);
        expect(
          find.ancestor(of: overdueSectionMenu, matching: find.byType(Opacity)),
          findsNothing,
        );

        // Task 3-dots start hidden and non-hit-testable on desktop.
        expect(_overflowOpacity(tester, dueRow).opacity, 0.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isTrue);
        expect(_overflowOpacity(tester, overdueRow).opacity, 0.0);
        expect(_overflowIgnorePointer(tester, overdueRow).ignoring, isTrue);

        final rowSizeBefore = tester.getSize(dueRow);
        final titleRectBefore = tester.getRect(find.text('Купить продукты'));

        // Hover reveals 3-dots without layout shift.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(dueRow));
        await tester.pumpAndSettle();

        expect(_overflowOpacity(tester, dueRow).opacity, 1.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isFalse);
        expect(_overflowOpacity(tester, overdueRow).opacity, 0.0);
        expect(tester.getSize(dueRow), rowSizeBefore);
        expect(
          tester.getRect(find.text('Купить продукты')),
          titleRectBefore,
        );

        // Open menu, move pointer away -> 3-dots stay visible while menu is open.
        final moreIcon = find.descendant(
          of: dueRow,
          matching: find.byIcon(Icons.more_horiz_rounded),
        );
        await mouse.moveTo(tester.getCenter(moreIcon));
        await tester.pumpAndSettle();
        await tester.tap(moreIcon);
        await tester.pumpAndSettle();

        expect(find.text('Удалить'), findsOneWidget);
        await mouse.moveTo(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(_overflowOpacity(tester, dueRow).opacity, 1.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isFalse);

        // Dismiss menu -> 3-dots hide again.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Удалить'), findsNothing);
        expect(_overflowOpacity(tester, dueRow).opacity, 0.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isTrue);

        // Keyboard focus reveals 3-dots as well.
        final buttonFocus = Focus.of(tester.element(moreIcon));
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() {
          FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.automatic;
        });
        buttonFocus.requestFocus();
        await tester.pumpAndSettle();
        expect(_overflowOpacity(tester, dueRow).opacity, 1.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isFalse);

        buttonFocus.unfocus();
        await tester.pumpAndSettle();
        expect(_overflowOpacity(tester, dueRow).opacity, 0.0);
        expect(_overflowIgnorePointer(tester, dueRow).ignoring, isTrue);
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
    },
  );

  testWidgets('TodayScreen mobile keeps task 3-dots visible', (tester) async {
    late AppDatabase db;
    late Directory tempDir;
    late SyncCoordinator sync;
    final today = LocalDate.today();

    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('today_mobile_dots_');
      sync = SyncCoordinator(db: db, spoolDirProvider: () async => tempDir);
      final taskRepo = TaskRepository(db: db, sync: sync);
      await taskRepo.createTask(
        title: 'Мобильная задача',
        scheduledDate: today,
      );
    });

    tester.view.physicalSize = const Size(390, 844);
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
      await tester.pumpAndSettle();

      final row = find.ancestor(
        of: find.text('Мобильная задача'),
        matching: find.byType(TaskRow),
      );
      final moreIcon = find.descendant(
        of: row,
        matching: find.byIcon(Icons.more_horiz_rounded),
      );
      expect(moreIcon, findsOneWidget);
      expect(find.ancestor(of: moreIcon, matching: find.byType(Opacity)), findsNothing);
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

  testWidgets('TaskRow keeps 3-dots visible by default on desktop', (
    tester,
  ) async {
    final today = LocalDate(2027, 1, 2);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: TaskRow(
            task: _makeTask(id: 't-default', title: 'Обычная строка'),
            today: today,
            onToggleComplete: () {},
            onTap: () {},
            onDelete: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final moreIcon = find.byIcon(Icons.more_horiz_rounded);
    expect(moreIcon, findsOneWidget);
    expect(
      find.ancestor(of: moreIcon, matching: find.byType(Opacity)),
      findsNothing,
    );
  });

  testWidgets(
    'TaskCalendarView has generous gap between month label and Добавить на button without overflow',
    (tester) async {
      final today = LocalDate(2027, 1, 2);
      final monthLabel = today.formatMonthYearRussian();
      final addLabel = 'Добавить на ${today.formatDayMonthRussian()}';

      Widget buildCalendar(bool isDesktop) => ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: TaskCalendarView(
              tasks: <Task>[
                _makeTask(
                  id: 't-1',
                  title: 'Событие',
                  scheduledDate: today.toIsoString(),
                ),
              ],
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

      // Wide desktop: generous horizontal gap (AppSpacing.md + Wrap spacing 6 = 18px).
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildCalendar(true));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final monthRect = tester.getRect(find.text(monthLabel));
      final addBtnRect = tester.getRect(find.text(addLabel));
      // Add button includes icon + horizontal padding left of its text; measure button ancestor.
      final addButtonFinder = find.ancestor(
        of: find.text(addLabel),
        matching: find.byType(AppButton),
      );
      final addContainerRect = tester.getRect(addButtonFinder);
      expect(addBtnRect.top, closeTo(monthRect.top, 8.0));
      expect(addContainerRect.left - monthRect.right, AppSpacing.md + 6.0);

      // Narrowest desktop breakpoint (840px): zero overflow.
      tester.view.physicalSize = const Size(840, 800);
      await tester.pumpWidget(buildCalendar(true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Even narrower width with unscheduled sidebar toggled off: Wrap wraps
      // cleanly with zero overflow and flush-left alignment.
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(480, 800);
      await tester.pumpWidget(buildCalendar(true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final wrappedAddRect = tester.getRect(addButtonFinder);
      expect(wrappedAddRect.left, 28.0);

      // Mobile viewport: zero overflow.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(buildCalendar(false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
