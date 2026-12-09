import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../app/state/ui_prefs_provider.dart';
import '../../core/date/local_date.dart';
import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/sync_coordinator.dart';
import '../../data/sync/sync_providers.dart';
import '../../features/habits/data/habit_repository.dart';
import '../../features/habits/domain/habit_engine.dart';
import '../../features/habits/domain/habit_models.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_models.dart';
import '../platform_info.dart';

/// Top-level HomeWidget background callback invoked from Android widgets
/// for 1-tap habit/task completion (writes real `SyncEvent` to Syncthing & WebDAV log).
@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  if (uri == null) return;
  try {
    WidgetsFlutterBinding.ensureInitialized();

    final db = AppDatabase();
    final sync = SyncCoordinator(db: db);
    try {
      final prefs = await UiPrefsStorage.load();
      final davCfg = (prefs.webDavEnabled && prefs.webDavConfig.isValid)
          ? prefs.webDavConfig
          : null;
      await sync.initialize(
        initialWebDavConfig: davCfg,
        syncWebDavImmediately: false,
      );
      await AndroidWidgetService.handleBackgroundUri(
        uri: uri,
        db: db,
        sync: sync,
      );
      await AndroidWidgetService.refreshWidgets(db);
      if (davCfg != null) {
        await sync.syncNow().timeout(
              const Duration(seconds: 12),
              onTimeout: () {},
            );
      }
    } finally {
      await sync.dispose();
      await db.close();
    }
  } catch (_) {}
}

/// Syncs Drift state to Android Home Screen widgets and handles widget actions.
abstract final class AndroidWidgetService {
  static const String habitsProviderName =
      'dev.personal.personal_os.HabitsTodayWidgetProvider';
  static const String tasksProviderName =
      'dev.personal.personal_os.TasksTodayWidgetProvider';
  static const String quickAddProviderName =
      'dev.personal.personal_os.QuickAddWidgetProvider';

  static bool get _isSupportedRuntime =>
      PlatformInfo.isAndroid &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      !WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static Future<void> registerBackgroundCallback() async {
    if (!_isSupportedRuntime) return;
    try {
      await HomeWidget.registerInteractivityCallback(
        homeWidgetBackgroundCallback,
      );
    } catch (_) {}
  }

