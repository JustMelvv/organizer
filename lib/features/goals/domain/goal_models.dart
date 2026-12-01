import '../../../core/date/local_date.dart';

/// Planning horizons / timeframe presets for goals.
enum GoalHorizon {
  month('month', 'Месяц'),
  quarter('quarter', 'Квартал'),
  year('year', 'Год'),
  custom('custom', 'Свой срок'),
  indefinite('indefinite', 'Без срока');

  final String value;
  final String label;

  const GoalHorizon(this.value, this.label);

  static GoalHorizon fromValue(String? raw) {
    for (final h in values) {
      if (h.value == raw) return h;
    }
    return GoalHorizon.quarter;
  }
}

/// Pace status relative to the goal's start-to-end timeline.
enum GoalPaceStatus {
  ahead('С опережением'),
  onTrack('В графике'),
  behind('Отстаёт'),
  overdue('Просрочена'),
  notStarted('Не началась'),
  none('');

  final String label;

  const GoalPaceStatus(this.label);
}

/// Lifecycle statuses for goals.
enum GoalStatus {
  active('active', 'В работе'),
  achieved('achieved', 'Достигнута'),
  paused('paused', 'На паузе'),
  dropped('dropped', 'Отменена');

  final String value;
  final String label;

  const GoalStatus(this.value, this.label);

  bool get isClosed => this == achieved || this == dropped;

  static GoalStatus fromValue(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return GoalStatus.active;
  }
}

/// How goal progress is calculated.
enum GoalProgressMode {
  auto('auto', 'Авто (по связям)'),
  manual('manual', 'Вручную');

  final String value;
  final String label;

  const GoalProgressMode(this.value, this.label);

  static GoalProgressMode fromValue(String? raw) {
    for (final m in values) {
      if (m.value == raw) return m;
    }
    return GoalProgressMode.auto;
  }
}

/// Structured review cadence.
enum ReviewType {
  weekly('weekly', 'Недельный обзор'),
  monthly('monthly', 'Месячный обзор');

  final String value;
  final String label;

  const ReviewType(this.value, this.label);

  static ReviewType fromValue(String? raw) {
    for (final t in values) {
      if (t.value == raw) return t;
    }
    return ReviewType.weekly;
  }
}

/// Review completion status.
enum ReviewStatus {
  draft('draft', 'Черновик'),
  completed('completed', 'Завершён');

  final String value;
  final String label;

  const ReviewStatus(this.value, this.label);

  static ReviewStatus fromValue(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return ReviewStatus.draft;
  }
}

/// Canonical `entity_links` types & relations for Life OS.
abstract final class EntityLinkType {
  static const String goal = 'goal';
  static const String project = 'project';
  static const String task = 'task';
  static const String habit = 'habit';
}

abstract final class EntityLinkRelation {
  static const String goalToProject = 'goal_project';
  static const String goalToTask = 'goal_task';
  static const String goalToHabit = 'goal_habit';
}

/// Period key helpers for quarters, ISO weeks, and calendar months.
abstract final class GoalPeriodHelper {
  static String currentQuarterKey([LocalDate? date]) {
    final d = date ?? LocalDate.today();
    final q = ((d.month - 1) ~/ 3) + 1;
    return '${d.year}-Q$q';
  }

  static String currentYearKey([LocalDate? date]) {
    final d = date ?? LocalDate.today();
    return '${d.year}';
  }

  static String isoWeekKey(LocalDate date) {
    final week = date.isoWeekNumber.toString().padLeft(2, '0');
    return '${date.isoWeekYear}-W$week';
  }

  static String monthKey(LocalDate date) {
    final month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month';
  }

  static ({LocalDate start, LocalDate end, String periodKey}) reviewBounds(
    ReviewType type,
    LocalDate anchor,
  ) {
    switch (type) {
      case ReviewType.weekly:
        final start = anchor.startOfWeek;
        return (
          start: start,
          end: anchor.endOfWeek,
          periodKey: isoWeekKey(anchor),
        );
      case ReviewType.monthly:
        return (
          start: anchor.startOfMonth,
          end: anchor.endOfMonth,
          periodKey: monthKey(anchor),
        );
    }
  }

  static LocalDate shiftReviewAnchor(
    ReviewType type,
    LocalDate anchor,
    int delta,
  ) {
    return switch (type) {
      ReviewType.weekly => anchor.addWeeks(delta),
      ReviewType.monthly => anchor.addMonths(delta),
    };
  }

  static String formatPeriodKeyRussian(String periodKey) {
    final qMatch = RegExp(r'^(\d{4})-Q([1-4])$').firstMatch(periodKey);
    if (qMatch != null) {
      return '${qMatch.group(2)} кв. ${qMatch.group(1)}';
    }
    final wMatch = RegExp(r'^(\d{4})-W(\d{2})$').firstMatch(periodKey);
    if (wMatch != null) {
      return 'Неделя ${int.parse(wMatch.group(2)!)} · ${wMatch.group(1)}';
    }
    final mMatch = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(periodKey);
    if (mMatch != null) {
      final year = int.parse(mMatch.group(1)!);
      final month = int.parse(mMatch.group(2)!);
      if (month >= 1 && month <= 12) {
        return LocalDate(year, month, 1).formatMonthYearRussian();
      }
    }
    if (periodKey == 'indefinite') return 'Без срока';
    return periodKey;
  }

