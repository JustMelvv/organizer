import '../date/local_date.dart';

enum QuickTokenKind {
  scheduledDate,
  deadline,
  scheduledTime,
  important,
  urgent,
  tag,
  project,
  event,
}

/// Recognized token span inside a quick-capture input string.
class ParsedTokenSpan {
  final int start;
  final int end;
  final String rawText;
  final QuickTokenKind kind;
  final String displayLabel;
  final Object value;

  const ParsedTokenSpan({
    required this.start,
    required this.end,
    required this.rawText,
    required this.kind,
    required this.displayLabel,
    required this.value,
  });
}

/// Structured output of [RussianQuickCaptureParser.parse].
class QuickCaptureParseResult {
  final String cleanTitle;
  final LocalDate? scheduledDate;
  final String? scheduledTime;
  final LocalDate? deadline;
  final bool isImportant;
  final bool isUrgent;
  final bool isEvent;
  final List<String> tags;
  final String? projectName;
  final List<ParsedTokenSpan> tokens;

  const QuickCaptureParseResult({
    required this.cleanTitle,
    required this.scheduledDate,
    required this.scheduledTime,
    required this.deadline,
    required this.isImportant,
    required this.isUrgent,
    this.isEvent = false,
    required this.tags,
    required this.projectName,
    required this.tokens,
  });

  bool get hasMetadata =>
      scheduledDate != null ||
      scheduledTime != null ||
      deadline != null ||
      isImportant ||
      isUrgent ||
      isEvent ||
      tags.isNotEmpty ||
      projectName != null;
}

class _RawDateCandidate {
  final int start;
  final int end;
  final String rawText;
  final LocalDate date;

  const _RawDateCandidate({
    required this.start,
    required this.end,
    required this.rawText,
    required this.date,
  });
}

/// Natural-language Russian task parser for Quick Capture & Command Palette.
abstract final class RussianQuickCaptureParser {
  static final Map<String, int> _weekdayMap = <String, int>{
    'пн': DateTime.monday,
    'понедельник': DateTime.monday,
    'понедельника': DateTime.monday,
    'вт': DateTime.tuesday,
    'вторник': DateTime.tuesday,
    'вторника': DateTime.tuesday,
    'ср': DateTime.wednesday,
    'среда': DateTime.wednesday,
    'среду': DateTime.wednesday,
    'среды': DateTime.wednesday,
    'чт': DateTime.thursday,
    'четверг': DateTime.thursday,
    'четверга': DateTime.thursday,
    'пт': DateTime.friday,
    'пятница': DateTime.friday,
    'пятницу': DateTime.friday,
    'пятницы': DateTime.friday,
    'сб': DateTime.saturday,
    'суббота': DateTime.saturday,
    'субботу': DateTime.saturday,
    'субботы': DateTime.saturday,
    'вс': DateTime.sunday,
    'воскресенье': DateTime.sunday,
    'воскресенья': DateTime.sunday,
  };

  static final Map<String, int> _monthMap = <String, int>{
    'янв': 1,
    'январь': 1,
    'января': 1,
    'январе': 1,
    'фев': 2,
    'февраль': 2,
    'февраля': 2,
    'феврале': 2,
    'мар': 3,
    'март': 3,
    'марта': 3,
    'марте': 3,
    'апр': 4,
    'апрель': 4,
    'апреля': 4,
    'апреле': 4,
    'май': 5,
    'мая': 5,
    'мае': 5,
    'июн': 6,
    'июнь': 6,
    'июня': 6,
    'июне': 6,
    'июл': 7,
    'июль': 7,
    'июля': 7,
    'июле': 7,
    'авг': 8,
    'август': 8,
    'августа': 8,
    'августе': 8,
    'сен': 9,
    'сент': 9,
    'сентябрь': 9,
    'сентября': 9,
    'сентябре': 9,
    'окт': 10,
    'октябрь': 10,
    'октября': 10,
    'октябре': 10,
    'ноя': 11,
    'ноябрь': 11,
    'ноября': 11,
    'ноябре': 11,
    'дек': 12,
    'декабрь': 12,
    'декабря': 12,
    'декабре': 12,
  };

