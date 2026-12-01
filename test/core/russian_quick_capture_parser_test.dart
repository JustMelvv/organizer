import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/parser/russian_quick_capture_parser.dart';

void main() {
  // Thursday 2026-11-26
  final base = LocalDate(2026, 11, 26);

  group('RussianQuickCaptureParser', () {
    test('1. parses "сегодня" as default deadline', () {
      final res = RussianQuickCaptureParser.parse(
        'Позвонить врачу сегодня',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Позвонить врачу');
      expect(res.deadline, LocalDate(2026, 11, 26));
      expect(res.scheduledDate, isNull);
    });

    test('2. parses "завтра" as default deadline', () {
      final res = RussianQuickCaptureParser.parse(
        'Оплатить интернет завтра',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Оплатить интернет');
      expect(res.deadline, LocalDate(2026, 11, 27));
      expect(res.scheduledDate, isNull);
    });

    test('3. parses "послезавтра" as default deadline', () {
      final res = RussianQuickCaptureParser.parse(
        'Забрать посылку послезавтра',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Забрать посылку');
      expect(res.deadline, LocalDate(2026, 11, 28));
    });

    test('4. parses nearest future weekday "пн" from Thursday', () {
      final res = RussianQuickCaptureParser.parse(
        'Синк команды пн',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Синк команды');
      expect(res.deadline, LocalDate(2026, 11, 30));
    });

    test('5. parses same-weekday "чт" as next Thursday (+7 days)', () {
      final res = RussianQuickCaptureParser.parse(
        'Отчёт в чт',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Отчёт');
      expect(res.deadline, LocalDate(2026, 12, 3));
    });

    test('6. parses "пятницу" / "пт" and "воскресенье" / "вс"', () {
      final fri = RussianQuickCaptureParser.parse(
        'Релиз в пятницу',
        relativeTo: base,
      );
      expect(fri.cleanTitle, 'Релиз');
      expect(fri.deadline, LocalDate(2026, 11, 27));

      final sun = RussianQuickCaptureParser.parse(
        'Прогулка вс',
        relativeTo: base,
      );
      expect(sun.cleanTitle, 'Прогулка');
      expect(sun.deadline, LocalDate(2026, 11, 29));
    });

    test('7. parses "через N дня/дней/дн"', () {
      final r3 = RussianQuickCaptureParser.parse(
        'Проверить PR через 3 дня',
        relativeTo: base,
      );
      expect(r3.cleanTitle, 'Проверить PR');
      expect(r3.deadline, LocalDate(2026, 11, 29));

      final r10 = RussianQuickCaptureParser.parse(
        'Тест через 10 дн',
        relativeTo: base,
      );
      expect(r10.cleanTitle, 'Тест');
      expect(r10.deadline, LocalDate(2026, 12, 6));
    });

    test('8. parses "через N нед" and "через неделю"', () {
      final r2w = RussianQuickCaptureParser.parse(
        'Ревью через 2 нед',
        relativeTo: base,
      );
      expect(r2w.cleanTitle, 'Ревью');
      expect(r2w.deadline, LocalDate(2026, 12, 10));

      final r1w = RussianQuickCaptureParser.parse(
        'Созвон через неделю',
        relativeTo: base,
      );
      expect(r1w.cleanTitle, 'Созвон');
      expect(r1w.deadline, LocalDate(2026, 12, 3));
    });

    test('9. parses DD.MM in current year', () {
      final res = RussianQuickCaptureParser.parse(
        'Подготовить презентацию 15.12',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Подготовить презентацию');
      expect(res.deadline, LocalDate(2026, 12, 15));
    });

    test('10. rolls DD.MM to next year when date already passed', () {
      final res = RussianQuickCaptureParser.parse(
        'Продлить страховку 10.01',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Продлить страховку');
      expect(res.deadline, LocalDate(2027, 1, 10));
    });

    test('11. ignores invalid calendar date like 31.02 safely', () {
      final res = RussianQuickCaptureParser.parse(
        'Странная дата 31.02',
        relativeTo: base,
      );
      expect(res.scheduledDate, isNull);
      expect(res.cleanTitle, 'Странная дата 31.02');
    });

    test('12. parses deadlines "до завтра", "до пт", "до 25.12", "до через 4 дня"',
        () {
      final d1 = RussianQuickCaptureParser.parse(
        'Форма до завтра',
        relativeTo: base,
      );
      expect(d1.cleanTitle, 'Форма');
      expect(d1.deadline, LocalDate(2026, 11, 27));
      expect(d1.scheduledDate, isNull);

      final d2 = RussianQuickCaptureParser.parse(
        'Макет до пт',
        relativeTo: base,
      );
      expect(d2.deadline, LocalDate(2026, 11, 27));

      final d3 = RussianQuickCaptureParser.parse(
        'Налог до 25.12',
        relativeTo: base,
      );
      expect(d3.deadline, LocalDate(2026, 12, 25));

      final d4 = RussianQuickCaptureParser.parse(
        'Отправка до через 4 дня',
        relativeTo: base,
      );
      expect(d4.deadline, LocalDate(2026, 11, 30));
    });

    test('13. parses time "в 14:30", "09:05", and bare hour "в 15"', () {
      final r1 = RussianQuickCaptureParser.parse(
        'Встреча завтра в 14:30',
        relativeTo: base,
      );
      expect(r1.cleanTitle, 'Встреча');
      expect(r1.deadline, LocalDate(2026, 11, 27));
      expect(r1.scheduledTime, '14:30');

      final r2 = RussianQuickCaptureParser.parse(
        'Утренний созвон 9:05',
        relativeTo: base,
      );
      expect(r2.cleanTitle, 'Утренний созвон');
      expect(r2.scheduledTime, '09:05');

      final r3 = RussianQuickCaptureParser.parse(
        'Звонок завтра в 15',
        relativeTo: base,
      );
      expect(r3.cleanTitle, 'Звонок');
      expect(r3.deadline, LocalDate(2026, 11, 27));
      expect(r3.scheduledTime, '15:00');
    });

    test('14. parses priority flags !важно, !в, !!срочно, !с', () {
      final r1 = RussianQuickCaptureParser.parse(
        'Срочный баг !важно !!срочно',
        relativeTo: base,
      );
      expect(r1.cleanTitle, 'Срочный баг');
      expect(r1.isImportant, isTrue);
      expect(r1.isUrgent, isTrue);

      final r2 = RussianQuickCaptureParser.parse(
        'Письмо !в !с',
        relativeTo: base,
      );
      expect(r2.cleanTitle, 'Письмо');
      expect(r2.isImportant, isTrue);
      expect(r2.isUrgent, isTrue);
    });

    test('15. parses multiple #tags with case-insensitive deduplication', () {
      final res = RussianQuickCaptureParser.parse(
        'Купить лампочки #дом #покупки #Дом',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Купить лампочки');
      expect(res.tags, <String>['дом', 'покупки']);
    });

    test('16. parses @project single-word, quoted, and known multi-word', () {
      final r1 = RussianQuickCaptureParser.parse(
        'Рефакторинг @Работа',
        relativeTo: base,
      );
      expect(r1.cleanTitle, 'Рефакторинг');
      expect(r1.projectName, 'Работа');

      final r2 = RussianQuickCaptureParser.parse(
        'Закупка @"Ремонт кухни"',
        relativeTo: base,
      );
      expect(r2.cleanTitle, 'Закупка');
      expect(r2.projectName, 'Ремонт кухни');

      final r3 = RussianQuickCaptureParser.parse(
        'Смета @Ремонт кухни завтра',
        relativeTo: base,
        knownProjectNames: const <String>['Ремонт кухни'],
      );
      expect(r3.cleanTitle, 'Смета');
      expect(r3.projectName, 'Ремонт кухни');
      expect(r3.deadline, LocalDate(2026, 11, 27));
    });

    test('17. parses combined realistic Russian sentence', () {
      final res = RussianQuickCaptureParser.parse(
        'Оплатить интернет завтра в 10:00 до 30.11 #дом #финансы @Личное !важно !!срочно',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'Оплатить интернет');
      expect(res.scheduledDate, LocalDate(2026, 11, 27));
      expect(res.scheduledTime, '10:00');
      expect(res.deadline, LocalDate(2026, 11, 30));
      expect(res.tags, <String>['дом', 'финансы']);
      expect(res.projectName, 'Личное');
      expect(res.isImportant, isTrue);
      expect(res.isUrgent, isTrue);
    });

    test('18. supports cancelling token recognition via ignoredTokenStarts', () {
      const text = 'Сделать сегодня #дом';
      final first = RussianQuickCaptureParser.parse(text, relativeTo: base);
      expect(first.deadline, base);
      expect(first.tags, <String>['дом']);

      final todayToken = first.tokens.firstWhere(
        (t) => t.kind == QuickTokenKind.deadline,
      );
      final afterDismiss = RussianQuickCaptureParser.parse(
        text,
        relativeTo: base,
        ignoredTokenStarts: <int>{todayToken.start},
      );
      expect(afterDismiss.deadline, isNull);
      expect(afterDismiss.cleanTitle, 'Сделать сегодня');
      expect(afterDismiss.tags, <String>['дом']);
    });

    test('19. parses Russian month name deadline "до 9 декабря"', () {
      final res = RussianQuickCaptureParser.parse(
        'отменить подписку яндекс до 9 декабря',
        relativeTo: base,
      );
      expect(res.cleanTitle, 'отменить подписку яндекс');
      expect(res.deadline, LocalDate(2026, 12, 9));
      expect(res.scheduledDate, isNull);
      expect(res.isEvent, isFalse);
    });

    test('20. keyword "ивент" with date creates Event instead of Task', () {
      final res = RussianQuickCaptureParser.parse(
        'ивент 9 декабря в 18:30 созвон с командой',
        relativeTo: base,
      );
      expect(res.isEvent, isTrue);
      expect(res.scheduledDate, LocalDate(2026, 12, 9));
      expect(res.deadline, isNull);
      expect(res.scheduledTime, '18:30');
      expect(res.cleanTitle, 'созвон с командой');

      final noDate = RussianQuickCaptureParser.parse(
        'ивент без даты просто заметка',
        relativeTo: base,
      );
      expect(noDate.isEvent, isFalse);
    });

    test('21. parses "с <date>" as scheduledDate and ranges "с ... до ..."', () {
      final fromOnly = RussianQuickCaptureParser.parse(
        'тест задача с 1 декабря',
        relativeTo: base,
      );
      expect(fromOnly.cleanTitle, 'тест задача');
      expect(fromOnly.scheduledDate, LocalDate(2026, 12, 1));
      expect(fromOnly.deadline, isNull);

      final rangeFirstMonth = RussianQuickCaptureParser.parse(
        'тест задача с 1 декабря до 31',
        relativeTo: base,
      );
      expect(rangeFirstMonth.cleanTitle, 'тест задача');
      expect(rangeFirstMonth.scheduledDate, LocalDate(2026, 12, 1));
      expect(rangeFirstMonth.deadline, LocalDate(2026, 12, 31));

      final rangeSecondMonth = RussianQuickCaptureParser.parse(
        'тест задача с 1 до 31 декабря',
        relativeTo: base,
      );
      expect(rangeSecondMonth.cleanTitle, 'тест задача');
      expect(rangeSecondMonth.scheduledDate, LocalDate(2026, 12, 1));
      expect(rangeSecondMonth.deadline, LocalDate(2026, 12, 31));

      final crossYearRange = RussianQuickCaptureParser.parse(
        'отпуск с 20 декабря до 10 января',
        relativeTo: base,
      );
      expect(crossYearRange.cleanTitle, 'отпуск');
      expect(crossYearRange.scheduledDate, LocalDate(2026, 12, 20));
      expect(crossYearRange.deadline, LocalDate(2027, 1, 10));

      final normalPhrase = RussianQuickCaptureParser.parse(
        'встреча с коллегой завтра',
        relativeTo: base,
      );
      expect(normalPhrase.cleanTitle, 'встреча с коллегой');
      expect(normalPhrase.deadline, LocalDate(2026, 11, 27));
      expect(normalPhrase.scheduledDate, isNull);
    });
  });
}
