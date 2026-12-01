/// Immutable calendar date without time or timezone (`YYYY-MM-DD`).
///
/// All arithmetic uses UTC calendar midnight so daylight saving transitions
/// never shift dates by +-1 day. Weeks strictly start on Monday (ISO-8601).
class LocalDate implements Comparable<LocalDate> {
  final int year;
  final int month;
  final int day;

  static final RegExp _isoPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  static const List<String> shortWeekdayNames = <String>[
    'Пн',
    'Вт',
    'Ср',
    'Чт',
    'Пт',
    'Сб',
    'Вс',
  ];

  static const List<String> fullWeekdayNames = <String>[
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];

  static const List<String> _monthsGenitive = <String>[
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  static const List<String> _monthsNominative = <String>[
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];

  static const List<String> _monthsShort = <String>[
    'янв',
    'фев',
    'мар',
    'апр',
    'мая',
    'июн',
    'июл',
    'авг',
    'сен',
    'окт',
    'ноя',
    'дек',
  ];

  /// Creates a validated [LocalDate]. Throws [ArgumentError] for invalid dates
  /// such as month 13 or `2025-02-29`.
  LocalDate(this.year, this.month, this.day) {
    if (month < 1 || month > 12 || day < 1) {
      throw ArgumentError('Invalid calendar date: $year-$month-$day');
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) {
      throw ArgumentError('Invalid calendar date: $year-$month-$day');
    }
  }

  /// Current calendar date in the device's local timezone.
  factory LocalDate.today() {
    final now = DateTime.now();
    return LocalDate(now.year, now.month, now.day);
  }

  /// Extracts the calendar date component from [dt].
  factory LocalDate.fromDateTime(DateTime dt) =>
      LocalDate(dt.year, dt.month, dt.day);

  /// Parses strict `YYYY-MM-DD` strings. Throws [FormatException] on invalid input.
  factory LocalDate.parse(String iso) {
    final match = _isoPattern.firstMatch(iso);
    if (match == null) {
      throw FormatException('Expected YYYY-MM-DD, got "$iso"');
    }
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final dt = DateTime.utc(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) {
      throw FormatException('Non-existent calendar date: "$iso"');
    }
    return LocalDate(y, m, d);
  }

  /// Safely parses [iso] or returns `null` if `iso` is null or invalid.
  static LocalDate? tryParse(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    try {
      return LocalDate.parse(iso);
    } on FormatException {
      return null;
    }
  }

  DateTime _toUtc() => DateTime.utc(year, month, day);

  /// ISO-8601 weekday: `1` (Monday) through `7` (Sunday).
  int get weekday => _toUtc().weekday;

  /// Number of days in this date's month (28..31).
  int get daysInMonth => DateTime.utc(year, month + 1, 0).day;

  /// First day of this month.
  LocalDate get startOfMonth => LocalDate(year, month, 1);

  /// Last day of this month.
  LocalDate get endOfMonth => LocalDate(year, month, daysInMonth);

  /// Monday of the ISO-8601 week containing this date.
  LocalDate get startOfWeek => subtractDays(weekday - DateTime.monday);

  /// Sunday of the ISO-8601 week containing this date.
  LocalDate get endOfWeek => addDays(DateTime.sunday - weekday);

  /// Ordered list of 7 dates from Monday to Sunday of this date's week.
  List<LocalDate> get weekDays {
    final monday = startOfWeek;
    return List<LocalDate>.generate(7, monday.addDays, growable: false);
  }

  /// Returns `true` if [other] belongs to the same Monday–Sunday ISO week.
  bool isSameWeek(LocalDate other) => startOfWeek == other.startOfWeek;

  /// ISO-8601 week number (`1..53`).
  int get isoWeekNumber {
    // Thursday of the current week determines the ISO week-numbering year.
    final thursday = startOfWeek.addDays(3);
    final firstThursday = LocalDate(thursday.year, 1, 4).startOfWeek.addDays(3);
    return (thursday.differenceInDays(firstThursday) ~/ 7) + 1;
  }

  /// ISO-8601 week-numbering year (may differ from [year] at year boundaries).
  int get isoWeekYear => startOfWeek.addDays(3).year;

  LocalDate addDays(int days) {
    final next = _toUtc().add(Duration(days: days));
    return LocalDate(next.year, next.month, next.day);
  }

  LocalDate subtractDays(int days) => addDays(-days);

  LocalDate addWeeks(int weeks) => addDays(weeks * 7);

  /// Adds [months], clamping the day to the target month's length (e.g. Jan 31 + 1 -> Feb 28/29).
  LocalDate addMonths(int months) {
    final totalMonths = (year * 12) + (month - 1) + months;
    final targetYear = totalMonths ~/ 12;
    final remainder = totalMonths % 12;
    final adjustedYear = remainder < 0 ? targetYear - 1 : targetYear;
    final adjustedMonth = (remainder < 0 ? remainder + 12 : remainder) + 1;
    final maxDay = DateTime.utc(adjustedYear, adjustedMonth + 1, 0).day;
    final clampedDay = day > maxDay ? maxDay : day;
    return LocalDate(adjustedYear, adjustedMonth, clampedDay);
  }

  /// Adds [years], clamping Feb 29 to Feb 28 on non-leap target years.
  LocalDate addYears(int years) {
    final targetYear = year + years;
    final maxDay = DateTime.utc(targetYear, month + 1, 0).day;
    final clampedDay = day > maxDay ? maxDay : day;
    return LocalDate(targetYear, month, clampedDay);
  }

  /// Signed day difference (`this - other`).
  ///
  /// Positive when `this` is after [other] (e.g. `deadline.differenceInDays(today)`
  /// is `2` when the deadline is in 2 days, `-1` when overdue by 1 day).
  int differenceInDays(LocalDate other) =>
      _toUtc().difference(other._toUtc()).inDays;

  bool isBefore(LocalDate other) => compareTo(other) < 0;
  bool isAfter(LocalDate other) => compareTo(other) > 0;

  bool operator <(LocalDate other) => compareTo(other) < 0;
  bool operator <=(LocalDate other) => compareTo(other) <= 0;
  bool operator >(LocalDate other) => compareTo(other) > 0;
  bool operator >=(LocalDate other) => compareTo(other) >= 0;

  @override
  int compareTo(LocalDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  /// Canonical `YYYY-MM-DD` representation.
  String toIsoString() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// E.g. `'Четверг, 26 ноября'`.
  String formatFullRussian() =>
      '${fullWeekdayNames[weekday - 1]}, $day ${_monthsGenitive[month - 1]}';

  /// E.g. `'Четверг, 26 ноября 2026'`.
  String formatFullWithYearRussian() => '${formatFullRussian()} $year';

  /// E.g. `'26 ноября'`.
  String formatDayMonthRussian() => '$day ${_monthsGenitive[month - 1]}';

  /// E.g. `'26 ноя'`.
  String formatShortRussian() => '$day ${_monthsShort[month - 1]}';

  /// E.g. `'Ноябрь 2026'`.
  String formatMonthYearRussian() => '${_monthsNominative[month - 1]} $year';

  /// Relative Russian label (`'Сегодня'`, `'Завтра'`, `'Вчера'`, `'Послезавтра'`,
  /// or `'26 ноя'` / `'26 ноя 2027'` if another year).
  String formatRelativeRussian({LocalDate? relativeTo}) {
    final base = relativeTo ?? LocalDate.today();
    final diff = differenceInDays(base);
    switch (diff) {
      case -1:
        return 'Вчера';
      case 0:
        return 'Сегодня';
      case 1:
        return 'Завтра';
      case 2:
        return 'Послезавтра';
      default:
        if (year != base.year) {
          return '${formatShortRussian()} $year';
        }
        return formatShortRussian();
    }
  }

  @override
  String toString() => toIsoString();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);
}
