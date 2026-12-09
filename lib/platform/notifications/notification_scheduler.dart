import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../features/habits/domain/habit_engine.dart';
import '../../../features/habits/domain/habit_models.dart';
import '../../../features/tasks/domain/task_models.dart';

enum ReminderTargetKind { task, event, habit, habitDigest }

/// Single planned local notification within the rolling window.
class ScheduledReminder {
  final int notificationId;
  final ReminderTargetKind kind;
  final String entityId;
  final String title;
  final String body;
  final LocalDate date;
  final int hour;
  final int minute;

  const ScheduledReminder({
    required this.notificationId,
    required this.kind,
    required this.entityId,
    required this.title,
    required this.body,
    required this.date,
    required this.hour,
    required this.minute,
  });

  DateTime get localDateTime =>
      DateTime(date.year, date.month, date.day, hour, minute);

  String get payload => switch (kind) {
        ReminderTargetKind.task => 'task:$entityId:${date.toIsoString()}',
        ReminderTargetKind.event => 'event:$entityId:${date.toIsoString()}',
        ReminderTargetKind.habit => 'habit:$entityId:${date.toIsoString()}',
        ReminderTargetKind.habitDigest =>
          'habit_digest:$entityId:${date.toIsoString()}',
      };
}

/// Pure 7-day notification planner with smart habit cancellation (PLAN.md §8.2).
///
/// If a habit is already completed on `today` (including via incoming Syncthing
/// events), today's habit reminder is omitted automatically.
abstract final class NotificationPlanner {
  static ({int hour, int minute})? parseTime(String? raw) {
    if (raw == null) return null;
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return (hour: h, minute: m);
  }

