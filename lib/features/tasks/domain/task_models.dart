import 'dart:convert';

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';

/// Task workflow statuses (PLAN.md §4.2).
enum TaskStatus {
  todo('todo', 'Сделать'),
  inProgress('in_progress', 'В работе'),
  done('done', 'Готово'),
  cancelled('cancelled', 'Отменено');

  final String value;
  final String label;

  const TaskStatus(this.value, this.label);

  bool get isClosed => this == done || this == cancelled;

  static TaskStatus fromValue(String? raw) {
    if (raw == 'backlog') return TaskStatus.todo;
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return TaskStatus.todo;
  }
}

enum RecurrenceMode {
  calendar('calendar', 'По календарю'),
  afterCompletion('after_completion', 'После выполнения');

  final String value;
  final String label;

  const RecurrenceMode(this.value, this.label);

  static RecurrenceMode fromValue(String? raw) {
    for (final m in values) {
      if (m.value == raw) return m;
    }
    return RecurrenceMode.calendar;
  }
}

enum RecurrenceUnit {
  daily('daily', 'День'),
  weekly('weekly', 'Неделя'),
  monthly('monthly', 'Месяц'),
  yearly('yearly', 'Год');

  final String value;
  final String label;

  const RecurrenceUnit(this.value, this.label);

  static RecurrenceUnit fromValue(String? raw) {
    for (final u in values) {
      if (u.value == raw) return u;
    }
    return RecurrenceUnit.daily;
  }
}

enum RecurrenceDateAnchor {
  fixed('fixed', 'Фиксированная дата'),
  relative('relative', 'Относительно');

  final String value;
  final String label;

  const RecurrenceDateAnchor(this.value, this.label);

  static RecurrenceDateAnchor fromValue(String? raw) {
    for (final a in values) {
      if (a.value == raw) return a;
    }
    return RecurrenceDateAnchor.fixed;
  }
}

/// JSON-serialized recurrence rule stored in `tasks.recurrence_json`.
class RecurrenceRule {
  final RecurrenceMode mode;
  final RecurrenceUnit unit;
  final int interval;

  /// ISO weekdays `1..7` (Monday=1..Sunday=7) for weekly calendar rules.
  final List<int> weekdays;

  /// `1..31` or `-1` for last day of month (scheduled date).
  final int? dayOfMonth;

  /// `1..31` or `-1` for last day of month (deadline date).
  final int? deadlineDayOfMonth;

  /// Month offset from scheduled date to deadline (e.g. `1` for 30th -> 1st).
  final int? deadlineMonthOffset;

  /// Whether monthly dates snap to fixed calendar days or shift relatively.
  final RecurrenceDateAnchor dateAnchor;

  /// Optional inclusive end date for finite recurring series.
  final LocalDate? until;

  /// Optional remaining occurrence count (including the current occurrence).
  final int? count;

  const RecurrenceRule({
    required this.mode,
    required this.unit,
    this.interval = 1,
    this.weekdays = const <int>[],
    this.dayOfMonth,
    this.deadlineDayOfMonth,
    this.deadlineMonthOffset,
    this.dateAnchor = RecurrenceDateAnchor.fixed,
    this.until,
    this.count,
  });

