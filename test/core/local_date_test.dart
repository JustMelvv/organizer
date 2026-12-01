import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';

void main() {
  group('LocalDate validation & parsing', () {
    test('constructs valid dates and serializes to YYYY-MM-DD', () {
      final date = LocalDate(2026, 11, 26);
      expect(date.toIsoString(), '2026-11-26');
      expect(date.toString(), '2026-11-26');
      expect(LocalDate(2024, 2, 29).toIsoString(), '2024-02-29');
    });

    test('rejects invalid calendar dates', () {
      expect(() => LocalDate(2025, 2, 29), throwsArgumentError);
      expect(() => LocalDate(2026, 4, 31), throwsArgumentError);
      expect(() => LocalDate(2026, 13, 1), throwsArgumentError);
      expect(() => LocalDate(2026, 0, 10), throwsArgumentError);
    });

    test('parse and tryParse validate strict ISO format and real dates', () {
      expect(LocalDate.parse('2026-01-05'), LocalDate(2026, 1, 5));
      expect(() => LocalDate.parse('2026-1-5'), throwsFormatException);
      expect(() => LocalDate.parse('2025-02-29'), throwsFormatException);
      expect(() => LocalDate.parse('not-a-date'), throwsFormatException);

      expect(LocalDate.tryParse(null), isNull);
      expect(LocalDate.tryParse(''), isNull);
      expect(LocalDate.tryParse('2025-02-29'), isNull);
      expect(LocalDate.tryParse('2026-11-26'), LocalDate(2026, 11, 26));
    });
  });

  group('LocalDate arithmetic & comparisons', () {
    test('addDays and subtractDays handle month, year, and leap boundaries', () {
      expect(LocalDate(2026, 1, 31).addDays(1), LocalDate(2026, 2, 1));
      expect(LocalDate(2024, 2, 28).addDays(1), LocalDate(2024, 2, 29));
      expect(LocalDate(2025, 2, 28).addDays(1), LocalDate(2025, 3, 1));
      expect(LocalDate(2026, 1, 1).subtractDays(1), LocalDate(2025, 12, 31));
      expect(LocalDate(2026, 11, 26).addWeeks(2), LocalDate(2026, 12, 10));
    });

    test('addMonths and addYears clamp to month end', () {
      expect(LocalDate(2025, 1, 31).addMonths(1), LocalDate(2025, 2, 28));
      expect(LocalDate(2024, 1, 31).addMonths(1), LocalDate(2024, 2, 29));
      expect(LocalDate(2026, 3, 31).addMonths(-1), LocalDate(2026, 2, 28));
      expect(LocalDate(2024, 2, 29).addYears(1), LocalDate(2025, 2, 28));
      expect(LocalDate(2024, 2, 29).addYears(4), LocalDate(2028, 2, 29));
    });

    test('differenceInDays returns signed (this - other) day count', () {
      final today = LocalDate(2026, 11, 26);
      final deadlineFuture = LocalDate(2026, 11, 28);
      final deadlinePast = LocalDate(2026, 11, 24);

      expect(deadlineFuture.differenceInDays(today), 2);
      expect(deadlinePast.differenceInDays(today), -2);
      expect(today.differenceInDays(today), 0);
      expect(deadlinePast < today, isTrue);
      expect(deadlinePast <= today, isTrue);
      expect(deadlineFuture > today, isTrue);
      expect(deadlineFuture >= today, isTrue);
      expect(deadlinePast.isBefore(today), isTrue);
      expect(deadlineFuture.isAfter(today), isTrue);
    });
  });

  group('LocalDate ISO-8601 weeks (Monday-first)', () {
    test('startOfWeek, endOfWeek, and weekDays start on Monday', () {
      // 2026-11-26 is Thursday
      final thursday = LocalDate(2026, 11, 26);
      expect(thursday.weekday, DateTime.thursday);
      expect(thursday.startOfWeek, LocalDate(2026, 11, 23));
      expect(thursday.endOfWeek, LocalDate(2026, 11, 29));
      expect(thursday.weekDays, <LocalDate>[
        LocalDate(2026, 11, 23),
        LocalDate(2026, 11, 24),
        LocalDate(2026, 11, 25),
        LocalDate(2026, 11, 26),
        LocalDate(2026, 11, 27),
        LocalDate(2026, 11, 28),
        LocalDate(2026, 11, 29),
      ]);
      expect(thursday.isSameWeek(LocalDate(2026, 11, 29)), isTrue);
      expect(thursday.isSameWeek(LocalDate(2026, 11, 30)), isFalse);
    });

    test('Monday and Sunday boundary transition', () {
      final sunday = LocalDate(2026, 11, 29);
      final nextMonday = LocalDate(2026, 11, 30);
      expect(sunday.weekday, DateTime.sunday);
      expect(nextMonday.weekday, DateTime.monday);
      expect(sunday.isSameWeek(nextMonday), isFalse);
      expect(nextMonday.startOfWeek, nextMonday);
    });

    test('ISO week numbers at year boundaries', () {
      // 2026-01-01 is Thursday -> ISO week 1 of 2026
      expect(LocalDate(2026, 1, 1).isoWeekNumber, 1);
      expect(LocalDate(2026, 1, 1).isoWeekYear, 2026);
      // 2023-01-01 is Sunday -> ISO week 52 of 2022
      expect(LocalDate(2023, 1, 1).isoWeekNumber, 52);
      expect(LocalDate(2023, 1, 1).isoWeekYear, 2022);
    });
  });

  group('LocalDate Russian formatting', () {
    test('formats dates and relative labels in Russian', () {
      final base = LocalDate(2026, 11, 26); // Thursday
      expect(base.formatFullRussian(), 'Четверг, 26 ноября');
      expect(base.formatFullWithYearRussian(), 'Четверг, 26 ноября 2026');
      expect(base.formatDayMonthRussian(), '26 ноября');
      expect(base.formatShortRussian(), '26 ноя');
      expect(base.formatMonthYearRussian(), 'Ноябрь 2026');

      expect(base.formatRelativeRussian(relativeTo: base), 'Сегодня');
      expect(
        base.addDays(1).formatRelativeRussian(relativeTo: base),
        'Завтра',
      );
      expect(
        base.addDays(2).formatRelativeRussian(relativeTo: base),
        'Послезавтра',
      );
      expect(
        base.subtractDays(1).formatRelativeRussian(relativeTo: base),
        'Вчера',
      );
      expect(
        LocalDate(2026, 12, 10).formatRelativeRussian(relativeTo: base),
        '10 дек',
      );
      expect(
        LocalDate(2027, 1, 5).formatRelativeRussian(relativeTo: base),
        '5 янв 2027',
      );
    });
  });
}