  static Future<void> handleBackgroundUri({
    required Uri uri,
    required AppDatabase db,
    required SyncCoordinator sync,
  }) async {
    final id = uri.queryParameters['id'];
    if (id == null || id.isEmpty) return;
    final today = LocalDate.today();

    if (uri.host == 'habit' && uri.path == '/toggle') {
      final habit = await (db.select(db.habits)
            ..where((h) => h.id.equals(id) & h.deletedAt.isNull()))
          .getSingleOrNull();
      if (habit == null) return;
      final repo = HabitRepository(db: db, sync: sync);
      switch (HabitType.fromValue(habit.habitType)) {
        case HabitType.binary:
        case HabitType.medication:
          await repo.toggleBinaryDay(habit, today);
        case HabitType.quantitative:
          await repo.incrementQuantitativeDay(habit, today);
        case HabitType.anti:
          await repo.toggleAntiCleanDay(habit, today);
      }
    } else if (uri.host == 'task' && uri.path == '/toggle') {
      final task = await (db.select(db.tasks)
            ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
          .getSingleOrNull();
      if (task == null) return;
      await TaskRepository(db: db, sync: sync)
          .toggleTaskCompletion(task, today: today);
    }
  }

  /// Pushes today's habits & tasks snapshots to SharedPreferences and triggers
  /// Android AppWidget redraws.
  static Future<void> refreshWidgets(AppDatabase db) async {
    if (!_isSupportedRuntime) return;

    try {
      final today = LocalDate.today();
      final settings = await (db.select(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .getSingleOrNull();
      final atRiskHour = settings?.habitAtRiskHour ?? 19;

      final habits = await (db.select(db.habits)
            ..where((h) => h.deletedAt.isNull() & h.isArchived.equals(false))
            ..orderBy([(h) => OrderingTerm.asc(h.sortOrder)]))
          .get();
      final logs = await (db.select(db.habitLogs)
            ..where((l) => l.deletedAt.isNull()))
          .get();
      final tasks = await (db.select(db.tasks)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

      final logsByHabit = <String, Map<LocalDate, HabitLog>>{};
      for (final l in logs) {
        final d = LocalDate.tryParse(l.dateKey);
        if (d == null) continue;
        logsByHabit.putIfAbsent(l.habitId, () => <LocalDate, HabitLog>{})[d] =
            l;
      }

      // Habits snapshot (AT_RISK first, incomplete before completed)
      final habitEntries =
          <({Habit habit, HabitEvaluation eval, HabitLog? todayLog})>[];
      for (final h in habits) {
        if (HabitEngine.isMedicationExpired(h, today)) continue;
        final hLogs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
        final eval = HabitEngine.evaluate(
          habit: h,
          logsByDate: hLogs,
          today: today,
          defaultAtRiskHour: atRiskHour,
        );
        if (eval.isDueToday || eval.isCompletedToday) {
          habitEntries.add((habit: h, eval: eval, todayLog: hLogs[today]));
        }
      }
      habitEntries.sort((a, b) {
        int rank(HabitRiskState s) => switch (s) {
              HabitRiskState.atRisk => 0,
              HabitRiskState.weekFailed => 1,
              HabitRiskState.onTrack => 2,
              HabitRiskState.completedToday => 3,
            };
        final r = rank(a.eval.riskState).compareTo(rank(b.eval.riskState));
        if (r != 0) return r;
        return HabitEngine.compareByFrequency(a.habit, b.habit);
      });

      final doneHabits =
          habitEntries.where((e) => e.eval.isCompletedToday).length;
      final habitsPayload = <String, Object?>{
        'doneCount': doneHabits,
        'totalCount': habitEntries.length,
        'items': <Map<String, Object?>>[
          for (final item in habitEntries.take(8))
            <String, Object?>{
              'id': item.habit.id,
              'name': item.habit.name,
              'done': item.eval.isCompletedToday,
              'atRisk': item.eval.riskState == HabitRiskState.atRisk,
              'meta': _habitMetaLabel(item.habit, item.eval, item.todayLog),
            },
        ],
      };

      // Tasks snapshot (Overdue + Due Today)
      final overdue = tasks
          .where((t) => TaskViewPredicates.isOverdue(t, today))
          .toList();
      final dueToday = tasks
          .where((t) => TaskViewPredicates.isDueToday(t, today))
          .toList();
      final combinedTasks = <Task>[...overdue, ...dueToday];

      final tasksPayload = <String, Object?>{
        'totalCount': combinedTasks.length,
        'overdueCount': overdue.length,
        'items': <Map<String, Object?>>[
          for (final t in combinedTasks.take(8))
            <String, Object?>{
              'id': t.id,
              'title': t.title,
              'overdue': TaskViewPredicates.isOverdue(t, today),
              'important': t.isImportant,
              'urgent': TaskUrgencyHelper.isEffectiveUrgent(
                t,
                today,
                thresholdDays: settings?.autoUrgentDays ?? 2,
              ),
              'meta': t.scheduledTime ??
                  (LocalDate.tryParse(t.deadline) != null
                      ? 'До ${LocalDate.parse(t.deadline!).formatShortRussian()}'
                      : ''),
            },
        ],
      };

      await HomeWidget.saveWidgetData<String>(
        'habits_today_json',
        jsonEncode(habitsPayload),
      );
      await HomeWidget.saveWidgetData<String>(
        'tasks_today_json',
        jsonEncode(tasksPayload),
      );
      await HomeWidget.updateWidget(qualifiedAndroidName: habitsProviderName);
      await HomeWidget.updateWidget(qualifiedAndroidName: tasksProviderName);
      await HomeWidget.updateWidget(qualifiedAndroidName: quickAddProviderName);
    } catch (_) {
      // Safe no-op if widget host isn't available.
    }
  }

  static String _habitMetaLabel(
    Habit habit,
    HabitEvaluation eval,
    HabitLog? todayLog,
  ) {
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.quantitative) {
      final v = (todayLog != null && todayLog.deletedAt == null)
          ? todayLog.value
          : 0.0;
      final t = habit.targetValue ?? 1.0;
      String fmt(double n) =>
          n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);
      final unit = habit.unit != null && habit.unit!.isNotEmpty
          ? ' ${habit.unit}'
          : '';
      return '${fmt(v)}/${fmt(t)}$unit';
    }
    if (eval.weeklyTarget != null) {
      return '${eval.doneThisWeek}/${eval.weeklyTarget}';
    }
    if (eval.riskState == HabitRiskState.atRisk) return 'Под угрозой';
    return '';
  }
}

/// Automatically refreshes Android Home Screen widgets after local mutations
/// and incoming Syncthing syncs.
final androidWidgetSyncProvider = Provider<void>((ref) {
  final db = ref.watch(databaseProvider);
  final sync = ref.watch(syncCoordinatorProvider);

  Timer? debounce;
  void scheduleRefresh() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(AndroidWidgetService.refreshWidgets(db));
    });
  }

  unawaited(AndroidWidgetService.registerBackgroundCallback());
  scheduleRefresh();

  final sub = sync.onDataChanged.listen((_) => scheduleRefresh());
  ref.onDispose(() {
    debounce?.cancel();
    sub.cancel();
  });
});