  /// Plans upcoming reminders over `[now, now + horizonDays]`.
  static List<ScheduledReminder> planUpcoming({
    required List<Task> tasks,
    required List<Habit> habits,
    required Map<String, Map<LocalDate, HabitLog>> logsByHabit,
    required DateTime now,
    Duration catchUpWindow = Duration.zero,
    int horizonDays = 7,
    List<int> defaultTaskReminderOffsets = const <int>[0],
    bool dailyHabitsReminderEnabled = false,
    String? dailyHabitsReminderTime,
  }) {
    final today = LocalDate.fromDateTime(now);
    final earliest = now.subtract(catchUpWindow);
    final endDay = today.addDays(horizonDays - 1);
    final result = <ScheduledReminder>[];

    // 1. Open task reminders (multi-offset before `scheduledDate`/`deadline` + `scheduledTime`)
    for (final t in tasks) {
      if (t.deletedAt != null) continue;
      if (TaskStatus.fromValue(t.status).isClosed) continue;
      final date =
          LocalDate.tryParse(t.scheduledDate) ?? LocalDate.tryParse(t.deadline);
      if (date == null) continue;

      final explicitOffsets =
          TaskReminderHelper.parseOffsets(t.reminderOffsetsJson);
      final offsets = explicitOffsets ?? defaultTaskReminderOffsets;
      if (offsets.isEmpty) continue;

      final parsedTime = parseTime(t.scheduledTime);
      final effectiveTime =
          parsedTime ?? (explicitOffsets != null ? (hour: 9, minute: 0) : null);
      if (effectiveTime == null) continue;

      final anchorAt = DateTime(
        date.year,
        date.month,
        date.day,
        effectiveTime.hour,
        effectiveTime.minute,
      );

      for (final offsetMin in offsets) {
        final fireAt = anchorAt.subtract(Duration(minutes: offsetMin));
        if (!fireAt.isAfter(earliest)) continue;
        final fireDate = LocalDate.fromDateTime(fireAt);
        if (fireDate > endDay) continue;

        final body = t.isEvent
            ? (offsetMin == 0
                ? 'Событие наступило'
                : 'Скоро событие (${TaskReminderHelper.formatOffsetLabel(offsetMin).toLowerCase()})')
            : (offsetMin == 0
                ? 'Напоминание о задаче'
                : 'Напоминание (${TaskReminderHelper.formatOffsetLabel(offsetMin).toLowerCase()})');

        final kind =
            t.isEvent ? ReminderTargetKind.event : ReminderTargetKind.task;
        final keyPrefix = t.isEvent ? 'event' : 'task';

        result.add(
          ScheduledReminder(
            notificationId: _stableId(
              '$keyPrefix:${t.id}:${date.toIsoString()}:m:$offsetMin',
            ),
            kind: kind,
            entityId: t.id,
            title: t.title,
            body: body,
            date: fireDate,
            hour: fireAt.hour,
            minute: fireAt.minute,
          ),
        );
      }
    }

    // 2. Active habit reminders (`reminderTime`, supports multi-dose for medication)
    for (final h in habits) {
      if (h.deletedAt != null || h.isArchived) continue;
      final parsedTimes = HabitEngine.parseReminderTimes(h.reminderTime);
      if (parsedTimes.isEmpty) continue;

      final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
      final type = HabitType.fromValue(h.habitType);
      final schedule = HabitScheduleType.fromValue(h.scheduleType);

      // Compute current week completion count for `times_per_week`
      int doneInWeek(LocalDate d) {
        var count = 0;
        for (final wd in d.weekDays) {
          if (HabitEngine.isDayCompleted(h, logs[wd])) count++;
        }
        return count;
      }

      final specificDate = LocalDate.tryParse(h.reminderDate);
      final reminderMask = h.reminderWeekdaysMask;

      for (var doseIdx = 0; doseIdx < parsedTimes.length; doseIdx++) {
        final timeStr = parsedTimes[doseIdx];
        final time = parseTime(timeStr);
        if (time == null) continue;

        for (var offset = 0; offset < horizonDays; offset++) {
          final day = today.addDays(offset);
          final fireAt = DateTime(
            day.year,
            day.month,
            day.day,
            time.hour,
            time.minute,
          );
          if (!fireAt.isAfter(earliest)) continue;

          // Smart cancellation: skip if today's habit (or specific dose) is done.
          if (day == today) {
            if (HabitEngine.isDayCompleted(h, logs[today]) ||
                HabitEngine.isDayRelapse(h, logs[today])) {
              continue;
            }
            if (type == HabitType.medication &&
                parsedTimes.length > 1 &&
                HabitEngine.isMedicationDoseDone(h, logs[today], doseIdx)) {
              continue;
            }
          }

          final bool shouldNotify;
          if (specificDate != null) {
            shouldNotify = day == specificDate;
          } else if (reminderMask != null && reminderMask != 0) {
            if (schedule == HabitScheduleType.timesPerWeek &&
                type != HabitType.anti) {
              final target = (h.targetPerWeek ?? 3).clamp(1, 6);
              if (day.isSameWeek(today) && doneInWeek(today) >= target) {
                continue;
              }
            }
            shouldNotify = (reminderMask & (1 << (day.weekday - 1))) != 0;
          } else {
            if (schedule == HabitScheduleType.timesPerWeek &&
                type != HabitType.anti) {
              final target = (h.targetPerWeek ?? 3).clamp(1, 6);
              if (day.isSameWeek(today) && doneInWeek(today) >= target) {
                continue;
              }
            }

            shouldNotify = HabitEngine.isDueOn(
              habit: h,
              date: day,
              logsByDate: logs,
            );
          }
          if (!shouldNotify) continue;

          final stableKey = parsedTimes.length > 1
              ? 'habit:${h.id}:${day.toIsoString()}:dose:$doseIdx'
              : 'habit:${h.id}:${day.toIsoString()}';
          final body = type == HabitType.anti
              ? 'Отметить чистый день'
              : (type == HabitType.medication
                  ? (parsedTimes.length > 1
                      ? 'Приём лекарства · $timeStr'
                      : 'Приём лекарства')
                  : 'Напоминание о привычке');

          result.add(
            ScheduledReminder(
              notificationId: _stableId(stableKey),
              kind: ReminderTargetKind.habit,
              entityId: h.id,
              title: h.name,
              body: body,
              date: day,
              hour: time.hour,
              minute: time.minute,
            ),
          );
        }
      }
    }

    // 3. Daily unfinished habits digest (excludes weekly quota habits like N/week)
    final digestTime =
        dailyHabitsReminderEnabled ? parseTime(dailyHabitsReminderTime) : null;
    if (digestTime != null) {
      final eligibleHabits = habits.where((h) {
        if (h.deletedAt != null || h.isArchived) return false;
        final type = HabitType.fromValue(h.habitType);
        final schedule = HabitScheduleType.fromValue(h.scheduleType);
        if (schedule == HabitScheduleType.timesPerWeek) return false;
        if (type == HabitType.anti && (h.targetPerWeek ?? 0) > 0) return false;
        return true;
      }).toList();

      for (var offset = 0; offset < horizonDays; offset++) {
        final day = today.addDays(offset);
        final fireAt = DateTime(
          day.year,
          day.month,
          day.day,
          digestTime.hour,
          digestTime.minute,
        );
        if (!fireAt.isAfter(earliest)) continue;

        final unfinished = <Habit>[];
        for (final h in eligibleHabits) {
          final logs = logsByHabit[h.id] ?? const <LocalDate, HabitLog>{};
          final isDue = HabitEngine.isDueOn(
            habit: h,
            date: day,
            logsByDate: logs,
          );
          if (isDue &&
              !HabitEngine.isDayCompleted(h, logs[day]) &&
              !HabitEngine.isDayRelapse(h, logs[day])) {
            unfinished.add(h);
          }
        }
        if (unfinished.isEmpty) continue;

        final namesPreview = unfinished.take(3).map((h) => h.name).join(', ');
        final body = unfinished.length == 1
            ? 'Осталась 1 привычка: ${unfinished.first.name}'
            : 'Осталось ${unfinished.length}: $namesPreview${unfinished.length > 3 ? '…' : ''}';

        result.add(
          ScheduledReminder(
            notificationId: _stableId('habit_digest:${day.toIsoString()}'),
            kind: ReminderTargetKind.habitDigest,
            entityId: 'daily_habits_digest',
            title: 'Невыполненные привычки',
            body: body,
            date: day,
            hour: digestTime.hour,
            minute: digestTime.minute,
          ),
        );
      }
    }

    result.sort((a, b) => a.localDateTime.compareTo(b.localDateTime));
    return result;
  }

  /// Deterministic positive 31-bit FNV-1a hash for Android/Windows notification IDs.
  static int _stableId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