  RecurrenceRule copyWith({
    RecurrenceMode? mode,
    RecurrenceUnit? unit,
    int? interval,
    List<int>? weekdays,
    int? dayOfMonth,
    int? deadlineDayOfMonth,
    int? deadlineMonthOffset,
    RecurrenceDateAnchor? dateAnchor,
    LocalDate? until,
    bool clearUntil = false,
    int? count,
    bool clearCount = false,
  }) {
    return RecurrenceRule(
      mode: mode ?? this.mode,
      unit: unit ?? this.unit,
      interval: interval ?? this.interval,
      weekdays: weekdays ?? this.weekdays,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      deadlineDayOfMonth: deadlineDayOfMonth ?? this.deadlineDayOfMonth,
      deadlineMonthOffset: deadlineMonthOffset ?? this.deadlineMonthOffset,
      dateAnchor: dateAnchor ?? this.dateAnchor,
      until: clearUntil ? null : (until ?? this.until),
      count: clearCount ? null : (count ?? this.count),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'mode': mode.value,
        'unit': unit.value,
        'interval': interval,
        if (weekdays.isNotEmpty) 'weekdays': weekdays,
        if (dayOfMonth != null) 'dayOfMonth': dayOfMonth,
        if (deadlineDayOfMonth != null)
          'deadlineDayOfMonth': deadlineDayOfMonth,
        if (deadlineMonthOffset != null)
          'deadlineMonthOffset': deadlineMonthOffset,
        if (dateAnchor != RecurrenceDateAnchor.fixed)
          'dateAnchor': dateAnchor.value,
        if (until != null) 'until': until!.toIsoString(),
        if (count != null) 'count': count,
      };

  String toJsonString() => jsonEncode(toJson());

  static RecurrenceRule? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final intervalRaw = decoded['interval'];
      final interval =
          intervalRaw is num && intervalRaw >= 1 ? intervalRaw.toInt() : 1;
      final weekdaysRaw = decoded['weekdays'];
      final weekdays = <int>[
        if (weekdaysRaw is List)
          for (final item in weekdaysRaw)
            if (item is num && item >= 1 && item <= 7) item.toInt(),
      ]..sort();
      final domRaw = decoded['dayOfMonth'];
      final dayOfMonth = domRaw is num ? domRaw.toInt() : null;
      final deadDomRaw = decoded['deadlineDayOfMonth'];
      final deadlineDayOfMonth = deadDomRaw is num ? deadDomRaw.toInt() : null;
      final deadOffsetRaw = decoded['deadlineMonthOffset'];
      final deadlineMonthOffset =
          deadOffsetRaw is num ? deadOffsetRaw.toInt() : null;
      final untilRaw = decoded['until'];
      final until = untilRaw is String ? LocalDate.tryParse(untilRaw) : null;
      final countRaw = decoded['count'];
      final count =
          countRaw is num && countRaw.toInt() >= 0 ? countRaw.toInt() : null;

      return RecurrenceRule(
        mode: RecurrenceMode.fromValue(decoded['mode'] as String?),
        unit: RecurrenceUnit.fromValue(decoded['unit'] as String?),
        interval: interval,
        weekdays: weekdays,
        dayOfMonth: dayOfMonth,
        deadlineDayOfMonth: deadlineDayOfMonth,
        deadlineMonthOffset: deadlineMonthOffset,
        dateAnchor: RecurrenceDateAnchor.fromValue(
          decoded['dateAnchor'] as String?,
        ),
        until: until,
        count: count,
      );
    } on FormatException {
      return null;
    }
  }

  String formatRussian() {
    final prefix = mode == RecurrenceMode.afterCompletion
        ? 'После завершения · каждые '
        : 'Каждые ';
    if (interval == 1) {
      final base = switch (unit) {
        RecurrenceUnit.daily => 'Каждый день',
        RecurrenceUnit.weekly => weekdays.isEmpty
            ? 'Каждую неделю'
            : 'Еженедельно (${weekdays.map((d) => LocalDate.shortWeekdayNames[d - 1]).join(', ')})',
        RecurrenceUnit.monthly => dayOfMonth == -1 || deadlineDayOfMonth == -1
            ? 'Последний день месяца'
            : (dayOfMonth == 1 || deadlineDayOfMonth == 1)
                ? '1-й день месяца'
                : dateAnchor == RecurrenceDateAnchor.relative
                    ? 'Каждый месяц (относит.)'
                    : 'Каждый месяц (фикс.)',
        RecurrenceUnit.yearly => 'Каждый год',
      };
      return mode == RecurrenceMode.afterCompletion
          ? '$base (после выполнения)'
          : base;
    }

    final unitWord = switch (unit) {
      RecurrenceUnit.daily => 'дн.',
      RecurrenceUnit.weekly => 'нед.',
      RecurrenceUnit.monthly => 'мес.',
      RecurrenceUnit.yearly => 'г.',
    };
    if (unit == RecurrenceUnit.weekly && weekdays.isNotEmpty) {
      final days =
          weekdays.map((d) => LocalDate.shortWeekdayNames[d - 1]).join(', ');
      return '$prefix$interval $unitWord ($days)';
    }
    return '$prefix$interval $unitWord';
  }
}

