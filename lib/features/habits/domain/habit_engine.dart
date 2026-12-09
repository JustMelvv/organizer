import 'dart:math' as math;

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import 'habit_models.dart';

/// Strict habit streak, due-date, and At-Risk evaluation engine (PLAN.md §5.2).
abstract final class HabitEngine {
  /// Returns the course start date for a [HabitType.medication] habit, or `null`.
  static LocalDate? medicationStartDate(Habit habit) {
    if (HabitType.fromValue(habit.habitType) != HabitType.medication) {
      return null;
    }
    return LocalDate.tryParse(habit.courseStartDate) ??
        LocalDate.tryParse(habit.anchorDate);
  }

  /// Returns the inclusive course end date for a finite-duration
  /// [HabitType.medication] habit, or `null` for indefinite/non-medication habits.
  static LocalDate? medicationEndDate(Habit habit) {
    final start = medicationStartDate(habit);
    final duration = habit.courseDurationDays;
    if (start == null || duration == null || duration <= 0) return null;
    return start.addDays(duration - 1);
  }

  /// Whether a finite medication course has already ended before [today].
  static bool isMedicationExpired(Habit habit, LocalDate today) {
    final end = medicationEndDate(habit);
    return end != null && today > end;
  }

  /// Structured medication course progress relative to [today].
  static ({
    int dayIndex,
    int? totalDays,
    LocalDate start,
    LocalDate? end,
    bool notStarted,
    bool expired,
  })? medicationCourseInfo(Habit habit, LocalDate today) {
    final start = medicationStartDate(habit);
    if (start == null) return null;
    final duration =
        (habit.courseDurationDays != null && habit.courseDurationDays! > 0)
            ? habit.courseDurationDays
            : null;
    final end = duration != null ? start.addDays(duration - 1) : null;
    final notStarted = today < start;
    final expired = end != null && today > end;
    final dayIndex = today.differenceInDays(start) + 1;
    return (
      dayIndex: dayIndex,
      totalDays: duration,
      start: start,
      end: end,
      notStarted: notStarted,
      expired: expired,
    );
  }

  static int riskPriority(HabitRiskState state) => switch (state) {
        HabitRiskState.atRisk => 0,
        HabitRiskState.weekFailed => 1,
        HabitRiskState.onTrack => 2,
        HabitRiskState.completedToday => 3,
      };