  static ({LocalDate start, LocalDate? end}) presetDates(
    GoalHorizon horizon,
    LocalDate start,
  ) {
    return switch (horizon) {
      GoalHorizon.month => (start: start, end: start.addMonths(1)),
      GoalHorizon.quarter => (start: start, end: start.addMonths(3)),
      GoalHorizon.year => (start: start, end: start.addYears(1)),
      GoalHorizon.custom => (start: start, end: start.addMonths(1)),
      GoalHorizon.indefinite => (start: start, end: null),
    };
  }

  static ({LocalDate start, LocalDate end})? parseLegacyPeriodBounds(
    String periodKey,
  ) {
    final qMatch = RegExp(r'^(\d{4})-Q([1-4])$').firstMatch(periodKey);
    if (qMatch != null) {
      final year = int.parse(qMatch.group(1)!);
      final q = int.parse(qMatch.group(2)!);
      final startMonth = (q - 1) * 3 + 1;
      return (
        start: LocalDate(year, startMonth, 1),
        end: LocalDate(year, startMonth + 2, 1).endOfMonth,
      );
    }
    final yMatch = RegExp(r'^(\d{4})$').firstMatch(periodKey);
    if (yMatch != null) {
      final year = int.parse(yMatch.group(1)!);
      return (
        start: LocalDate(year, 1, 1),
        end: LocalDate(year, 12, 31),
      );
    }
    final mMatch = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(periodKey);
    if (mMatch != null) {
      final year = int.parse(mMatch.group(1)!);
      final month = int.parse(mMatch.group(2)!);
      if (month >= 1 && month <= 12) {
        final d = LocalDate(year, month, 1);
        return (start: d, end: d.endOfMonth);
      }
    }
    final rangeMatch =
        RegExp(r'^(\d{4}-\d{2}-\d{2})\.\.(\d{4}-\d{2}-\d{2})$')
            .firstMatch(periodKey);
    if (rangeMatch != null) {
      final s = LocalDate.tryParse(rangeMatch.group(1));
      final e = LocalDate.tryParse(rangeMatch.group(2));
      if (s != null && e != null) {
        return (start: s <= e ? s : e, end: e >= s ? e : s);
      }
    }
    return null;
  }

  static ({LocalDate start, LocalDate? end}) resolveGoalBounds({
    required String? startDate,
    required String? targetDate,
    required String horizon,
    required String periodKey,
    required int createdAt,
    LocalDate? fallbackToday,
  }) {
    final parsedHorizon = GoalHorizon.fromValue(horizon);
    final parsedTarget = LocalDate.tryParse(targetDate);
    final legacy = parseLegacyPeriodBounds(periodKey);

    final LocalDate? end;
    if (parsedHorizon == GoalHorizon.indefinite && parsedTarget == null) {
      end = null;
    } else {
      end = parsedTarget ?? legacy?.end;
    }

    var start = LocalDate.tryParse(startDate);
    if (start == null) {
      // 2000-01-01T00:00:00Z = 946684800000 ms; avoids synthetic tiny test timestamps like 1000
      if (createdAt >= 946684800000) {
        start = LocalDate.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(createdAt),
        );
      } else {
        start = legacy?.start ?? (fallbackToday ?? LocalDate.today());
      }
    }

    if (end != null && start > end) {
      start = end;
    }

    return (start: start, end: end);
  }

  static String derivePeriodKey({
    required GoalHorizon horizon,
    required LocalDate start,
    LocalDate? end,
  }) {
    if (horizon == GoalHorizon.indefinite || end == null) {
      return 'indefinite';
    }
    return switch (horizon) {
      GoalHorizon.month => monthKey(end),
      GoalHorizon.quarter => currentQuarterKey(end),
      GoalHorizon.year => currentYearKey(end),
      GoalHorizon.custom => '${start.toIsoString()}..${end.toIsoString()}',
      GoalHorizon.indefinite => 'indefinite',
    };
  }

  static String formatGoalRangeRussian({
    required LocalDate start,
    required LocalDate? end,
    LocalDate? today,
  }) {
    final refToday = today ?? LocalDate.today();
    if (end == null) {
      final showYear = start.year != refToday.year;
      return 'Без срока · с ${_fmtShort(start, showYear: showYear)}';
    }
    final showYears = start.year != end.year ||
        start.year != refToday.year ||
        end.year != refToday.year;
    return '${_fmtShort(start, showYear: showYears)} – ${_fmtShort(end, showYear: showYears)}';
  }

  static String formatRemainingLabel({
    required LocalDate start,
    required LocalDate? end,
    required LocalDate today,
    required bool isClosed,
  }) {
    if (end == null) return 'Без срока';
    if (isClosed) return '';
    if (today < start) {
      return 'Старт через ${start.differenceInDays(today)} дн';
    }
    final diff = end.differenceInDays(today);
    if (diff < 0) return 'Просрочена на ${-diff} дн';
    if (diff == 0) return 'Последний день';
    return 'Ост. $diff дн';
  }

  static String _fmtShort(LocalDate d, {required bool showYear}) {
    return showYear ? '${d.formatShortRussian()} ${d.year}' : d.formatShortRussian();
  }
}
