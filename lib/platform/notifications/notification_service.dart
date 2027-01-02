import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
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
  final List<ScheduledReminder> _pendingWindowsReminders =
      <ScheduledReminder>[];
  final Set<String> _windowsNativelyScheduledKeys = <String>{};
  final Set<String> _firedWindowsKeys = <String>{};
  Timer? _windowsWallClockTimer;
  Timer? _windowsRefreshTimer;
  bool _checkingWindowsDue = false;
  String? lastError;
  static const _windowsChannel =
      MethodChannel('organizer/windows_notifications');
  Future<void>? _initFuture;
  bool _initialized = false;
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
      if (!_tzInitialized) {
        tz_data.initializeTimeZones();
        _tzInitialized = true;
      }
      if (PlatformInfo.isAndroid) {
        const initSettings = InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_organizer'),
        );
        final ready = await _plugin.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: _onForegroundResponse,
          onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
        );
        if (ready != true) {
          throw StateError('Не удалось включить уведомления Android');
        }
      } else if (PlatformInfo.isWindows) {
        final exeDir = p.dirname(Platform.resolvedExecutable);
        final candidateIcon = p.join(exeDir, 'data', 'organizer_app.ico');
        final iconPath =
            File(candidateIcon).existsSync() ? candidateIcon : null;
        final initSettings = InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: 'Organizer',
            appUserModelId: 'dev.personal.Organizer',
            guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
            iconPath: iconPath,
          ),
        );
        final ready = await _plugin.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: _onForegroundResponse,
        );
        if (ready != true) {
          throw StateError('Не удалось зарегистрировать уведомления Windows');
        }
      }
      _initialized = true;
      lastError = null;
    } catch (error) {
      lastError = 'Не удалось включить уведомления: $error';
      debugPrint(lastError);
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
      final canExact =
          await androidImpl?.canScheduleExactNotifications() ?? false;
      if (!canExact) {
        await androidImpl?.requestExactAlarmsPermission();
      }
    } catch (_) {}
  }

  /// Parses `mark_done` action payload across Android (`actionId == 'mark_done'`)
  /// and Windows (`actionId == 'mark_done:<payload>'`).
  @visibleForTesting
  static String? parseMarkDonePayload({
    String? actionId,
    String? payload,
  }) {
    if (actionId == 'mark_done') {
      return (payload != null && payload.isNotEmpty) ? payload : null;
    }
    if (actionId != null && actionId.startsWith('mark_done:')) {
      final extracted = actionId.substring('mark_done:'.length);
      return extracted.isNotEmpty ? extracted : null;
    }
    return null;
  }

  void _onForegroundResponse(NotificationResponse response) {
    final markDonePayload = parseMarkDonePayload(
      actionId: response.actionId,
      payload: response.payload,
    );
    if (markDonePayload != null) {
      final db = _boundDb;
      final sync = _boundSync;
      if (db != null && sync != null) {
        unawaited(
          applyMarkDonePayload(payload: markDonePayload, db: db, sync: sync),
        );
      }
      return;
    }
    if (PlatformInfo.isWindows) {
      unawaited(WindowsDesktopService.instance.showMainWindow());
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

      final tasks =
          await (db.select(db.tasks)..where((t) => t.deletedAt.isNull())).get();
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
        catchUpWindow: PlatformInfo.isWindows
            ? const Duration(minutes: 15)
            : Duration.zero,
        horizonDays: PlatformInfo.isAndroid ? 30 : 7,
        defaultTaskReminderOffsets: defaultTaskReminders,
        dailyHabitsReminderEnabled:
            settings?.dailyHabitsReminderEnabled ?? false,
        dailyHabitsReminderTime: settings?.dailyHabitsReminderTime,
      );

      if (PlatformInfo.isAndroid) {
        await _rescheduleAndroid(reminders);
      } else if (PlatformInfo.isWindows) {
        await _rescheduleWindows(reminders);
      }
    } catch (error) {
      lastError = 'Не удалось обновить напоминания: $error';
      debugPrint(lastError);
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
        final allowMarkDone = r.kind == ReminderTargetKind.task ||
            r.kind == ReminderTargetKind.habit;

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
    _windowsWallClockTimer?.cancel();
    _windowsWallClockTimer = null;
    _windowsRefreshTimer?.cancel();
    _windowsRefreshTimer = null;
    _pendingWindowsReminders.clear();
    _windowsNativelyScheduledKeys.clear();
  }

  String _windowsReminderKey(ScheduledReminder r) =>
      '${r.notificationId}:${r.localDateTime.millisecondsSinceEpoch}';

  WindowsNotificationDetails _windowsDetailsFor(ScheduledReminder r) {
    final allowMarkDone =
        r.kind == ReminderTargetKind.task || r.kind == ReminderTargetKind.habit;
    return WindowsNotificationDetails(
      actions: allowMarkDone
          ? <WindowsAction>[
              WindowsAction(
                content: 'Выполнено',
                arguments: 'mark_done:${r.payload}',
              ),
            ]
          : const <WindowsAction>[],
    );
  }

  Future<void> _rescheduleWindows(List<ScheduledReminder> reminders) async {
    // Preserve due native reminders across syncs; cancelling all at the firing
    // boundary used to silently discard them before Windows displayed them.
    final previousNativeKeys = Set<String>.of(_windowsNativelyScheduledKeys);
    _clearWindowsScheduled();
    final now = DateTime.now();
    final cutoff = now.add(const Duration(hours: 48));
    final eligible = reminders
        .where((r) =>
            !r.localDateTime.isAfter(cutoff) &&
            !r.localDateTime
                .isBefore(now.subtract(const Duration(minutes: 15))))
        .toList();
    final desiredIds = eligible.map((r) => r.notificationId).toSet();
    final pending = await _plugin.pendingNotificationRequests();
    final nativeIds = pending.map((r) => r.id).toSet();
    for (final staleId in nativeIds.difference(desiredIds)) {
      await _plugin.cancel(id: staleId);
    }

    for (final r in eligible) {
      final fireAt = r.localDateTime;
      final key = _windowsReminderKey(r);
      _pendingWindowsReminders.add(r);
      if (_firedWindowsKeys.contains(key)) continue;
      if (!fireAt.isAfter(now) &&
          previousNativeKeys.contains(key) &&
          !nativeIds.contains(r.notificationId)) {
        // A previously accepted native notification has left the OS queue.
        _firedWindowsKeys.add(key);
        continue;
      }
      if (nativeIds.contains(r.notificationId)) {
        if (previousNativeKeys.contains(key) || !fireAt.isAfter(now)) {
          _windowsNativelyScheduledKeys.add(key);
          continue;
        }
        // The same task can move to another time without changing its ID.
        await _plugin.cancel(id: r.notificationId);
      }

      if (fireAt.isAfter(now.add(const Duration(seconds: 2))) &&
          !_firedWindowsKeys.contains(key)) {
        final scheduledAt = tz.TZDateTime.from(fireAt, tz.UTC);
        final details = NotificationDetails(windows: _windowsDetailsFor(r));
        try {
          await _plugin.zonedSchedule(
            id: r.notificationId,
            scheduledDate: scheduledAt,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            title: r.title,
            body: r.body,
            payload: r.payload,
          );
        } catch (_) {
          // Will be handled by the wall-clock fallback ticker below.
        }
      }
    }

    // The Windows FFI plugin does not propagate a false schedule result. Verify
    // the actual OS queue before treating any notification as natively queued.
    final acceptedIds =
        (await _plugin.pendingNotificationRequests()).map((r) => r.id).toSet();
    for (final r in _pendingWindowsReminders) {
      if (acceptedIds.contains(r.notificationId)) {
        _windowsNativelyScheduledKeys.add(_windowsReminderKey(r));
      }
    }

    if (_pendingWindowsReminders.isNotEmpty) {
      unawaited(_checkWindowsWallClockDue());
      _windowsWallClockTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_checkWindowsWallClockDue()),
      );
    }

    final db = _boundDb;
    if (db != null) {
      _windowsRefreshTimer = Timer(const Duration(hours: 6), () {
        scheduleReschedule(db);
      });
    }
  }

  Future<void> _checkWindowsWallClockDue() async {
    if (!PlatformInfo.isWindows || !_initialized || _checkingWindowsDue) return;
    _checkingWindowsDue = true;
    try {
      final now = DateTime.now();
      Set<int>? nativeIds;
      for (final r in List<ScheduledReminder>.of(_pendingWindowsReminders)) {
        final key = _windowsReminderKey(r);
        if (_firedWindowsKeys.contains(key)) continue;

        final fireAt = r.localDateTime;
        final diff = now.difference(fireAt);
        if (diff >= Duration.zero && diff <= const Duration(minutes: 15)) {
          if (_windowsNativelyScheduledKeys.contains(key)) {
            nativeIds ??= (await _plugin.pendingNotificationRequests())
                .map((r) => r.id)
                .toSet();
            if (!nativeIds.contains(r.notificationId)) {
              _firedWindowsKeys.add(key);
              continue;
            }
            if (diff < const Duration(seconds: 20)) continue;
            // A native toast stuck in the queue is retried by the running app.
            await _plugin.cancel(id: r.notificationId);
            _windowsNativelyScheduledKeys.remove(key);
          }
          try {
            await _plugin.show(
              id: r.notificationId,
              title: r.title,
              body: r.body,
              notificationDetails: NotificationDetails(
                windows: _windowsDetailsFor(r),
              ),
              payload: r.payload,
            );
            _firedWindowsKeys.add(key);
          } catch (error) {
            lastError = 'Не удалось показать напоминание: $error';
            debugPrint(lastError);
          }
        }
      }
    } catch (error) {
      lastError = 'Не удалось проверить напоминания: $error';
      debugPrint(lastError);
    } finally {
      _checkingWindowsDue = false;
    }
  }

  /// Shows an immediate local notification (e.g. Multiwork project events).
  Future<bool> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String channelId = 'project_events_v1',
    String channelName = 'События проектов',
    String channelDescription = 'Уведомления об изменениях в общих проектах',
  }) async {
    if (!_isSupportedRuntime) return false;
    try {
      await initialize();
      if (!_initialized) return false;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          icon: 'ic_stat_organizer',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.public,
        ),
        windows: const WindowsNotificationDetails(),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
      lastError = null;
      return true;
    } catch (error) {
      lastError = 'Не удалось отправить уведомление: $error';
      debugPrint(lastError);
      return false;
    }
  }

  /// Shows an immediate test notification (useful on Windows desktop settings).
  Future<bool> showTestNotification() async {
    if (!_isSupportedRuntime) return false;
    try {
      await initialize();
      if (!_initialized) return false;
      if (PlatformInfo.isWindows) {
        final status = await _windowsChannel.invokeMethod<String>('status');
        if (status != 'enabled') {
          lastError = switch (status) {
            'disabledForApplication' =>
              'Разрешите уведомления Organizer в параметрах Windows',
            'disabledForUser' => 'Включите уведомления в параметрах Windows',
            'disabledByGroupPolicy' ||
            'disabledByManifest' =>
              'Уведомления запрещены политикой Windows',
            _ => 'Windows не разрешила уведомления Organizer',
          };
          return false;
        }
      }
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'tasks_reminders_v2',
          'Напоминания задач',
          channelDescription: 'Уведомления о запланированных задачах',
          icon: 'ic_stat_organizer',
          importance: Importance.max,
          priority: Priority.max,
        ),
        windows: WindowsNotificationDetails(),
      );
      await _plugin.show(
        id: 990001,
        title: 'Organizer',
        body: 'Уведомления работают корректно.',
        notificationDetails: details,
        payload: 'test:notification',
      );
      lastError = null;
      return true;
    } catch (error) {
      lastError = 'Не удалось отправить уведомление: $error';
      return false;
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
