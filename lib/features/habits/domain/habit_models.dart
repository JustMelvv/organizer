enum HabitType {
  binary('binary', 'Да / Нет'),
  quantitative('quantitative', 'Количество'),
  anti('anti', 'Антипривычка'),
  medication('medication', 'Лекарства');

  final String value;
  final String label;

  const HabitType(this.value, this.label);

  static HabitType fromValue(String? raw) {
    for (final t in values) {
      if (t.value == raw) return t;
    }
    return HabitType.binary;
  }
}

enum HabitScheduleType {
  daily('daily', 'Каждый день'),
  timesPerWeek('times_per_week', 'N раз в неделю'),
  specificWeekdays('specific_weekdays', 'Дни недели'),
  everyNDays('every_n_days', 'Каждые N дней');

  final String value;
  final String label;

  const HabitScheduleType(this.value, this.label);

  static HabitScheduleType fromValue(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return HabitScheduleType.daily;
  }
}

enum HabitTimeOfDay {
  morning('morning', 'Утро'),
  afternoon('afternoon', 'День'),
  evening('evening', 'Вечер'),
  anytime('anytime', 'В любое время');

  final String value;
  final String label;

  const HabitTimeOfDay(this.value, this.label);

  static HabitTimeOfDay fromValue(String? raw) {
    for (final t in values) {
      if (t.value == raw) return t;
    }
    return HabitTimeOfDay.anytime;
  }
}

enum HabitLogStatus {
  completed('completed'),
  partial('partial'),
  relapse('relapse');

  final String value;

  const HabitLogStatus(this.value);

  static HabitLogStatus? tryFromValue(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return null;
  }
}

enum HabitRiskState {
  onTrack,
  completedToday,
  atRisk,
  weekFailed,
}

class HabitEvaluation {
  final int currentStreak;
  final int bestStreak;
  final String streakUnitLabel;
  final int doneThisWeek;
  final int? weeklyTarget;
  final int relapsesThisWeek;
  final bool isAntiWeeklyLimit;
  final bool isDueToday;
  final bool isCompletedToday;
  final HabitRiskState riskState;

  const HabitEvaluation({
    required this.currentStreak,
    required this.bestStreak,
    required this.streakUnitLabel,
    required this.doneThisWeek,
    required this.weeklyTarget,
    this.relapsesThisWeek = 0,
    this.isAntiWeeklyLimit = false,
    required this.isDueToday,
    required this.isCompletedToday,
    required this.riskState,
  });

  String get streakLabel => '$currentStreak $streakUnitLabel';
}