/// Auto-urgency and effective urgency rules (PLAN.md §5.1.3).
abstract final class TaskUrgencyHelper {
  /// Deadline color is meaningful only for an open task close to its due date.
  static bool isDeadlineNear(
    Task task,
    LocalDate today, {
    int thresholdDays = 2,
  }) {
    if (TaskStatus.fromValue(task.status).isClosed) return false;
    final deadline = LocalDate.tryParse(task.deadline);
    if (deadline == null) return false;
    final daysUntil = deadline.differenceInDays(today);
    return daysUntil >= 0 && daysUntil <= thresholdDays;
  }

  static bool isAutoUrgent(
    Task task,
    LocalDate today, {
    int thresholdDays = 2,
  }) {
    if (task.isEvent) return false;
    final status = TaskStatus.fromValue(task.status);
    if (status.isClosed || task.suppressAutoUrgent) return false;
    final deadline = LocalDate.tryParse(task.deadline);
    if (deadline == null) return false;
    return deadline.differenceInDays(today) <= thresholdDays;
  }

  static bool isEffectiveUrgent(
    Task task,
    LocalDate today, {
    int thresholdDays = 2,
  }) {
    return task.isUrgent ||
        isAutoUrgent(task, today, thresholdDays: thresholdDays);
  }
}

/// Next-occurrence calculator for recurring tasks (PLAN.md §5.1.4).
abstract final class RecurrenceCalculator {
  static ({LocalDate? nextScheduled, LocalDate? nextDeadline}) computeNext({
    required RecurrenceRule rule,
    required LocalDate? currentScheduled,
    required LocalDate? currentDeadline,
    required LocalDate completionDate,
  }) {
    if (rule.mode == RecurrenceMode.afterCompletion) {
      final nextSched = _advanceDate(completionDate, rule);
      LocalDate? nextDead;
      if (currentDeadline != null) {
        if (currentScheduled != null) {
          final delta = currentDeadline.differenceInDays(currentScheduled);
          nextDead = nextSched.addDays(delta);
        } else {
          nextDead = _advanceDate(completionDate, rule);
          return (nextScheduled: null, nextDeadline: nextDead);
        }
      }
      return (nextScheduled: nextSched, nextDeadline: nextDead);
    }

    // Calendar mode
    if (currentScheduled == null && currentDeadline == null) {
      return (
        nextScheduled: _advanceDate(completionDate, rule),
        nextDeadline: null,
      );
    }

    final LocalDate? nextScheduled = currentScheduled == null
        ? null
        : _advanceDate(
            currentScheduled,
            rule,
            explicitDayOfMonth: rule.dayOfMonth ??
                (rule.unit == RecurrenceUnit.monthly &&
                        rule.dateAnchor == RecurrenceDateAnchor.fixed
                    ? currentScheduled.day
                    : null),
          );

    LocalDate? nextDeadline;
    if (currentDeadline != null) {
      if (rule.unit == RecurrenceUnit.monthly &&
          rule.dateAnchor == RecurrenceDateAnchor.fixed) {
        if (currentScheduled != null && nextScheduled != null) {
          final monthOffset = rule.deadlineMonthOffset ??
              ((currentDeadline.year - currentScheduled.year) * 12 +
                  (currentDeadline.month - currentScheduled.month));
          final deadDom = rule.deadlineDayOfMonth ?? currentDeadline.day;
          final targetMonth = nextScheduled.startOfMonth.addMonths(monthOffset);
          final resolvedDay = deadDom == -1
              ? targetMonth.daysInMonth
              : deadDom.clamp(1, targetMonth.daysInMonth);
          nextDeadline = LocalDate(
            targetMonth.year,
            targetMonth.month,
            resolvedDay,
          );
        } else {
          nextDeadline = _advanceDate(
            currentDeadline,
            rule,
            explicitDayOfMonth: rule.deadlineDayOfMonth ??
                rule.dayOfMonth ??
                currentDeadline.day,
          );
        }
      } else if (currentScheduled != null && nextScheduled != null) {
        final delta = currentDeadline.differenceInDays(currentScheduled);
        nextDeadline = nextScheduled.addDays(delta);
      } else {
        nextDeadline = _advanceDate(currentDeadline, rule);
      }
    }

    return (nextScheduled: nextScheduled, nextDeadline: nextDeadline);
  }