  static HabitEvaluation evaluate({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate today,
    int? currentMinutesOfDay,
    int defaultAtRiskHour = 19,
    bool isPastWeek = false,
  }) {
    final type = HabitType.fromValue(habit.habitType);
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    final anchor = medicationStartDate(habit) ??
        LocalDate.tryParse(habit.anchorDate) ??
        today;

    final now = DateTime.now();
    final minutesNow =
        currentMinutesOfDay ?? (now.hour * 60 + now.minute);

    final todayLog = logsByDate[today];
    final todayCompleted = isDayCompleted(habit, todayLog);

    final weekDays = today.weekDays;
    var doneThisWeek = 0;
    var relapsesThisWeek = 0;
    for (final day in weekDays) {
      final log = logsByDate[day];
      if (isDayCompleted(habit, log)) {
        doneThisWeek++;
      }
      if (isDayRelapse(habit, log)) {
        relapsesThisWeek++;
      }
    }

    final isDue = isDueOn(
      habit: habit,
      date: today,
      logsByDate: logsByDate,
    );

    final int currentStreak;
    final int bestStreak;
    final String unitLabel;
    final int? weeklyTarget;
    final bool isAntiWeeklyLimit;
    final HabitRiskState riskState;

    if (type == HabitType.anti && (habit.targetPerWeek ?? 0) > 0) {
      final allowed = habit.targetPerWeek!.clamp(1, 6);
      weeklyTarget = allowed;
      isAntiWeeklyLimit = true;
      unitLabel = 'нед';

      if (relapsesThisWeek > allowed) {
        riskState = HabitRiskState.weekFailed;
      } else if (isPastWeek) {
        riskState = HabitRiskState.onTrack;
      } else if (todayCompleted) {
        riskState = HabitRiskState.completedToday;
      } else if (relapsesThisWeek == allowed) {
        riskState = HabitRiskState.atRisk;
      } else {
        riskState = HabitRiskState.onTrack;
      }

      final streaks = _computeAntiWeeklyStreaks(
        habit: habit,
        logsByDate: logsByDate,
        anchor: anchor,
        today: today,
        allowedPerWeek: allowed,
      );
      currentStreak = streaks.current;
      bestStreak = streaks.best;
    } else if (schedule == HabitScheduleType.timesPerWeek &&
        type != HabitType.anti) {
      final target = (habit.targetPerWeek ?? 3).clamp(1, 6);
      weeklyTarget = target;
      isAntiWeeklyLimit = false;
      unitLabel = 'нед';

      final remainingNeeded = math.max(0, target - doneThisWeek);
      final remainingDaysAfterToday =
          today.endOfWeek.differenceInDays(today);
      final daysLeft =
          remainingDaysAfterToday + (todayCompleted ? 0 : 1);

      if (isPastWeek) {
        riskState = doneThisWeek < target
            ? HabitRiskState.weekFailed
            : HabitRiskState.onTrack;
      } else if (remainingNeeded > daysLeft) {
        riskState = HabitRiskState.weekFailed;
      } else if (todayCompleted) {
        riskState = HabitRiskState.completedToday;
      } else if (remainingNeeded > 0 &&
          (remainingNeeded == daysLeft ||
              today.weekday >= DateTime.saturday)) {
        riskState = HabitRiskState.atRisk;
      } else {
        riskState = HabitRiskState.onTrack;
      }

      final streaks = _computeWeeklyStreaks(
        habit: habit,
        logsByDate: logsByDate,
        anchor: anchor,
        today: today,
        targetPerWeek: target,
        currentWeekFailed: riskState == HabitRiskState.weekFailed,
      );
      currentStreak = streaks.current;
      bestStreak = streaks.best;
    } else {
      weeklyTarget = null;
      isAntiWeeklyLimit = false;
      unitLabel = 'дн';

      if (isPastWeek) {
        riskState = HabitRiskState.onTrack;
      } else if (todayCompleted) {
        riskState = HabitRiskState.completedToday;
      } else if (isDue) {
        final thresholdMin = _resolveRiskMinutes(
          habit.reminderTime,
          defaultAtRiskHour,
        );
        riskState = minutesNow >= thresholdMin
            ? HabitRiskState.atRisk
            : HabitRiskState.onTrack;
      } else {
        riskState = HabitRiskState.onTrack;
      }

      final streaks = switch ((type, schedule)) {
        (HabitType.anti, _) => _computeDailyStreaks(
            habit: habit,
            logsByDate: logsByDate,
            anchor: anchor,
            today: today,
          ),
        (_, HabitScheduleType.daily) => _computeDailyStreaks(
            habit: habit,
            logsByDate: logsByDate,
            anchor: anchor,
            today: today,
          ),
        (_, HabitScheduleType.specificWeekdays) => _computeWeekdayStreaks(
            habit: habit,
            logsByDate: logsByDate,
            anchor: anchor,
            today: today,
          ),
        (_, HabitScheduleType.everyNDays) => _computeIntervalStreaks(
            habit: habit,
            logsByDate: logsByDate,
            anchor: anchor,
            today: today,
          ),
        (_, HabitScheduleType.timesPerWeek) => _computeDailyStreaks(
            habit: habit,
            logsByDate: logsByDate,
            anchor: anchor,
            today: today,
          ),
      };
      currentStreak = streaks.current;
      bestStreak = streaks.best;
    }

    return HabitEvaluation(
      currentStreak: currentStreak,
      bestStreak: bestStreak,
      streakUnitLabel: unitLabel,
      doneThisWeek: doneThisWeek,
      weeklyTarget: weeklyTarget,
      relapsesThisWeek: relapsesThisWeek,
      isAntiWeeklyLimit: isAntiWeeklyLimit,
      isDueToday: isDue,
      isCompletedToday: todayCompleted,
      riskState: riskState,
    );
  }