  static const String _monthAlternation =
      r'января|январь|январе|янв|февраля|февраль|феврале|фев|марта|март|марте|мар|апреля|апрель|апреле|апр|мая|май|мае|июня|июнь|июне|июн|июля|июль|июле|июл|августа|август|августе|авг|сентября|сентябрь|сентябре|сент|сен|октября|октябрь|октябре|окт|ноября|ноябрь|ноябре|ноя|декабря|декабрь|декабре|дек';

  static final RegExp _rangeFirstMonthRe = RegExp(
    r'(?:^|(?<=\s))с\s+(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?\s+(?:до|по)\s+(\d{1,2})(?:\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?)?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _rangeSecondMonthRe = RegExp(
    r'(?:^|(?<=\s))с\s+(\d{1,2})\s+(?:до|по)\s+(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _rangeDdMmLeftRe = RegExp(
    r'(?:^|(?<=\s))с\s+(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?\s+(?:до|по)\s+(\d{1,2})(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _rangeDdMmRightRe = RegExp(
    r'(?:^|(?<=\s))с\s+(\d{1,2})\s+(?:до|по)\s+(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _fromMonthRe = RegExp(
    r'(?:^|(?<=\s))с\s+(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _fromRe = RegExp(
    r'(?:^|(?<=\s))с\s+(?:'
    r'(сегодня|завтра|после\s+завтра|послезавтра)'
    r'|(пн|вт|ср|чт|пт|сб|вс|понедельника?|вторника?|среды?|среду|четверга?|пятницы?|пятницу|субботы?|субботу|воскресенья?)'
    r'|через\s+(\d+)\s+(день|дня|дней|дн\.?|неделю|недели|недель|нед\.?)'
    r'|(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?'
    r')(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _rangeSplitRe = RegExp(
    r'\s+(?:до|по)\s+',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _deadlineMonthRe = RegExp(
    r'(?:^|(?<=\s))до\s+(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _deadlineRe = RegExp(
    r'(?:^|(?<=\s))до\s+(?:'
    r'(сегодня|завтра|после\s+завтра|послезавтра)'
    r'|(пн|вт|ср|чт|пт|сб|вс|понедельника?|вторника?|среды?|среду|четверга?|пятницы?|пятницу|субботы?|субботу|воскресенья?)'
    r'|через\s+(\d+)\s+(день|дня|дней|дн\.?|неделю|недели|недель|нед\.?)'
    r'|(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?'
    r')(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _planMonthRe = RegExp(
    r'(?:^|(?<=\s))(?:план|запланировать)\s+(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _planRe = RegExp(
    r'(?:^|(?<=\s))(?:план|запланировать)\s+(?:'
    r'(сегодня|завтра|после\s+завтра|послезавтра)'
    r'|(пн|вт|ср|чт|пт|сб|вс|понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье)'
    r'|через\s+(\d+)\s+(день|дня|дней|дн\.?|неделю|недели|недель|нед\.?)'
    r'|(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?'
    r')(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _urgentFlagRe = RegExp(
    r'(?:^|(?<=\s))(!!срочно|!!с|!срочно|!с)(?=\s|$)',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _importantFlagRe = RegExp(
    r'(?:^|(?<=\s))(!важно|!в)(?=\s|$)',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _eventFlagRe = RegExp(
    r'(?:^|(?<=\s))(!?(?:ивент|событие|event))(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _tagRe = RegExp(
    r'(?:^|(?<=\s))#([A-Za-zА-Яа-яЁё0-9_-]+)(?=\s|$|[.,!?;:])',
    unicode: true,
  );

  static final RegExp _quotedProjectRe = RegExp(
    r'(?:^|(?<=\s))@"([^"]+)"',
    unicode: true,
  );

  static final RegExp _wordProjectRe = RegExp(
    r'(?:^|(?<=\s))@([A-Za-zА-Яа-яЁё0-9_-]+)(?=\s|$|[.,!?;:])',
    unicode: true,
  );

  static final RegExp _monthDateRe = RegExp(
    r'(?:^|(?<=\s))(?:(?:в|на)\s+)?(\d{1,2})\s+(' +
        _monthAlternation +
        r')(?:\s+(\d{4}))?(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _timeRe = RegExp(
    r'(?:^|(?<=\s))(?:(в|на|до|к)\s+)?([01]?\d|2[0-3]):([0-5]\d)(?=\s|$|[.,;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _bareHourRe = RegExp(
    r'(?:^|(?<=\s))(в|на|до|к)\s+([01]?\d|2[0-3])(?:\s*ч(?:ас(?:а|ов)?)?)?(?!:\d)(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _onlyPunctuationRe = RegExp(r'^[\s:;,\-–—.]+$');

  static final RegExp _relWordDateRe = RegExp(
    r'(?:^|(?<=\s))(сегодня|завтра|после\s+завтра|послезавтра)(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _inNDateRe = RegExp(
    r'(?:^|(?<=\s))через\s+(\d+)\s+(день|дня|дней|дн\.?|неделю|недели|недель|нед\.?)(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _inSingleDateRe = RegExp(
    r'(?:^|(?<=\s))через\s+(день|неделю)(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _weekdayDateRe = RegExp(
    r'(?:^|(?<=\s))(?:(?:в|во)\s+)?(пн|вт|ср|чт|пт|сб|вс|понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье)(?=\s|$|[.,!?;:])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _ddmmDateRe = RegExp(
    r'(?:^|(?<=\s))(\d{1,2})\.(\d{1,2})(?:\.(\d{2,4}))?(?=\s|$|[.,!?;:])',
  );

  static QuickCaptureParseResult parse(
    String input, {
    LocalDate? relativeTo,
    List<String> knownProjectNames = const <String>[],
    Set<int> ignoredTokenStarts = const <int>{},
  }) {
    final base = relativeTo ?? LocalDate.today();
    final spans = <ParsedTokenSpan>[];

    bool overlaps(int start, int end) {
      for (final s in spans) {
        if (start < s.end && end > s.start) return true;
      }
      return false;
    }

    void tryAddSpan(ParsedTokenSpan span) {
      if (ignoredTokenStarts.contains(span.start)) return;
      if (overlaps(span.start, span.end)) return;
      spans.add(span);
    }

    // 0. Date ranges ("с ... до/по ...") -> start=scheduledDate, end=deadline.
    void addRangePair(int startOffset, int endOffset, LocalDate sDate, LocalDate eDate) {
      final raw = input.substring(startOffset, endOffset);
      final split = _rangeSplitRe.firstMatch(raw);
      if (split == null) return;
      final part1End = startOffset + split.start;
      final part2Start = startOffset + split.start + 1;
      tryAddSpan(
        ParsedTokenSpan(
          start: startOffset,
          end: part1End,
          rawText: input.substring(startOffset, part1End),
          kind: QuickTokenKind.scheduledDate,
          displayLabel: 'план ${sDate.formatRelativeRussian(relativeTo: base)}',
          value: sDate,
        ),
      );
      tryAddSpan(
        ParsedTokenSpan(
          start: part2Start,
          end: endOffset,
          rawText: input.substring(part2Start, endOffset),
          kind: QuickTokenKind.deadline,
          displayLabel: 'до ${eDate.formatRelativeRussian(relativeTo: base)}',
          value: eDate,
        ),
      );
    }

    for (final m in _rangeFirstMonthRe.allMatches(input)) {
      final startDate =
          _parseNamedMonthDate(m.group(1)!, m.group(2)!, m.group(3), base);
      if (startDate == null) continue;
      final endMonthWord = m.group(5) ?? m.group(2)!;
      final endYearRaw = m.group(6) ?? m.group(3);
      var endDate = _parseMonthWithAnchor(
        m.group(4)!,
        endMonthWord,
        endYearRaw,
        anchor: startDate,
      );
      if (endDate != null) {
        addRangePair(m.start, m.end, startDate, endDate);
      }
    }

    for (final m in _rangeSecondMonthRe.allMatches(input)) {
      final endDate =
          _parseNamedMonthDate(m.group(2)!, m.group(3)!, m.group(4), base);
      if (endDate == null) continue;
      final startDay = int.tryParse(m.group(1)!);
      if (startDay == null) continue;
      LocalDate? startDate;
      try {
        startDate = LocalDate(endDate.year, endDate.month, startDay);
        if (m.group(4) == null && startDate > endDate) {
          startDate = LocalDate(endDate.year - 1, endDate.month, startDay);
        }
      } on ArgumentError {
        startDate = null;
      }
      if (startDate != null) {
        addRangePair(m.start, m.end, startDate, endDate);
      }
    }

    for (final m in _rangeDdMmLeftRe.allMatches(input)) {
      final startDate =
          _parseDdMm(m.group(1)!, m.group(2)!, m.group(3), base);
      if (startDate == null) continue;
      final endDay = int.tryParse(m.group(4)!);
      if (endDay == null) continue;
      LocalDate? endDate;
      try {
        endDate = LocalDate(startDate.year, startDate.month, endDay);
        if (endDate < startDate) {
          endDate = LocalDate(startDate.year + 1, startDate.month, endDay);
        }
      } on ArgumentError {
        endDate = null;
      }
      if (endDate != null) {
        addRangePair(m.start, m.end, startDate, endDate);
      }
    }

    for (final m in _rangeDdMmRightRe.allMatches(input)) {
      final endDate = _parseDdMm(m.group(2)!, m.group(3)!, m.group(4), base);
      if (endDate == null) continue;
      final startDay = int.tryParse(m.group(1)!);
      if (startDay == null) continue;
      LocalDate? startDate;
      try {
        startDate = LocalDate(endDate.year, endDate.month, startDay);
        if (m.group(4) == null && startDate > endDate) {
          startDate = LocalDate(endDate.year - 1, endDate.month, startDay);
        }
      } on ArgumentError {
        startDate = null;
      }
      if (startDate != null) {
        addRangePair(m.start, m.end, startDate, endDate);
      }
    }

    // 1. Explicit deadlines ("до ...")
    for (final m in _deadlineMonthRe.allMatches(input)) {
      final date = _parseNamedMonthDate(m.group(1)!, m.group(2)!, m.group(3), base);
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.deadline,
            displayLabel: 'до ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    for (final m in _deadlineRe.allMatches(input)) {
      LocalDate? date;
      if (m.group(1) != null) {
        date = _parseRelativeKeyword(m.group(1)!, base);
      } else if (m.group(2) != null) {
        final wd = _weekdayMap[m.group(2)!.toLowerCase()];
        if (wd != null) date = _nextWeekday(base, wd);
      } else if (m.group(3) != null && m.group(4) != null) {
        final n = int.tryParse(m.group(3)!);
        if (n != null && n >= 0) {
          final unit = m.group(4)!.toLowerCase();
          date = unit.startsWith('нед') ? base.addWeeks(n) : base.addDays(n);
        }
      } else if (m.group(5) != null && m.group(6) != null) {
        date = _parseDdMm(m.group(5)!, m.group(6)!, m.group(7), base);
      }
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.deadline,
            displayLabel: 'до ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    // 1b. Explicit scheduled plan ("план ...")
    for (final m in _planMonthRe.allMatches(input)) {
      final date = _parseNamedMonthDate(m.group(1)!, m.group(2)!, m.group(3), base);
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.scheduledDate,
            displayLabel: 'план ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    for (final m in _planRe.allMatches(input)) {
      LocalDate? date;
      if (m.group(1) != null) {
        date = _parseRelativeKeyword(m.group(1)!, base);
      } else if (m.group(2) != null) {
        final wd = _weekdayMap[m.group(2)!.toLowerCase()];
        if (wd != null) date = _nextWeekday(base, wd);
      } else if (m.group(3) != null && m.group(4) != null) {
        final n = int.tryParse(m.group(3)!);
        if (n != null && n >= 0) {
          final unit = m.group(4)!.toLowerCase();
          date = unit.startsWith('нед') ? base.addWeeks(n) : base.addDays(n);
        }
      } else if (m.group(5) != null && m.group(6) != null) {
        date = _parseDdMm(m.group(5)!, m.group(6)!, m.group(7), base);
      }
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.scheduledDate,
            displayLabel: 'план ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    // 1c. Explicit scheduled start ("с ...")
    for (final m in _fromMonthRe.allMatches(input)) {
      final date =
          _parseNamedMonthDate(m.group(1)!, m.group(2)!, m.group(3), base);
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.scheduledDate,
            displayLabel: 'план ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    for (final m in _fromRe.allMatches(input)) {
      LocalDate? date;
      if (m.group(1) != null) {
        date = _parseRelativeKeyword(m.group(1)!, base);
      } else if (m.group(2) != null) {
        final wd = _weekdayMap[m.group(2)!.toLowerCase()];
        if (wd != null) date = _nextWeekday(base, wd);
      } else if (m.group(3) != null && m.group(4) != null) {
        final n = int.tryParse(m.group(3)!);
        if (n != null && n >= 0) {
          final unit = m.group(4)!.toLowerCase();
          date = unit.startsWith('нед') ? base.addWeeks(n) : base.addDays(n);
        }
      } else if (m.group(5) != null && m.group(6) != null) {
        date = _parseDdMm(m.group(5)!, m.group(6)!, m.group(7), base);
      }
      if (date != null) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.scheduledDate,
            displayLabel: 'план ${date.formatRelativeRussian(relativeTo: base)}',
            value: date,
          ),
        );
      }
    }

    // 2. Flags (!важно, !!срочно)
    for (final m in _urgentFlagRe.allMatches(input)) {
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(1)!,
          kind: QuickTokenKind.urgent,
          displayLabel: 'Срочно',
          value: true,
        ),
      );
    }
    for (final m in _importantFlagRe.allMatches(input)) {
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(1)!,
          kind: QuickTokenKind.important,
          displayLabel: 'Важно',
          value: true,
        ),
      );
    }