  static LocalDate _advanceDate(
    LocalDate base,
    RecurrenceRule rule, {
    int? explicitDayOfMonth,
  }) {
    final n = rule.interval < 1 ? 1 : rule.interval;
    switch (rule.unit) {
      case RecurrenceUnit.daily:
        return base.addDays(n);
      case RecurrenceUnit.weekly:
        if (rule.mode == RecurrenceMode.calendar && rule.weekdays.isNotEmpty) {
          final sorted = rule.weekdays.toSet().toList()..sort();
          for (final wd in sorted) {
            if (wd > base.weekday) {
              return base.addDays(wd - base.weekday);
            }
          }
          final firstNext = sorted.first;
          final nextWeekStart = base.startOfWeek.addWeeks(n);
          return nextWeekStart.addDays(firstNext - DateTime.monday);
        }
        return base.addWeeks(n);
      case RecurrenceUnit.monthly:
        final moved = base.startOfMonth.addMonths(n);
        final dom = explicitDayOfMonth ?? rule.dayOfMonth ?? base.day;
        if (dom == -1) return moved.endOfMonth;
        final clamped = dom.clamp(1, moved.daysInMonth);
        return LocalDate(moved.year, moved.month, clamped);
      case RecurrenceUnit.yearly:
        return base.addYears(n);
    }
  }
}

/// Canonical task view predicates (PLAN.md §5.1.1 & §5.1.2).
abstract final class TaskViewPredicates {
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

