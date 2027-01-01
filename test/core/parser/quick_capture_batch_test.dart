import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/parser/quick_capture_batch.dart';

void main() {
  final today = LocalDate(2026, 5, 10);
  const projects = <CaptureProjectRef>[
    CaptureProjectRef(
      id: 'p-1',
      name: 'проект',
      areaId: 'a-work',
      colorToken: 'slate_blue',
      canCreate: true,
    ),
    CaptureProjectRef(
      id: 'p-2',
      name: 'Новый сайт',
      areaId: 'a-work',
      colorToken: 'sage',
      canCreate: true,
    ),
    CaptureProjectRef(
      id: 'p-readonly',
      name: 'Закрытый',
      areaId: 'a-work',
      canCreate: false,
    ),
  ];

  const tags = <CaptureTagRef>[
    CaptureTagRef(id: 't-1', name: 'срочно', colorToken: 'crimson'),
    CaptureTagRef(id: 't-2', name: 'печать', colorToken: 'amber'),
    CaptureTagRef(id: 't-3', name: 'срок', colorToken: 'teal'),
  ];

  group('RussianQuickCaptureBatchParser', () {
    test('parses §1 multi-line batch example with exact inheritance', () {
      const raw = '''
завтра
тест в 12
тест1 в 15
после завтра @проект #срочно
Утвердить макет в 16 #печать''';

      final plan = RussianQuickCaptureBatchParser.parseBatch(
        raw,
        relativeTo: today,
        projects: projects,
      );

      expect(plan.headers.length, 2);
      expect(plan.totalTaskCount, 3);
      expect(plan.validTaskCount, 3);
      expect(plan.hasBlockingErrors, isFalse);

      final items = plan.taskItems;
      expect(items[0].title, 'тест');
      expect(items[0].deadline, today.addDays(1));
      expect(items[0].scheduledTime, '12:00');
      expect(items[0].projectId, isNull);
      expect(items[0].tags, isEmpty);

      expect(items[1].title, 'тест1');
      expect(items[1].deadline, today.addDays(1));
      expect(items[1].scheduledTime, '15:00');
      expect(items[1].projectId, isNull);
      expect(items[1].tags, isEmpty);

      expect(items[2].title, 'Утвердить макет');
      expect(items[2].deadline, today.addDays(2));
      expect(items[2].scheduledTime, '16:00');
      expect(items[2].projectId, 'p-1');
      expect(items[2].projectName, 'проект');
      expect(items[2].areaId, 'a-work');
      expect(items[2].tags, containsAll(<String>['срочно', 'печать']));
    });

    test('normalizes CRLF and CR line breaks cleanly', () {
      const raw = 'завтра\r\nпервая\rвторая';
      final plan = RussianQuickCaptureBatchParser.parseBatch(
        raw,
        relativeTo: today,
        projects: projects,
      );

      expect(plan.normalizedText, 'завтра\nпервая\nвторая');
      expect(plan.totalTaskCount, 2);
      expect(plan.taskItems[0].title, 'первая');
      expect(plan.taskItems[0].deadline, today.addDays(1));
      expect(plan.taskItems[1].title, 'вторая');
      expect(plan.taskItems[1].deadline, today.addDays(1));
    });

    test('handles backslash literal escape without creating header', () {
      const raw = '\\завтра\nобычная';
      final plan = RussianQuickCaptureBatchParser.parseBatch(
        raw,
        relativeTo: today,
        projects: projects,
      );

      expect(plan.headers, isEmpty);
      expect(plan.totalTaskCount, 2);
      expect(plan.taskItems[0].kind, CaptureLineKind.literalTask);
      expect(plan.taskItems[0].title, 'завтра');
      expect(plan.taskItems[0].deadline, isNull);
    });

    test('flags empty metadata-only header with warning', () {
      const raw = 'завтра\n@проект #срочно\nзадача';
      final plan = RussianQuickCaptureBatchParser.parseBatch(
        raw,
        relativeTo: today,
        projects: projects,
      );

      expect(plan.headers.length, 2);
      expect(plan.headers[0].hasNoTasks, isTrue);
      expect(plan.headers[0].issues, isNotEmpty);
      expect(plan.headers[0].hasBlockingError, isFalse);
      expect(plan.headers[1].taskCount, 1);
      expect(plan.totalTaskCount, 1);
    });

    test('matches cursor tokens, filters read-only projects, and applies suggestions', () {
      const text = 'Созвон @про';
      final match = RussianQuickCaptureBatchParser.matchCursorToken(
        text,
        text.length,
      );
      expect(match, isNotNull);
      expect(match!.kind, CaptureSuggestionKind.project);
      expect(match.query, 'про');

      final suggestions = RussianQuickCaptureBatchParser.buildSuggestions(
        match: match,
        projects: projects,
        tags: tags,
      );
      expect(suggestions.map((s) => s.label), <String>['@проект']);

      // Read-only project must never appear in suggestions
      final lockedMatch = RussianQuickCaptureBatchParser.matchCursorToken(
        'Задача @Закр',
        'Задача @Закр'.length,
      );
      expect(
        RussianQuickCaptureBatchParser.buildSuggestions(
          match: lockedMatch!,
          projects: projects,
          tags: tags,
        ),
        isEmpty,
      );

      // Quoted multi-word project suggestion wraps in quotes
      final quotedMatch = RussianQuickCaptureBatchParser.matchCursorToken(
        'Задача @"Новый',
        'Задача @"Новый'.length,
      );
      final quotedSuggestions = RussianQuickCaptureBatchParser.buildSuggestions(
        match: quotedMatch!,
        projects: projects,
        tags: tags,
      );
      expect(quotedSuggestions.first.insertText, '@"Новый сайт" ');

      final applied = RussianQuickCaptureBatchParser.applySuggestion(
        text: text,
        match: match,
        suggestion: suggestions.first,
      );
      expect(applied.text, 'Созвон @проект ');
      expect(applied.cursorOffset, applied.text.length);

      // Tag suggestion offers Создать #тег for new valid tag names
      final newTagMatch = RussianQuickCaptureBatchParser.matchCursorToken(
        'Дело #финансы',
        'Дело #финансы'.length,
      );
      final newTagSuggestions = RussianQuickCaptureBatchParser.buildSuggestions(
        match: newTagMatch!,
        projects: projects,
        tags: tags,
      );
      expect(newTagSuggestions.first.isCreateNew, isTrue);
      expect(newTagSuggestions.first.label, 'Создать #финансы');
    });

    test('parses до/к time expressions without hijacking dates and treats metadata-only lines as headers', () {
      // "до 12" -> time 12:00, "до 12:30" -> 12:30, "к 12" -> 12:00
      final p1 = RussianQuickCaptureBatchParser.parseBatch(
        'Созвон до 12\nОтчёт до 12:30\nВстреча к 12\nРелиз до 12 мая',
        relativeTo: today,
        projects: projects,
      );
      expect(p1.totalTaskCount, 4);
      expect(p1.taskItems[0].title, 'Созвон');
      expect(p1.taskItems[0].scheduledTime, '12:00');
      expect(p1.taskItems[1].title, 'Отчёт');
      expect(p1.taskItems[1].scheduledTime, '12:30');
      expect(p1.taskItems[2].title, 'Встреча');
      expect(p1.taskItems[2].scheduledTime, '12:00');
      expect(p1.taskItems[3].title, 'Релиз');
      expect(p1.taskItems[3].deadline, LocalDate(2026, 5, 12));
      expect(p1.taskItems[3].scheduledTime, isNull);

      // Metadata-only lines (incl. stray punctuation and trailing blank lines) are headers, 0 tasks
      for (final headerOnly in <String>[
        'завтра до 12',
        '@проект #срочно:',
        '#срочно\n\n',
        'до 12\n\n',
      ]) {
        final plan = RussianQuickCaptureBatchParser.parseBatch(
          headerOnly,
          relativeTo: today,
          projects: projects,
        );
        expect(plan.totalTaskCount, 0, reason: 'Failed for "$headerOnly"');
        expect(plan.headers.length, 1, reason: 'Expected header for "$headerOnly"');
      }
    });
  });
}
