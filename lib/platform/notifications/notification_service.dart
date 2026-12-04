import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../app/state/ui_prefs_provider.dart';
import '../../core/date/local_date.dart';
import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/sync_coordinator.dart';
import '../../data/sync/sync_providers.dart';
import '../../features/habits/data/habit_repository.dart';
import '../../features/habits/domain/habit_models.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_models.dart';
import '../platform_info.dart';
import '../windows/windows_desktop_service.dart';
import 'notification_scheduler.dart';

/// Top-level background callback for Android notification "Выполнено" action.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  if (response.actionId != 'mark_done' || response.payload == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(_handleMarkDoneInBackgroundIsolate(response.payload!));
}

Future<void> _handleMarkDoneInBackgroundIsolate(String payload) async {
  try {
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
      await NotificationService.applyMarkDonePayload(
        payload: payload,
        db: db,
        sync: sync,
      );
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

/// Cross-platform notification service (Android scheduled alarms + Windows toasts).
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final List<Timer> _windowsTimers = <Timer>[];
  final List<LocalNotification> _windowsNotifications = <LocalNotification>[];
  Timer? _windowsRefreshTimer;
  Future<void>? _initFuture;
  bool _initialized = false;
  bool _windowsLocalNotifierReady = false;
  bool _tzInitialized = false;
  Timer? _rescheduleDebounce;
  Future<void> _rescheduleQueue = Future<void>.value();

  AppDatabase? _boundDb;
  SyncCoordinator? _boundSync;

  static bool get _isSupportedRuntime =>
      (PlatformInfo.isAndroid || PlatformInfo.isWindows) &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      !WidgetsBinding.instance.runtimeType.toString().contains('Test');

  void bindContext({
    required AppDatabase db,
    required SyncCoordinator sync,
  }) {
    _boundDb = db;
    _boundSync = sync;
  }

  Future<void> initialize() {
    if (!_isSupportedRuntime || _initialized) {
      return Future<void>.value();
    }
    return _initFuture ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    try {
      if (PlatformInfo.isAndroid) {
        if (!_tzInitialized) {
          tz_data.initializeTimeZones();
          _tzInitialized = true;
        }

        const initSettings = InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_organizer'),
        );
        await _plugin.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: _onForegroundResponse,
          onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
        );
      } else if (PlatformInfo.isWindows) {
        try {
          await localNotifier.setup(
            appName: 'Organizer',
            shortcutPolicy: ShortcutPolicy.requireCreate,
          );
          _windowsLocalNotifierReady = true;
        } catch (_) {
          _windowsLocalNotifierReady = false;
        }
        const initSettings = InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: 'Organizer',
            appUserModelId: 'dev.personal.Organizer',
            guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
          ),
        );
        try {
          await _plugin.initialize(
            settings: initSettings,
            onDidReceiveNotificationResponse: _onForegroundResponse,
          );
        } catch (_) {
          if (!_windowsLocalNotifierReady) rethrow;
        }
      }
      _initialized = true;
    } catch (_) {
      _initFuture = null;
    }
  }

  /// Requests Android notification & exact alarm permissions safely after UI render.
  Future<void> requestPermissionIfNeeded() async {
    if (!_isSupportedRuntime || !PlatformInfo.isAndroid) return;
    try {
      await initialize();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      final canExact = await androidImpl?.canScheduleExactNotifications() ?? false;
      if (!canExact) {
        await androidImpl?.requestExactAlarmsPermission();
      }
    } catch (_) {}
  }

  void _onForegroundResponse(NotificationResponse response) {
    if (response.actionId != 'mark_done' || response.payload == null) return;
    final db = _boundDb;
    final sync = _boundSync;
    if (db != null && sync != null) {
      unawaited(
        applyMarkDonePayload(payload: response.payload!, db: db, sync: sync),
      );
    }
  }

  /// Marks a task or habit completed via `SyncCoordinator` from a notification action.
  static Future<void> applyMarkDonePayload({
    required String payload,
    required AppDatabase db,
    required SyncCoordinator sync,
  }) async {
    final parts = payload.split(':');
    if (parts.length < 3) return;
    final kind = parts[0];
    final entityId = parts[1];
    final date = LocalDate.tryParse(parts[2]) ?? LocalDate.today();

    if (kind == 'task') {
      final task = await (db.select(db.tasks)
            ..where((t) => t.id.equals(entityId) & t.deletedAt.isNull()))
          .getSingleOrNull();
      if (task == null) return;
      final repo = TaskRepository(db: db, sync: sync);
      await repo.toggleTaskCompletion(task, today: date);
    } else if (kind == 'habit') {
      final habit = await (db.select(db.habits)
            ..where((h) => h.id.equals(entityId) & h.deletedAt.isNull()))
          .getSingleOrNull();
      if (habit == null) return;
      final repo = HabitRepository(db: db, sync: sync);
      switch (HabitType.fromValue(habit.habitType)) {
        case HabitType.binary:
        case HabitType.medication:
          await repo.toggleBinaryDay(habit, date);
        case HabitType.quantitative:
          await repo.incrementQuantitativeDay(habit, date);
        case HabitType.anti:
          await repo.toggleAntiCleanDay(habit, date);
      }
    }
  }

  void scheduleReschedule(AppDatabase db) {
    if (!_isSupportedRuntime) return;
    _rescheduleDebounce?.cancel();
    _rescheduleDebounce = Timer(const Duration(milliseconds: 300), () {
      _rescheduleQueue = _rescheduleQueue.then((_) => rescheduleAll(db));
    });
  }

  /// Recomputes and reschedules all reminders for the upcoming horizon.
  Future<void> rescheduleAll(AppDatabase db) async {
    if (!_isSupportedRuntime) return;
    try {
      await initialize();
      if (!_initialized) return;

      final tasks = await (db.select(db.tasks)
            ..where((t) => t.deletedAt.isNull()))
          .get();
      final habits = await (db.select(db.habits)
            ..where((h) => h.deletedAt.isNull() & h.isArchived.equals(false)))
          .get();
      final logs = await (db.select(db.habitLogs)
            ..where((l) => l.deletedAt.isNull()))
          .get();

      final logsByHabit = <String, Map<LocalDate, HabitLog>>{};
      for (final l in logs) {
        final d = LocalDate.tryParse(l.dateKey);
        if (d == null) continue;
        logsByHabit.putIfAbsent(l.habitId, () => <LocalDate, HabitLog>{})[d] =
            l;
      }

      final settings = await (db.select(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .getSingleOrNull();
      final defaultTaskReminders = TaskReminderHelper.parseDefaultOffsets(
        settings?.defaultTaskRemindersJson,
      );

      final reminders = NotificationPlanner.planUpcoming(
        tasks: tasks,
        habits: habits,
        logsByHabit: logsByHabit,
        now: DateTime.now(),
        horizonDays: PlatformInfo.isAndroid ? 30 : 7,
        defaultTaskReminderOffsets: defaultTaskReminders,
        dailyHabitsReminderEnabled:
            settings?.dailyHabitsReminderEnabled ?? false,
        dailyHabitsReminderTime: settings?.dailyHabitsReminderTime,
      );

      if (PlatformInfo.isAndroid) {
        await _rescheduleAndroid(reminders);
      } else if (PlatformInfo.isWindows) {
        _rescheduleWindows(reminders);
      }
    } catch (_) {
      // Never crash app startup or background sync on notification failures.
    }
  }

  Future<void> _rescheduleAndroid(List<ScheduledReminder> reminders) async {
    try {
      await _plugin.cancelAll();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact =
          await androidImpl?.canScheduleExactNotifications() ?? false;
      final primaryMode = canExact
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle;

      for (final r in reminders.take(48)) {
        final isTask = r.kind == ReminderTargetKind.task;
        final isEvent = r.kind == ReminderTargetKind.event;
        final allowMarkDone =
            r.kind == ReminderTargetKind.task || r.kind == ReminderTargetKind.habit;

        final channelId = switch (r.kind) {
          ReminderTargetKind.task => 'tasks_reminders_v2',
          ReminderTargetKind.event => 'events_reminders_v2',
          ReminderTargetKind.habit ||
          ReminderTargetKind.habitDigest =>
            'habits_reminders_v2',
        };
        final channelName = switch (r.kind) {
          ReminderTargetKind.task => 'Напоминания задач',
          ReminderTargetKind.event => 'События',
          ReminderTargetKind.habit ||
          ReminderTargetKind.habitDigest =>
            'Напоминания привычек',
        };
        final channelDesc = switch (r.kind) {
          ReminderTargetKind.task => 'Уведомления о запланированных задачах',
          ReminderTargetKind.event => 'Уведомления о наступивших событиях',
          ReminderTargetKind.habit ||
          ReminderTargetKind.habitDigest =>
            'Умные напоминания о привычках',
        };

        final details = NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDesc,
            icon: 'ic_stat_organizer',
            importance: Importance.max,
            priority: Priority.max,
            category: isEvent
                ? AndroidNotificationCategory.event
                : (isTask
                    ? AndroidNotificationCategory.reminder
                    : AndroidNotificationCategory.reminder),
            visibility: NotificationVisibility.public,
            actions: allowMarkDone
                ? const <AndroidNotificationAction>[
                    AndroidNotificationAction(
                      'mark_done',
                      'Выполнено',
                      showsUserInterface: false,
                      cancelNotification: true,
                    ),
                  ]
                : const <AndroidNotificationAction>[],
          ),
        );

        final scheduledAt = tz.TZDateTime.from(r.localDateTime, tz.UTC);
        try {
          await _plugin.zonedSchedule(
            id: r.notificationId,
            scheduledDate: scheduledAt,
            notificationDetails: details,
            androidScheduleMode: primaryMode,
            title: r.title,
            body: r.body,
            payload: r.payload,
          );
        } catch (_) {
          try {
            await _plugin.zonedSchedule(
              id: r.notificationId,
              scheduledDate: scheduledAt,
              notificationDetails: details,
              androidScheduleMode: canExact
                  ? AndroidScheduleMode.exactAllowWhileIdle
                  : AndroidScheduleMode.inexactAllowWhileIdle,
              title: r.title,
              body: r.body,
              payload: r.payload,
            );
          } catch (_) {}
        }
      }
    } catch (_) {
      // Safe fallback when alarm permissions or channels are unavailable.
    }
  }

  void _clearWindowsScheduled() {
    for (final timer in _windowsTimers) {
      timer.cancel();
    }
    _windowsTimers.clear();
    _windowsRefreshTimer?.cancel();
    _windowsRefreshTimer = null;
    for (final n in _windowsNotifications) {
      localNotifier.removeListener(n);
    }
    _windowsNotifications.clear();
  }

  void _rescheduleWindows(List<ScheduledReminder> reminders) {
    _clearWindowsScheduled();

    final now = DateTime.now();
    final cutoff = now.add(const Duration(hours: 24));

    for (final r in reminders) {
      final fireAt = r.localDateTime;
      if (!fireAt.isAfter(now) || fireAt.isAfter(cutoff)) continue;
      final delay = fireAt.difference(now);
      final allowMarkDone =
          r.kind == ReminderTargetKind.task || r.kind == ReminderTargetKind.habit;

      _windowsTimers.add(
        Timer(delay, () async {
          try {
            if (_windowsLocalNotifierReady) {
              final notification = LocalNotification(
                identifier:
                    '${r.kind.name}:${r.entityId}:${r.date.toIsoString()}:${r.hour}:${r.minute}',
                title: r.title,
                body: r.body,
                actions: allowMarkDone
                    ? <LocalNotificationAction>[
                        LocalNotificationAction(text: 'Выполнено'),
                      ]
                    : null,
              );
              notification.onClick = () async {
                try {
                  await WindowsDesktopService.instance.showMainWindow();
                } catch (_) {}
              };
              if (allowMarkDone) {
                notification.onClickAction = (_) {
                  final db = _boundDb;
                  final sync = _boundSync;
                  if (db != null && sync != null) {
                    unawaited(
                      applyMarkDonePayload(
                        payload: r.payload,
                        db: db,
                        sync: sync,
                      ),
                    );
                  }
                };
              }
              notification.onClose = (_) {
                localNotifier.removeListener(notification);
                _windowsNotifications.remove(notification);
              };
              _windowsNotifications.add(notification);
              await notification.show();
            } else {
              await _plugin.show(
                id: r.notificationId,
                title: r.title,
                body: r.body,
                notificationDetails: const NotificationDetails(
                  windows: WindowsNotificationDetails(),
                ),
                payload: r.payload,
              );
            }
          } catch (_) {}
        }),
      );
    }

    final db = _boundDb;
    if (db != null) {
      _windowsRefreshTimer = Timer(const Duration(hours: 12), () {
        scheduleReschedule(db);
      });
    }
  }

  void dispose() {
    _rescheduleDebounce?.cancel();
    _clearWindowsScheduled();
  }
}

/// Automatically reschedules notifications whenever local or synced data changes.
final notificationCoordinatorProvider = Provider<void>((ref) {
  final db = ref.watch(databaseProvider);
  final sync = ref.watch(syncCoordinatorProvider);

  NotificationService.instance.bindContext(db: db, sync: sync);
  NotificationService.instance.scheduleReschedule(db);

  final sub = sync.onDataChanged.listen((_) {
    NotificationService.instance.scheduleReschedule(db);
  });
  ref.onDispose(() {
    sub.cancel();
  });
});