  /// Returns `true` when an event's [date] (and optional [scheduledTime]) has passed.
  static bool isEventDateTimeExpired({
    required LocalDate date,
    String? scheduledTime,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final currentDay = LocalDate.fromDateTime(current);
    if (date < currentDay) return true;
    if (date > currentDay) return false;

    final parsedTime = parseTime(scheduledTime);
    if (parsedTime == null) return false;
    final eventAt = DateTime(
      date.year,
      date.month,
      date.day,
      parsedTime.hour,
      parsedTime.minute,
    );
    return !eventAt.isAfter(current);
  }

  /// Returns `true` when an event's date (and optional [scheduledTime]) has passed.
  static bool isEventExpired(Task task, {DateTime? now}) {
    if (!task.isEvent || task.deletedAt != null) return false;
    final date = LocalDate.tryParse(task.scheduledDate) ??
        LocalDate.tryParse(task.deadline);
    if (date == null) return false;

    return isEventDateTimeExpired(
      date: date,
      scheduledTime: task.scheduledTime,
      now: now,
    );
  }

  static bool isInbox(Task task) {
    final status = TaskStatus.fromValue(task.status);
    return task.deletedAt == null &&
        !task.isEvent &&
        task.projectId == null &&
        task.scheduledDate == null &&
        task.deadline == null &&
        !status.isClosed;
  }

  static bool isOverdue(Task task, LocalDate today, {DateTime? now}) {
    if (task.isEvent) return false;
    final status = TaskStatus.fromValue(task.status);
    if (task.deletedAt != null || status.isClosed) return false;
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    if ((scheduled != null && scheduled < today) ||
        (deadline != null && deadline < today)) {
      return true;
    }

    // Check intraday time expiration on [today] when scheduledTime is specified
    // and either deadline == today, or no future deadline exists and scheduled == today.
    final parsedTime = parseTime(task.scheduledTime);
    if (parsedTime != null) {
      final todayDueDate = deadline == today
          ? deadline
          : (deadline == null && scheduled == today ? scheduled : null);
      if (todayDueDate != null) {
        final current = now ?? DateTime.now();
        if (now != null || LocalDate.fromDateTime(current) == today) {
          final dueAt = DateTime(
            todayDueDate.year,
            todayDueDate.month,
            todayDueDate.day,
            parsedTime.hour,
            parsedTime.minute,
          );
          if (!dueAt.isAfter(current)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  static bool isDueToday(Task task, LocalDate today, {DateTime? now}) {
    if (task.deletedAt != null) return false;
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    if (task.isEvent) {
      if (isEventExpired(task, now: now)) return false;
      return scheduled == today || deadline == today;
    }
    final status = TaskStatus.fromValue(task.status);
    if (status.isClosed) return false;
    if (isOverdue(task, today, now: now)) return false;
    return scheduled == today || deadline == today;
  }

  static bool isUpcoming(Task task, LocalDate today, {DateTime? now}) {
    if (task.deletedAt != null) return false;
    if (task.isEvent) {
      if (isEventExpired(task, now: now)) return false;
    } else if (TaskStatus.fromValue(task.status).isClosed) {
      return false;
    }
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    return (scheduled != null && scheduled >= today) ||
        (deadline != null && deadline >= today);
  }
}

/// Outcome of resolving an active event whose date/time has passed.
class PassedEventResolution {
  /// True when the event should be marked `done` instead of rescheduled.
  final bool shouldComplete;
  final LocalDate? nextScheduledDate;
  final LocalDate? nextDeadline;
  final String? nextRecurrenceJson;

  const PassedEventResolution.complete()
      : shouldComplete = true,
        nextScheduledDate = null,
        nextDeadline = null,
        nextRecurrenceJson = null;

  const PassedEventResolution.advance({
    required this.nextScheduledDate,
    required this.nextDeadline,
    required this.nextRecurrenceJson,
  }) : shouldComplete = false;
}

/// Resolves passed events for auto-completion and immediate recurring rollover.
abstract final class EventRolloverHelper {
  static const int defaultMaxIterations = 5000;

  /// Returns a [PassedEventResolution] when [task] is an active, open event
  /// whose date/time has passed as of [now], or `null` if it should not change.
  static PassedEventResolution? resolve(
    Task task, {
    DateTime? now,
    int maxIterations = defaultMaxIterations,
  }) {
    if (!task.isEvent || task.deletedAt != null) return null;
    if (TaskStatus.fromValue(task.status).isClosed) return null;

    final current = now ?? DateTime.now();
    if (!TaskViewPredicates.isEventExpired(task, now: current)) return null;

    final rule = RecurrenceRule.tryParse(task.recurrenceJson);
    if (rule == null) {
      return const PassedEventResolution.complete();
    }

    if (rule.count != null && rule.count! <= 1) {
      return const PassedEventResolution.complete();
    }

    final currentDay = LocalDate.fromDateTime(current);
    var sched = LocalDate.tryParse(task.scheduledDate);
    var dead = LocalDate.tryParse(task.deadline);
    var remainingCount = rule.count;

    // Anchor fixed monthly rules to the initial day-of-month so stepping
    // across shorter months (e.g. Jan 31 -> Feb 28 -> Mar 31) never drifts.
    final effectiveRule = (rule.unit == RecurrenceUnit.monthly &&
            rule.dateAnchor == RecurrenceDateAnchor.fixed &&
            rule.dayOfMonth == null &&
            sched != null)
        ? rule.copyWith(dayOfMonth: sched.day)
        : rule;

    for (var step = 0; step < maxIterations; step++) {
      if (remainingCount != null && remainingCount <= 1) {
        return const PassedEventResolution.complete();
      }

      final next = RecurrenceCalculator.computeNext(
        rule: effectiveRule,
        currentScheduled: sched,
        currentDeadline: dead,
        completionDate: currentDay,
      );

      final prevAnchor = sched ?? dead;
      final nextAnchor = next.nextScheduled ?? next.nextDeadline;
      if (nextAnchor == null ||
          (prevAnchor != null && nextAnchor <= prevAnchor)) {
        return const PassedEventResolution.complete();
      }

      if (rule.until != null && nextAnchor > rule.until!) {
        return const PassedEventResolution.complete();
      }

      sched = next.nextScheduled;
      dead = next.nextDeadline;
      if (remainingCount != null) {
        remainingCount = remainingCount - 1;
      }

      if (!TaskViewPredicates.isEventDateTimeExpired(
        date: nextAnchor,
        scheduledTime: task.scheduledTime,
        now: current,
      )) {
        final nextRecurrenceJson = rule.count != null
            ? rule.copyWith(count: remainingCount).toJsonString()
            : task.recurrenceJson;
        return PassedEventResolution.advance(
          nextScheduledDate: sched,
          nextDeadline: dead,
          nextRecurrenceJson: nextRecurrenceJson,
        );
      }
    }

    // Safety cap reached on an extremely overdue series: persist forward progress.
    final nextRecurrenceJson = rule.count != null
        ? rule.copyWith(count: remainingCount).toJsonString()
        : task.recurrenceJson;
    return PassedEventResolution.advance(
      nextScheduledDate: sched,
      nextDeadline: dead,
      nextRecurrenceJson: nextRecurrenceJson,
    );
  }
}

/// Shared nearest-date task sorting used inside project/area sections, Kanban,
/// and Table views.
abstract final class TaskDateSorter {
  /// Returns the earliest of `scheduledDate` and `deadline`, or `null`.
  static LocalDate? nearestDate(Task task) {
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    if (scheduled != null && deadline != null) {
      return scheduled.compareTo(deadline) <= 0 ? scheduled : deadline;
    }
    return scheduled ?? deadline;
  }

  /// Compares two tasks by nearest date (earliest first), placing undated tasks
  /// after dated ones, breaking ties by `sortOrder` and then `id`.
  static int compareByNearestDate(Task a, Task b) {
    final aDate = nearestDate(a);
    final bDate = nearestDate(b);
    if (aDate != null && bDate != null) {
      final dateCmp = aDate.compareTo(bDate);
      if (dateCmp != 0) return dateCmp;
    } else if (aDate != null) {
      return -1;
    } else if (bDate != null) {
      return 1;
    }
    final orderCmp = a.sortOrder.compareTo(b.sortOrder);
    return orderCmp != 0 ? orderCmp : a.id.compareTo(b.id);
  }
}

/// Helpers for virtual nested-project sections and persisted custom sections
/// inside an Area (reusing the existing `Sections` table without schema changes).
abstract final class AreaSectionHelper {
  static const String _areaScopePrefix = 'area:';
  static const String _projectSectionPrefix = 'project:';

  /// Storage key stored in `Sections.projectId` for custom sections belonging to [areaId].
  static String scopeKeyForArea(String areaId) => '$_areaScopePrefix$areaId';

  /// Returns true when [sectionProjectId] stores a custom area section.
  static bool isAreaScopeKey(String sectionProjectId) =>
      sectionProjectId.startsWith(_areaScopePrefix);

  /// Virtual section ID representing a nested [projectId] inside an area.
  static String projectSectionId(String projectId) =>
      '$_projectSectionPrefix$projectId';

  /// Returns true when [sectionId] is a virtual nested-project section ID.
  static bool isProjectSectionId(String sectionId) =>
      sectionId.startsWith(_projectSectionPrefix);

  /// Extracts the nested project ID from a virtual project section ID, or `null`.
  static String? projectIdFromSectionId(String sectionId) {
    if (!isProjectSectionId(sectionId)) return null;
    final id = sectionId.substring(_projectSectionPrefix.length);
    return id.isEmpty ? null : id;
  }

  /// Resolves the effective section ID of [task] inside an area.
  ///
  /// Nested projects take precedence over custom area sections. Returns `null`
  /// for direct area tasks with neither a nested project nor a valid custom section.
  static String? resolveTaskSectionId(
    Task task, {
    required Set<String> validProjectIds,
    required Set<String> validCustomSectionIds,
  }) {
    if (task.projectId != null && validProjectIds.contains(task.projectId)) {
      return projectSectionId(task.projectId!);
    }
    if (task.sectionId != null &&
        validCustomSectionIds.contains(task.sectionId)) {
      return task.sectionId;
    }
    return null;
  }
}

/// Helper for multi-offset task reminders stored as JSON lists of minutes before anchor time.
abstract final class TaskReminderHelper {
  static const List<int> presets = <int>[
    0,
    15,
    30,
    60,
    1440,
    2880,
    4320,
    10080,
  ];

  /// Parses JSON list of reminder offsets (in minutes).
  /// Returns `null` when [raw] is `null` (inherit global default), or sorted unique list.
  static List<int>? parseOffsets(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! List) return null;
      final set = <int>{};
      for (final item in decoded) {
        if (item is num && item >= 0 && item <= 525600) {
          set.add(item.toInt());
        }
      }
      final list = set.toList()..sort();
      return list;
    } on FormatException {
      return null;
    }
  }

  static List<int> parseDefaultOffsets(String? raw) {
    return parseOffsets(raw) ?? const <int>[0];
  }

  static String encodeOffsets(Iterable<int> offsets) {
    final sorted = offsets.where((m) => m >= 0 && m <= 525600).toSet().toList()
      ..sort();
    return jsonEncode(sorted);
  }

  static String formatOffsetLabel(int minutes) {
    if (minutes == 0) return 'В момент';
    if (minutes < 60) return 'За $minutes мин';
    if (minutes == 1440) return 'За 1 дн.';
    if (minutes % 1440 == 0) return 'За ${minutes ~/ 1440} дн.';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) return 'За $hours ч';
    return 'За $hours ч $rem м';
  }

  static String formatSummary(List<int> offsets) {
    if (offsets.isEmpty) return 'Выкл';
    return offsets.map(formatOffsetLabel).join(', ');
  }
}

/// Helper for per-project visible workflow statuses (`projects.visible_statuses_json`).
abstract final class ProjectStatusConfigHelper {
  static const List<TaskStatus> defaultVisibleStatuses = <TaskStatus>[
    TaskStatus.todo,
    TaskStatus.inProgress,
    TaskStatus.done,
  ];

  static List<TaskStatus> parseVisibleStatuses(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return List<TaskStatus>.from(defaultVisibleStatuses);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return List<TaskStatus>.from(defaultVisibleStatuses);
      }
      final allowed = <TaskStatus>{};
      for (final item in decoded) {
        if (item is String) {
          for (final st in TaskStatus.values) {
            if (st.value == item) allowed.add(st);
          }
        }
      }
      if (allowed.isEmpty) {
        return List<TaskStatus>.from(defaultVisibleStatuses);
      }
      return <TaskStatus>[
        for (final st in TaskStatus.values)
          if (allowed.contains(st)) st,
      ];
    } on FormatException {
      return List<TaskStatus>.from(defaultVisibleStatuses);
    }
  }

  static String encodeVisibleStatuses(Iterable<TaskStatus> statuses) {
    final set = statuses.toSet();
    final ordered = <String>[
      for (final st in TaskStatus.values)
        if (set.contains(st)) st.value,
    ];
    return jsonEncode(ordered);
  }
}