    // 3. Tags (#тег)
    for (final m in _tagRe.allMatches(input)) {
      final tag = m.group(1)!;
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(0)!,
          kind: QuickTokenKind.tag,
          displayLabel: '#$tag',
          value: tag,
        ),
      );
    }

    // 4. Projects (@"Name", known multi-word @Name, or single @Word)
    for (final m in _quotedProjectRe.allMatches(input)) {
      final proj = m.group(1)!.trim();
      if (proj.isNotEmpty) {
        tryAddSpan(
          ParsedTokenSpan(
            start: m.start,
            end: m.end,
            rawText: m.group(0)!,
            kind: QuickTokenKind.project,
            displayLabel: '@$proj',
            value: proj,
          ),
        );
      }
    }
    if (knownProjectNames.isNotEmpty) {
      final sortedNames = List<String>.from(knownProjectNames)
        ..sort((a, b) => b.length.compareTo(a.length));
      final lowerInput = input.toLowerCase();
      for (final name in sortedNames) {
        if (name.trim().isEmpty) continue;
        final needle = '@${name.toLowerCase()}';
        var searchFrom = 0;
        while (true) {
          final idx = lowerInput.indexOf(needle, searchFrom);
          if (idx < 0) break;
          final end = idx + needle.length;
          final validStart = idx == 0 || input[idx - 1].trim().isEmpty;
          final validEnd = end == input.length || input[end].trim().isEmpty;
          if (validStart && validEnd) {
            tryAddSpan(
              ParsedTokenSpan(
                start: idx,
                end: end,
                rawText: input.substring(idx, end),
                kind: QuickTokenKind.project,
                displayLabel: '@$name',
                value: name,
              ),
            );
          }
          searchFrom = end;
        }
      }
    }
    for (final m in _wordProjectRe.allMatches(input)) {
      final proj = m.group(1)!;
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(0)!,
          kind: QuickTokenKind.project,
          displayLabel: '@$proj',
          value: proj,
        ),
      );
    }

    // 5. Collect standalone date candidates (before bare hours so "в 9 декабря" wins!)
    final standaloneDates = <_RawDateCandidate>[];

    bool dateOverlaps(int start, int end) {
      if (overlaps(start, end)) return true;
      for (final d in standaloneDates) {
        if (start < d.end && end > d.start) return true;
      }
      return false;
    }

    void addStandaloneDate(int start, int end, String rawText, LocalDate date) {
      if (ignoredTokenStarts.contains(start)) return;
      if (dateOverlaps(start, end)) return;
      standaloneDates.add(
        _RawDateCandidate(start: start, end: end, rawText: rawText, date: date),
      );
    }

    for (final m in _monthDateRe.allMatches(input)) {
      final date = _parseNamedMonthDate(m.group(1)!, m.group(2)!, m.group(3), base);
      if (date != null) {
        addStandaloneDate(m.start, m.end, m.group(0)!, date);
      }
    }
    for (final m in _relWordDateRe.allMatches(input)) {
      final date = _parseRelativeKeyword(m.group(1)!, base);
      if (date != null) {
        addStandaloneDate(m.start, m.end, m.group(0)!, date);
      }
    }
    for (final m in _inNDateRe.allMatches(input)) {
      final n = int.tryParse(m.group(1)!);
      if (n != null && n >= 0) {
        final unit = m.group(2)!.toLowerCase();
        final date = unit.startsWith('нед') ? base.addWeeks(n) : base.addDays(n);
        addStandaloneDate(m.start, m.end, m.group(0)!, date);
      }
    }
    for (final m in _inSingleDateRe.allMatches(input)) {
      final unit = m.group(1)!.toLowerCase();
      final date = unit == 'неделю' ? base.addWeeks(1) : base.addDays(1);
      addStandaloneDate(m.start, m.end, m.group(0)!, date);
    }
    for (final m in _weekdayDateRe.allMatches(input)) {
      final wd = _weekdayMap[m.group(1)!.toLowerCase()];
      if (wd != null) {
        addStandaloneDate(m.start, m.end, m.group(0)!, _nextWeekday(base, wd));
      }
    }
    for (final m in _ddmmDateRe.allMatches(input)) {
      final date = _parseDdMm(m.group(1)!, m.group(2)!, m.group(3), base);
      if (date != null) {
        addStandaloneDate(m.start, m.end, m.group(0)!, date);
      }
    }

    standaloneDates.sort((a, b) => a.start.compareTo(b.start));

    // 6. Time (HH:mm or "в/на/до/к HH:mm", then bare "в/на/до/к H" / "HH")
    for (final m in _timeRe.allMatches(input)) {
      if (dateOverlaps(m.start, m.end)) continue;
      final prep = m.group(1)?.toLowerCase();
      final h = int.parse(m.group(2)!).toString().padLeft(2, '0');
      final min = m.group(3)!;
      final formatted = '$h:$min';
      final label = (prep == 'до' || prep == 'к') ? '$prep $formatted' : formatted;
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(0)!,
          kind: QuickTokenKind.scheduledTime,
          displayLabel: label,
          value: formatted,
        ),
      );
    }
    for (final m in _bareHourRe.allMatches(input)) {
      if (dateOverlaps(m.start, m.end)) continue;
      final prep = m.group(1)!.toLowerCase();
      final h = int.parse(m.group(2)!).toString().padLeft(2, '0');
      final formatted = '$h:00';
      final label = (prep == 'до' || prep == 'к') ? '$prep $formatted' : formatted;
      tryAddSpan(
        ParsedTokenSpan(
          start: m.start,
          end: m.end,
          rawText: m.group(0)!,
          kind: QuickTokenKind.scheduledTime,
          displayLabel: label,
          value: formatted,
        ),
      );
    }

    // 7. Determine event keyword (only active when at least one date is present)
    final hasExplicitDeadline =
        spans.any((s) => s.kind == QuickTokenKind.deadline);
    final hasAnyDate = hasExplicitDeadline ||
        spans.any((s) => s.kind == QuickTokenKind.scheduledDate) ||
        standaloneDates.isNotEmpty;

    var hasEventToken = false;
    if (hasAnyDate) {
      for (final m in _eventFlagRe.allMatches(input)) {
        if (!ignoredTokenStarts.contains(m.start) &&
            !dateOverlaps(m.start, m.end)) {
          spans.add(
            ParsedTokenSpan(
              start: m.start,
              end: m.end,
              rawText: m.group(1)!,
              kind: QuickTokenKind.event,
              displayLabel: 'Событие',
              value: true,
            ),
          );
          hasEventToken = true;
        }
      }
    }

    // 8. Assign standalone dates:
    // - By default standalone dates go to deadline ("до ..."), UNLESS:
    //   a) explicit "до ..." deadline already exists -> standalone date becomes scheduledDate, or
    //   b) "ивент"/"событие" keyword is active -> standalone date becomes event scheduledDate.
    var deadlineAssigned = hasExplicitDeadline;
    for (final d in standaloneDates) {
      if (!deadlineAssigned && !hasEventToken) {
        deadlineAssigned = true;
        tryAddSpan(
          ParsedTokenSpan(
            start: d.start,
            end: d.end,
            rawText: d.rawText,
            kind: QuickTokenKind.deadline,
            displayLabel: 'до ${d.date.formatRelativeRussian(relativeTo: base)}',
            value: d.date,
          ),
        );
      } else {
        tryAddSpan(
          ParsedTokenSpan(
            start: d.start,
            end: d.end,
            rawText: d.rawText,
            kind: QuickTokenKind.scheduledDate,
            displayLabel: d.date.formatRelativeRussian(relativeTo: base),
            value: d.date,
          ),
        );
      }
    }

    spans.sort((a, b) => a.start.compareTo(b.start));

    // Extract clean title by removing matched spans.
    final titleBuf = StringBuffer();
    var cursor = 0;
    for (final s in spans) {
      if (s.start > cursor) {
        titleBuf.write(input.substring(cursor, s.start));
      }
      cursor = s.end;
    }
    if (cursor < input.length) {
      titleBuf.write(input.substring(cursor));
    }
    var cleanTitle =
        titleBuf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (spans.isNotEmpty && _onlyPunctuationRe.hasMatch(cleanTitle)) {
      cleanTitle = '';
    }

    LocalDate? scheduledDate;
    String? scheduledTime;
    LocalDate? deadline;
    var isImportant = false;
    var isUrgent = false;
    var isEvent = false;
    final tags = <String>[];
    String? projectName;

    for (final s in spans) {
      switch (s.kind) {
        case QuickTokenKind.scheduledDate:
          scheduledDate ??= s.value as LocalDate;
        case QuickTokenKind.deadline:
          deadline ??= s.value as LocalDate;
        case QuickTokenKind.scheduledTime:
          scheduledTime ??= s.value as String;
        case QuickTokenKind.important:
          isImportant = true;
        case QuickTokenKind.urgent:
          isUrgent = true;
        case QuickTokenKind.event:
          isEvent = true;
        case QuickTokenKind.tag:
          final t = s.value as String;
          if (!tags.any((existing) => existing.toLowerCase() == t.toLowerCase())) {
            tags.add(t);
          }
        case QuickTokenKind.project:
          projectName ??= s.value as String;
      }
    }

    if (isEvent && scheduledDate == null && deadline != null) {
      scheduledDate = deadline;
      deadline = null;
    }

    return QuickCaptureParseResult(
      cleanTitle: cleanTitle,
      scheduledDate: scheduledDate,
      scheduledTime: scheduledTime,
      deadline: deadline,
      isImportant: isImportant,
      isUrgent: isUrgent,
      isEvent: isEvent,
      tags: tags,
      projectName: projectName,
      tokens: spans,
    );
  }

  static LocalDate? _parseRelativeKeyword(String word, LocalDate base) {
    final normalized = word.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    return switch (normalized) {
      'сегодня' => base,
      'завтра' => base.addDays(1),
      'послезавтра' || 'после завтра' => base.addDays(2),
      _ => null,
    };
  }

  static LocalDate _nextWeekday(LocalDate base, int targetWeekday) {
    var diff = (targetWeekday - base.weekday) % 7;
    if (diff <= 0) diff += 7;
    return base.addDays(diff);
  }

  static LocalDate? _parseMonthWithAnchor(
    String dayRaw,
    String monthWord,
    String? yearRaw, {
    required LocalDate anchor,
  }) {
    final day = int.tryParse(dayRaw);
    final month = _monthMap[monthWord.toLowerCase()];
    if (day == null || month == null) return null;

    int year;
    if (yearRaw != null && yearRaw.isNotEmpty) {
      final parsedYear = int.tryParse(yearRaw);
      if (parsedYear == null) return null;
      year = parsedYear;
    } else {
      year = anchor.year;
    }

    try {
      var candidate = LocalDate(year, month, day);
      if (yearRaw == null && candidate < anchor) {
        candidate = LocalDate(anchor.year + 1, month, day);
      }
      return candidate;
    } on ArgumentError {
      return null;
    }
  }

  static LocalDate? _parseNamedMonthDate(
    String dayRaw,
    String monthWord,
    String? yearRaw,
    LocalDate base,
  ) =>
      _parseMonthWithAnchor(dayRaw, monthWord, yearRaw, anchor: base);

  static LocalDate? _parseDdMm(
    String dayRaw,
    String monthRaw,
    String? yearRaw,
    LocalDate base,
  ) {
    final day = int.tryParse(dayRaw);
    final month = int.tryParse(monthRaw);
    if (day == null || month == null) return null;

    int year;
    if (yearRaw != null && yearRaw.isNotEmpty) {
      final parsedYear = int.tryParse(yearRaw);
      if (parsedYear == null) return null;
      year = parsedYear < 100 ? 2000 + parsedYear : parsedYear;
    } else {
      year = base.year;
    }

    try {
      var candidate = LocalDate(year, month, day);
      if (yearRaw == null && candidate < base) {
        candidate = LocalDate(base.year + 1, month, day);
      }
      return candidate;
    } on ArgumentError {
      return null;
    }
  }
}