  /// Parses comma-separated `HH:mm` reminder times in chronological order.
  static List<String> parseReminderTimes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const <String>[];
    final seen = <String>{};
    final valid = <({int mins, String formatted})>[];
    for (final part in raw.split(',')) {
      final trimmed = part.trim();
      final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(trimmed);
      if (match == null) continue;
      final h = int.tryParse(match.group(1)!);
      final m = int.tryParse(match.group(2)!);
      if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
        continue;
      }
      final formatted =
          '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
      if (seen.add(formatted)) {
        valid.add((mins: h * 60 + m, formatted: formatted));
      }
    }
    valid.sort((a, b) => a.mins.compareTo(b.mins));
    return valid.map((e) => e.formatted).toList(growable: false);
  }

  /// Formats multiple `HH:mm` reminder times into canonical sorted storage string.
  static String? formatReminderTimes(Iterable<String> times) {
    final parsed = parseReminderTimes(times.join(','));
    if (parsed.isEmpty) return null;
    return parsed.join(',');
  }

  /// Scheduled dose times for a [HabitType.medication] habit.
  static List<String> medicationTimes(Habit habit) {
    if (HabitType.fromValue(habit.habitType) != HabitType.medication) {
      return const <String>[];
    }
    return parseReminderTimes(habit.reminderTime);
  }

  /// Total daily intake count for a [HabitType.medication] habit (timed and/or untimed).
  static int medicationDoseCount(Habit habit) {
    if (HabitType.fromValue(habit.habitType) != HabitType.medication) {
      return 0;
    }
    final timedCount = parseReminderTimes(habit.reminderTime).length;
    final configuredCount = habit.targetValue?.round() ?? 1;
    return math.max(timedCount, configuredCount).clamp(1, 8);
  }

  /// Labels for each daily medication intake (HH:mm if timed, otherwise `Приём N`).
  static List<String> medicationDoseLabels(Habit habit) {
    final total = medicationDoseCount(habit);
    if (total <= 0) return const <String>[];
    final times = parseReminderTimes(habit.reminderTime);
    return List<String>.generate(
      total,
      (i) => i < times.length ? times[i] : 'Приём ${i + 1}',
      growable: false,
    );
  }

  /// Bitmask of completed medication doses for [log].
  static int medicationDoseMask(Habit habit, HabitLog? log) {
    if (log == null || log.deletedAt != null) return 0;
    final doseCount = medicationDoseCount(habit);
    if (doseCount <= 1) {
      return log.status == HabitLogStatus.completed.value ? 1 : 0;
    }
    final fullMask = (1 << doseCount) - 1;
    final valInt = log.value.round();
    if (log.status == HabitLogStatus.partial.value || valInt > 1) {
      return valInt & fullMask;
    }
    if (log.status == HabitLogStatus.completed.value) {
      return fullMask;
    }
    return 0;
  }

  /// Whether dose [doseIndex] is marked as taken on [log].
  static bool isMedicationDoseDone(Habit habit, HabitLog? log, int doseIndex) {
    return (medicationDoseMask(habit, log) & (1 << doseIndex)) != 0;
  }

  /// Number of completed medication doses on [log].
  static int medicationDosesDoneCount(Habit habit, HabitLog? log) {
    final doseCount = medicationDoseCount(habit);
    final mask = medicationDoseMask(habit, log);
    var count = 0;
    for (var i = 0; i < doseCount; i++) {
      if ((mask & (1 << i)) != 0) count++;
    }
    return count;
  }

  /// Whether [log] satisfies completion for [habit] on that single day.
  static bool isDayCompleted(Habit habit, HabitLog? log) {
    if (log == null || log.deletedAt != null) return false;
    final type = HabitType.fromValue(habit.habitType);
    return switch (type) {
      HabitType.binary => log.status == HabitLogStatus.completed.value,
      HabitType.medication => () {
          final doseCount = medicationDoseCount(habit);
          if (doseCount <= 1) {
            return log.status == HabitLogStatus.completed.value;
          }
          return medicationDosesDoneCount(habit, log) >= doseCount;
        }(),
      HabitType.quantitative =>
        log.status == HabitLogStatus.completed.value ||
            (habit.targetValue != null &&
                habit.targetValue! > 0 &&
                log.value >= habit.targetValue!),
      HabitType.anti => log.status == HabitLogStatus.completed.value,
    };
  }

  static bool isDayRelapse(Habit habit, HabitLog? log) {
    if (log == null || log.deletedAt != null) return false;
    return HabitType.fromValue(habit.habitType) == HabitType.anti &&
        log.status == HabitLogStatus.relapse.value;
  }

  /// Whether [habit] is scheduled / relevant on [date].
  static bool isDueOn({
    required Habit habit,
    required LocalDate date,
    required Map<LocalDate, HabitLog> logsByDate,
  }) {
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.anti) return true;

    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    final anchor = medicationStartDate(habit) ??
        LocalDate.tryParse(habit.anchorDate) ??
        date;
    if (date < anchor) return false;
    final medEnd = medicationEndDate(habit);
    if (medEnd != null && date > medEnd) return false;

    switch (schedule) {
      case HabitScheduleType.daily:
        return true;
      case HabitScheduleType.timesPerWeek:
        final target = (habit.targetPerWeek ?? 3).clamp(1, 6);
        var doneInWeek = 0;
        for (final wd in date.weekDays) {
          if (isDayCompleted(habit, logsByDate[wd])) doneInWeek++;
        }
        return doneInWeek < target || isDayCompleted(habit, logsByDate[date]);
      case HabitScheduleType.specificWeekdays:
        final mask = habit.weekdaysMask ?? 0;
        return (mask & (1 << (date.weekday - 1))) != 0;
      case HabitScheduleType.everyNDays:
        final interval = math.max(2, habit.intervalDays ?? 2);
        LocalDate? lastCompleted;
        for (final entry in logsByDate.entries) {
          if (entry.key < date && isDayCompleted(habit, entry.value)) {
            if (lastCompleted == null || entry.key > lastCompleted) {
              lastCompleted = entry.key;
            }
          }
        }
        if (lastCompleted != null) {
          return date.differenceInDays(lastCompleted) >= interval;
        }
        return date.differenceInDays(anchor) % interval == 0;
    }
  }

  static int _resolveRiskMinutes(String? reminderTime, int defaultHour) {
    final times = parseReminderTimes(reminderTime);
    if (times.isNotEmpty) {
      final parts = times.last.split(':');
      final h = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      return h * 60 + m;
    }
    return defaultHour.clamp(0, 23) * 60;
  }

  static ({int current, int best}) _computeDailyStreaks({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate anchor,
    required LocalDate today,
  }) {
    final earliest = _earliestDate(anchor, logsByDate.keys);
    var best = 0;
    var running = 0;
    for (var d = earliest; d <= today; d = d.addDays(1)) {
      final log = logsByDate[d];
      if (isDayCompleted(habit, log)) {
        running++;
        if (running > best) best = running;
      } else if (d < today || isDayRelapse(habit, log)) {
        running = 0;
      }
    }

    // Current streak: include today if done; otherwise check up to yesterday
    // unless today has an explicit relapse.
    var current = 0;
    if (isDayRelapse(habit, logsByDate[today])) {
      current = 0;
    } else {
      var cursor = isDayCompleted(habit, logsByDate[today])
          ? today
          : today.subtractDays(1);
      while (cursor >= earliest && isDayCompleted(habit, logsByDate[cursor])) {
        current++;
        cursor = cursor.subtractDays(1);
      }
    }
    return (current: current, best: best);
  }

  static ({int current, int best}) _computeWeekdayStreaks({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate anchor,
    required LocalDate today,
  }) {
    final mask = habit.weekdaysMask ?? 0;
    if (mask == 0) return (current: 0, best: 0);

    bool isScheduled(LocalDate d) => (mask & (1 << (d.weekday - 1))) != 0;
    final earliest = _earliestDate(anchor, logsByDate.keys);

    var best = 0;
    var running = 0;
    for (var d = earliest; d <= today; d = d.addDays(1)) {
      if (!isScheduled(d)) continue;
      if (isDayCompleted(habit, logsByDate[d])) {
        running++;
        if (running > best) best = running;
      } else if (d < today) {
        running = 0;
      }
    }

    var current = 0;
    var cursor = today;
    if (isScheduled(today) && !isDayCompleted(habit, logsByDate[today])) {
      cursor = today.subtractDays(1);
    }
    while (cursor >= earliest) {
      if (isScheduled(cursor)) {
        if (isDayCompleted(habit, logsByDate[cursor])) {
          current++;
        } else {
          break;
        }
      }
      cursor = cursor.subtractDays(1);
    }
    return (current: current, best: best);
  }

  static ({int current, int best}) _computeIntervalStreaks({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate anchor,
    required LocalDate today,
  }) {
    final interval = math.max(2, habit.intervalDays ?? 2);
    final completedDates = <LocalDate>[
      for (final entry in logsByDate.entries)
        if (entry.key <= today && isDayCompleted(habit, entry.value)) entry.key,
    ]..sort();

    if (completedDates.isEmpty) return (current: 0, best: 0);

    var best = 1;
    var running = 1;
    for (var i = 1; i < completedDates.length; i++) {
      final gap = completedDates[i].differenceInDays(completedDates[i - 1]);
      if (gap <= interval) {
        running++;
        if (running > best) best = running;
      } else {
        running = 1;
      }
    }

    final last = completedDates.last;
    if (today.differenceInDays(last) > interval) {
      return (current: 0, best: best);
    }

    var current = 1;
    for (var i = completedDates.length - 2; i >= 0; i--) {
      final gap = completedDates[i + 1].differenceInDays(completedDates[i]);
      if (gap <= interval) {
        current++;
      } else {
        break;
      }
    }
    return (current: current, best: best);
  }

  static ({int current, int best}) _computeWeeklyStreaks({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate anchor,
    required LocalDate today,
    required int targetPerWeek,
    required bool currentWeekFailed,
  }) {
    final firstWeek = _earliestDate(anchor, logsByDate.keys).startOfWeek;
    final currentWeek = today.startOfWeek;

    int countWeek(LocalDate weekStart) {
      var done = 0;
      for (final d in weekStart.weekDays) {
        if (isDayCompleted(habit, logsByDate[d])) done++;
      }
      return done;
    }

    var best = 0;
    var running = 0;
    for (var w = firstWeek; w <= currentWeek; w = w.addWeeks(1)) {
      if (countWeek(w) >= targetPerWeek) {
        running++;
        if (running > best) best = running;
      } else if (w < currentWeek || currentWeekFailed) {
        running = 0;
      }
    }

    if (currentWeekFailed) {
      return (current: 0, best: best);
    }

    var current = 0;
    var cursor = countWeek(currentWeek) >= targetPerWeek
        ? currentWeek
        : currentWeek.addWeeks(-1);
    while (cursor >= firstWeek && countWeek(cursor) >= targetPerWeek) {
      current++;
      cursor = cursor.addWeeks(-1);
    }
    return (current: current, best: best);
  }

  static ({int current, int best}) _computeAntiWeeklyStreaks({
    required Habit habit,
    required Map<LocalDate, HabitLog> logsByDate,
    required LocalDate anchor,
    required LocalDate today,
    required int allowedPerWeek,
  }) {
    final firstWeek = _earliestDate(anchor, logsByDate.keys).startOfWeek;
    final currentWeek = today.startOfWeek;

    int relapsesInWeek(LocalDate weekStart) {
      var relapses = 0;
      for (final d in weekStart.weekDays) {
        if (isDayRelapse(habit, logsByDate[d])) relapses++;
      }
      return relapses;
    }

    bool hasAnyLogInWeek(LocalDate weekStart) {
      for (final d in weekStart.weekDays) {
        final log = logsByDate[d];
        if (log != null && log.deletedAt == null) return true;
      }
      return false;
    }

    var best = 0;
    var running = 0;
    for (var w = firstWeek; w <= currentWeek; w = w.addWeeks(1)) {
      final relapses = relapsesInWeek(w);
      final weekOk = relapses <= allowedPerWeek;
      if (w < currentWeek) {
        if (weekOk) {
          running++;
          if (running > best) best = running;
        } else {
          running = 0;
        }
      } else {
        if (!weekOk) {
          running = 0;
        } else if (hasAnyLogInWeek(w)) {
          running++;
          if (running > best) best = running;
        }
      }
    }

    if (relapsesInWeek(currentWeek) > allowedPerWeek) {
      return (current: 0, best: best);
    }

    var current = 0;
    var cursor = hasAnyLogInWeek(currentWeek)
        ? currentWeek
        : currentWeek.addWeeks(-1);
    while (cursor >= firstWeek && relapsesInWeek(cursor) <= allowedPerWeek) {
      current++;
      cursor = cursor.addWeeks(-1);
    }
    return (current: current, best: best);
  }

  static LocalDate _earliestDate(
    LocalDate anchor,
    Iterable<LocalDate> logDates,
  ) {
    var earliest = anchor;
    for (final d in logDates) {
      if (d < earliest) earliest = d;
    }
    return earliest;
  }

  /// Expected number of executions per 7-day week for frequency sorting.
  static double weeklyFrequencyScore(Habit habit) {
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.anti) {
      if ((habit.targetPerWeek ?? 0) > 0) {
        return habit.targetPerWeek!.clamp(1, 6).toDouble();
      }
      return 7.0;
    }
    final schedule = HabitScheduleType.fromValue(habit.scheduleType);
    switch (schedule) {
      case HabitScheduleType.daily:
        return 7.0;
      case HabitScheduleType.specificWeekdays:
        final mask = (habit.weekdaysMask ?? 0) & 0x7F;
        if (mask == 0) return 3.0;
        var count = 0;
        for (var i = 0; i < 7; i++) {
          if ((mask & (1 << i)) != 0) count++;
        }
        return count.toDouble();
      case HabitScheduleType.everyNDays:
        final interval = math.max(2, habit.intervalDays ?? 2);
        return 7.0 / interval;
      case HabitScheduleType.timesPerWeek:
        return (habit.targetPerWeek ?? 3).clamp(1, 6).toDouble();
    }
  }

  static int _scheduleSortTier(Habit habit) {
    final type = HabitType.fromValue(habit.habitType);
    if (type == HabitType.anti) {
      return (habit.targetPerWeek ?? 0) > 0 ? 3 : 0;
    }
    return switch (HabitScheduleType.fromValue(habit.scheduleType)) {
      HabitScheduleType.daily => 0,
      HabitScheduleType.specificWeekdays => 1,
      HabitScheduleType.everyNDays => 2,
      HabitScheduleType.timesPerWeek => 3,
    };
  }

  /// Sorts habits from highest frequency (daily) to lowest (e.g. 1x/week).
  static int compareByFrequency(Habit a, Habit b) {
    final scoreCmp = weeklyFrequencyScore(b).compareTo(weeklyFrequencyScore(a));
    if (scoreCmp != 0) return scoreCmp;
    final tierCmp = _scheduleSortTier(a).compareTo(_scheduleSortTier(b));
    if (tierCmp != 0) return tierCmp;
    return a.sortOrder.compareTo(b.sortOrder);
  }

  /// Groups habits within a time-of-day section by medication-first, then Life Area.
  static int compareWithArea(
    Habit a,
    Habit b,
    Map<String, Area> areaById,
  ) {
    final aIsMed = HabitType.fromValue(a.habitType) == HabitType.medication;
    final bIsMed = HabitType.fromValue(b.habitType) == HabitType.medication;
    if (aIsMed != bIsMed) {
      return aIsMed ? -1 : 1;
    }
    final areaA = a.areaId != null ? areaById[a.areaId] : null;
    final areaB = b.areaId != null ? areaById[b.areaId] : null;
    if ((areaA != null) != (areaB != null)) {
      return areaA != null ? -1 : 1;
    }
    if (areaA != null && areaB != null && areaA.id != areaB.id) {
      final nameCmp = areaA.name.compareTo(areaB.name);
      if (nameCmp != 0) return nameCmp;
      return areaA.id.compareTo(areaB.id);
    }
    return compareByFrequency(a, b);
  }
}
