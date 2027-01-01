import '../date/local_date.dart';
import 'russian_quick_capture_parser.dart';

/// Origin context supplied to the unified Quick Capture dialog (§1).
class CaptureContext {
  final LocalDate? scheduledDate;
  final LocalDate? deadline;
  final String? areaId;
  final String? areaName;
  final String? projectId;
  final String? projectName;
  final String? sectionId;
  final String? sectionName;
  final String? status;
  final String source;

  const CaptureContext({
    this.scheduledDate,
    this.deadline,
    this.areaId,
    this.areaName,
    this.projectId,
    this.projectName,
    this.sectionId,
    this.sectionName,
    this.status,
    this.source = 'shell',
  });

  bool get hasAnyDefault =>
      scheduledDate != null ||
      deadline != null ||
      areaId != null ||
      projectId != null ||
      sectionId != null ||
      (status != null && status != 'todo');

  CaptureContext copyWith({
    LocalDate? scheduledDate,
    bool clearScheduledDate = false,
    LocalDate? deadline,
    bool clearDeadline = false,
    String? areaId,
    bool clearAreaId = false,
    String? areaName,
    bool clearAreaName = false,
    String? projectId,
    bool clearProjectId = false,
    String? projectName,
    bool clearProjectName = false,
    String? sectionId,
    bool clearSectionId = false,
    String? sectionName,
    bool clearSectionName = false,
    String? status,
    bool clearStatus = false,
    String? source,
  }) {
    return CaptureContext(
      scheduledDate:
          clearScheduledDate ? null : (scheduledDate ?? this.scheduledDate),
      deadline: clearDeadline ? null : (deadline ?? this.deadline),
      areaId: clearAreaId ? null : (areaId ?? this.areaId),
      areaName: clearAreaName ? null : (areaName ?? this.areaName),
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      projectName: clearProjectName ? null : (projectName ?? this.projectName),
      sectionId: clearSectionId ? null : (sectionId ?? this.sectionId),
      sectionName: clearSectionName ? null : (sectionName ?? this.sectionName),
      status: clearStatus ? null : (status ?? this.status),
      source: source ?? this.source,
    );
  }

  /// Clears project and its linked section & project-derived area (§1 pill rule).
  CaptureContext clearProjectScope() => copyWith(
        clearProjectId: true,
        clearProjectName: true,
        clearSectionId: true,
        clearSectionName: true,
        clearAreaId: true,
        clearAreaName: true,
      );
}

/// Result returned by Quick Capture on close/commit (§1).
class CaptureResult {
  final List<String> createdTaskIds;
  final List<int> failedLineNumbers;
  final Map<int, String> errorsByLine;
  final bool deferredSync;
  final String? message;

  const CaptureResult({
    this.createdTaskIds = const <String>[],
    this.failedLineNumbers = const <int>[],
    this.errorsByLine = const <int, String>{},
    this.deferredSync = false,
    this.message,
  });

  static const CaptureResult cancelled = CaptureResult();

  bool get hasCreated => createdTaskIds.isNotEmpty;
  bool get hasPartialFailure =>
      createdTaskIds.isNotEmpty && failedLineNumbers.isNotEmpty;
}

/// Lightweight project reference for batch parsing & autocomplete.
class CaptureProjectRef {
  final String id;
  final String name;
  final String? areaId;
  final String? colorToken;
  final bool canCreate;

  const CaptureProjectRef({
    required this.id,
    required this.name,
    this.areaId,
    this.colorToken,
    this.canCreate = true,
  });
}

/// Lightweight section reference for batch parsing validation.
class CaptureSectionRef {
  final String id;
  final String projectId;
  final String name;

  const CaptureSectionRef({
    required this.id,
    required this.projectId,
    required this.name,
  });
}

/// Lightweight tag reference for autocomplete.
class CaptureTagRef {
  final String id;
  final String name;
  final String? colorToken;

  const CaptureTagRef({
    required this.id,
    required this.name,
    this.colorToken,
  });
}

enum CaptureIssueSeverity { warning, error }

class CaptureLineIssue {
  final CaptureIssueSeverity severity;
  final String code;
  final String messageRu;
  final int lineNumber;

  const CaptureLineIssue({
    required this.severity,
    required this.code,
    required this.messageRu,
    required this.lineNumber,
  });

  bool get isBlocking => severity == CaptureIssueSeverity.error;
}

enum CaptureLineKind { blank, header, task, literalTask }

enum CaptureFieldSource { inherited, local }

/// Resolved group header created by a metadata-only line.
class CaptureHeaderGroup {
  final int lineNumber;
  final String rawText;
  final int startOffset;
  final int endOffset;
  final QuickCaptureParseResult parseResult;
  final LocalDate? resolvedScheduledDate;
  final LocalDate? resolvedDeadline;
  final String? resolvedScheduledTime;
  final String? resolvedProjectId;
  final String? resolvedProjectName;
  final String? resolvedSectionId;
  final String? resolvedSectionName;
  final String? resolvedAreaId;
  final List<String> resolvedTags;
  final bool isImportant;
  final bool isUrgent;
  final bool isEvent;
  final int taskCount;
  final List<CaptureLineIssue> issues;

  const CaptureHeaderGroup({
    required this.lineNumber,
    required this.rawText,
    required this.startOffset,
    required this.endOffset,
    required this.parseResult,
    required this.resolvedScheduledDate,
    required this.resolvedDeadline,
    required this.resolvedScheduledTime,
    required this.resolvedProjectId,
    required this.resolvedProjectName,
    required this.resolvedSectionId,
    required this.resolvedSectionName,
    required this.resolvedAreaId,
    required this.resolvedTags,
    required this.isImportant,
    required this.isUrgent,
    required this.isEvent,
    required this.taskCount,
    required this.issues,
  });

  bool get hasNoTasks => taskCount == 0;
  bool get hasBlockingError => issues.any((i) => i.isBlocking);
}

/// One logical line from a Quick Capture batch input.
class CaptureLineItem {
  final int lineNumber;
  final String rawText;
  final int startOffset;
  final int endOffset;
  final CaptureLineKind kind;
  final int? groupIndex;
  final int? headerLineNumber;
  final String title;
  final QuickCaptureParseResult? parseResult;
  final LocalDate? scheduledDate;
  final String? scheduledTime;
  final LocalDate? deadline;
  final String? areaId;
  final String? projectId;
  final String? projectName;
  final String? sectionId;
  final String? sectionName;
  final String status;
  final bool isImportant;
  final bool isUrgent;
  final bool isEvent;
  final List<String> tags;
  final Set<String> inheritedFields;
  final Set<String> localFields;
  final List<CaptureLineIssue> issues;

  const CaptureLineItem({
    required this.lineNumber,
    required this.rawText,
    required this.startOffset,
    required this.endOffset,
    required this.kind,
    this.groupIndex,
    this.headerLineNumber,
    required this.title,
    this.parseResult,
    this.scheduledDate,
    this.scheduledTime,
    this.deadline,
    this.areaId,
    this.projectId,
    this.projectName,
    this.sectionId,
    this.sectionName,
    this.status = 'todo',
    this.isImportant = false,
    this.isUrgent = false,
    this.isEvent = false,
    this.tags = const <String>[],
    this.inheritedFields = const <String>{},
    this.localFields = const <String>{},
    this.issues = const <CaptureLineIssue>[],
  });

  bool get isTask =>
      kind == CaptureLineKind.task || kind == CaptureLineKind.literalTask;
  bool get hasBlockingError => issues.any((i) => i.isBlocking);
  bool get canCommit => isTask && title.trim().isNotEmpty && !hasBlockingError;
}

/// Complete batch parse output for preview & submission (§1).
class CaptureBatchPlan {
  final String normalizedText;
  final LocalDate referenceDate;
  final CaptureContext context;
  final List<CaptureLineItem> lines;
  final List<CaptureHeaderGroup> headers;
  final int generation;

  const CaptureBatchPlan({
    required this.normalizedText,
    required this.referenceDate,
    required this.context,
    required this.lines,
    required this.headers,
    this.generation = 0,
  });

  bool get isSingleMode => lines.length <= 1;

  List<CaptureLineItem> get taskItems =>
      lines.where((l) => l.isTask).toList(growable: false);

  int get validTaskCount => taskItems.where((l) => l.canCommit).length;

  int get totalTaskCount => taskItems.length;

  bool get hasBlockingErrors =>
      lines.any((l) => l.hasBlockingError) ||
      headers.any((h) => h.hasBlockingError);

  bool get canSubmit => totalTaskCount > 0 && !hasBlockingErrors;

  String get submitLabel =>
      totalTaskCount <= 1 ? 'Создать' : 'Создать $totalTaskCount';

  /// Maps a normalized LF offset back to the original raw text offset.
  static ({String normalized, List<int> toOriginalOffsets}) normalizeLineBreaks(
    String raw,
  ) {
    final buf = StringBuffer();
    final offsets = <int>[];
    var i = 0;
    while (i < raw.length) {
      final code = raw.codeUnitAt(i);
      if (code == 0x0D) {
        // CR or CRLF -> LF
        offsets.add(i);
        buf.write('\n');
        if (i + 1 < raw.length && raw.codeUnitAt(i + 1) == 0x0A) {
          i += 2;
        } else {
          i += 1;
        }
      } else {
        offsets.add(i);
        buf.writeCharCode(code);
        i += 1;
      }
    }
    offsets.add(raw.length);
    return (normalized: buf.toString(), toOriginalOffsets: offsets);
  }
}

enum CaptureSuggestionKind { project, tag }

class CaptureTokenMatch {
  final CaptureSuggestionKind kind;
  final int start;
  final int end;
  final String query;
  final String rawText;
  final bool quoted;

  const CaptureTokenMatch({
    required this.kind,
    required this.start,
    required this.end,
    required this.query,
    required this.rawText,
    this.quoted = false,
  });
}

class CaptureSuggestion {
  final CaptureSuggestionKind kind;
  final String label;
  final String insertText;
  final String? id;
  final String? colorToken;
  final bool isCreateNew;

  const CaptureSuggestion({
    required this.kind,
    required this.label,
    required this.insertText,
    this.id,
    this.colorToken,
    this.isCreateNew = false,
  });
}

/// Multi-line batch & autocomplete parser built on top of [RussianQuickCaptureParser].
abstract final class RussianQuickCaptureBatchParser {
  static final RegExp _validTagNameRe =
      RegExp(r'^[A-Za-zА-Яа-яЁё0-9_-]+$', unicode: true);

  static CaptureBatchPlan parseBatch(
    String rawInput, {
    CaptureContext context = const CaptureContext(),
    LocalDate? relativeTo,
    List<CaptureProjectRef> projects = const <CaptureProjectRef>[],
    List<CaptureSectionRef> sections = const <CaptureSectionRef>[],
    int generation = 0,
  }) {
    final refDate = relativeTo ?? LocalDate.today();
    final norm = CaptureBatchPlan.normalizeLineBreaks(rawInput);
    final normalized = norm.normalized;
    final rawLines = normalized.split('\n');
    final isSingleLine = rawLines.length <= 1;
    final knownProjectNames = projects.map((p) => p.name).toList(growable: false);
    final sectionsById = <String, CaptureSectionRef>{
      for (final s in sections) s.id: s,
    };
    final projectsById = <String, CaptureProjectRef>{
      for (final p in projects) p.id: p,
    };

    final baseStatus =
        (context.status != null && context.status!.trim().isNotEmpty)
            ? context.status!.trim()
            : 'todo';
    final isBaseStatusClosed =
        baseStatus == 'done' || baseStatus == 'cancelled';

    final lineItems = <CaptureLineItem>[];
    final headers = <CaptureHeaderGroup>[];

    _HeaderState? activeHeader;
    var activeGroupIndex = -1;
    final taskCountsByGroup = <int, int>{};

    var cursor = 0;
    for (var i = 0; i < rawLines.length; i++) {
      final lineText = rawLines[i];
      final lineNumber = i + 1;
      final startOffset = cursor;
      final endOffset = cursor + lineText.length;
      cursor = endOffset + 1;

      if (lineText.trim().isEmpty) {
        lineItems.add(
          CaptureLineItem(
            lineNumber: lineNumber,
            rawText: lineText,
            startOffset: startOffset,
            endOffset: endOffset,
            kind: CaptureLineKind.blank,
            groupIndex: activeGroupIndex >= 0 ? activeGroupIndex : null,
            title: '',
          ),
        );
        continue;
      }

      // Literal escape prefix: leading backslash strips only that prefix and
      // skips all token extraction for this line.
      final trimmedStart = lineText.trimLeft();
      if (trimmedStart.startsWith(r'\')) {
        final escapedTitle = trimmedStart.substring(1).trim();
        final resolved = _resolveTaskFromSources(
          base: context,
          baseStatus: baseStatus,
          header: activeHeader,
          line: null,
          projectsById: projectsById,
          sectionsById: sectionsById,
          lineNumber: lineNumber,
          isBaseStatusClosed: isBaseStatusClosed,
        );
        final groupIdx = activeGroupIndex >= 0 ? activeGroupIndex : null;
        if (groupIdx != null) {
          taskCountsByGroup[groupIdx] = (taskCountsByGroup[groupIdx] ?? 0) + 1;
        }
        lineItems.add(
          CaptureLineItem(
            lineNumber: lineNumber,
            rawText: lineText,
            startOffset: startOffset,
            endOffset: endOffset,
            kind: CaptureLineKind.literalTask,
            groupIndex: groupIdx,
            headerLineNumber: activeHeader?.lineNumber,
            title: escapedTitle,
            scheduledDate: resolved.scheduledDate,
            scheduledTime: resolved.scheduledTime,
            deadline: resolved.deadline,
            areaId: resolved.areaId,
            projectId: resolved.projectId,
            projectName: resolved.projectName,
            sectionId: resolved.sectionId,
            sectionName: resolved.sectionName,
            status: baseStatus,
            isImportant: resolved.isImportant,
            isUrgent: resolved.isUrgent,
            isEvent: resolved.isEvent,
            tags: resolved.tags,
            inheritedFields: resolved.inheritedFields,
            localFields: const <String>{},
            issues: resolved.issues,
          ),
        );
        continue;
      }

      final parsed = RussianQuickCaptureParser.parse(
        lineText,
        relativeTo: refDate,
        knownProjectNames: knownProjectNames,
      );

      final isMetadataOnly = parsed.cleanTitle.isEmpty && parsed.hasMetadata;
      final projectMatch = _matchProject(parsed.projectName, projects);
      final lineIssues = <CaptureLineIssue>[];
      if (parsed.projectName != null) {
        if (projectMatch.kind == _ProjectMatchKind.none) {
          lineIssues.add(
            CaptureLineIssue(
              severity: CaptureIssueSeverity.error,
              code: 'project_not_found',
              messageRu: 'Проект «${parsed.projectName}» не найден',
              lineNumber: lineNumber,
            ),
          );
        } else if (projectMatch.kind == _ProjectMatchKind.ambiguous) {
          final names = projectMatch.candidates.map((p) => p.name).join(', ');
          lineIssues.add(
            CaptureLineIssue(
              severity: CaptureIssueSeverity.error,
              code: 'project_ambiguous',
              messageRu: 'Найдено несколько проектов: $names',
              lineNumber: lineNumber,
            ),
          );
        } else if (projectMatch.project != null &&
            !projectMatch.project!.canCreate) {
          lineIssues.add(
            CaptureLineIssue(
              severity: CaptureIssueSeverity.error,
              code: 'project_forbidden',
              messageRu:
                  'Нет права «Создаёт» в проекте «${projectMatch.project!.name}»',
              lineNumber: lineNumber,
            ),
          );
        }
      }

      // Contradictory range validation (scheduledDate > deadline)
      if (parsed.scheduledDate != null &&
          parsed.deadline != null &&
          parsed.scheduledDate! > parsed.deadline!) {
        lineIssues.add(
          CaptureLineIssue(
            severity: CaptureIssueSeverity.error,
            code: 'invalid_date_range',
            messageRu: 'Дата плана позже дедлайна',
            lineNumber: lineNumber,
          ),
        );
      }

      if (isMetadataOnly) {
        if (isSingleLine) {
          lineIssues.add(
            CaptureLineIssue(
              severity: CaptureIssueSeverity.error,
              code: 'missing_title_single',
              messageRu: 'Добавьте название или начните новую строку',
              lineNumber: lineNumber,
            ),
          );
        }

        // Each new header REPLACES the preceding header; base pills still apply.
        final headerState = _HeaderState.fromParsed(
          lineNumber: lineNumber,
          rawText: lineText,
          startOffset: startOffset,
          endOffset: endOffset,
          parsed: parsed,
          matchedProject: projectMatch.project,
          base: context,
          projectsById: projectsById,
          sectionsById: sectionsById,
          issues: lineIssues,
        );
        activeHeader = headerState;
        activeGroupIndex = headers.length;
        headers.add(headerState.toHeaderGroup(taskCount: 0));

        lineItems.add(
          CaptureLineItem(
            lineNumber: lineNumber,
            rawText: lineText,
            startOffset: startOffset,
            endOffset: endOffset,
            kind: CaptureLineKind.header,
            groupIndex: activeGroupIndex,
            headerLineNumber: lineNumber,
            title: '',
            parseResult: parsed,
            scheduledDate: headerState.resolvedScheduledDate,
            scheduledTime: headerState.resolvedScheduledTime,
            deadline: headerState.resolvedDeadline,
            areaId: headerState.resolvedAreaId,
            projectId: headerState.resolvedProjectId,
            projectName: headerState.resolvedProjectName,
            sectionId: headerState.resolvedSectionId,
            sectionName: headerState.resolvedSectionName,
            status: baseStatus,
            isImportant: headerState.isImportant,
            isUrgent: headerState.isUrgent,
            isEvent: headerState.isEvent,
            tags: headerState.resolvedTags,
            issues: lineIssues,
          ),
        );
        continue;
      }

      final resolved = _resolveTaskFromSources(
        base: context,
        baseStatus: baseStatus,
        header: activeHeader,
        line: _LineOverride(
          parsed: parsed,
          matchedProject: projectMatch.project,
          hasExplicitProjectToken: parsed.projectName != null,
        ),
        projectsById: projectsById,
        sectionsById: sectionsById,
        lineNumber: lineNumber,
        isBaseStatusClosed: isBaseStatusClosed,
      );

      final allIssues = <CaptureLineIssue>[
        ...lineIssues,
        ...resolved.issues,
      ];

      final groupIdx = activeGroupIndex >= 0 ? activeGroupIndex : null;
      if (groupIdx != null) {
        taskCountsByGroup[groupIdx] = (taskCountsByGroup[groupIdx] ?? 0) + 1;
      }

      lineItems.add(
        CaptureLineItem(
          lineNumber: lineNumber,
          rawText: lineText,
          startOffset: startOffset,
          endOffset: endOffset,
          kind: CaptureLineKind.task,
          groupIndex: groupIdx,
          headerLineNumber: activeHeader?.lineNumber,
          title: parsed.cleanTitle,
          parseResult: parsed,
          scheduledDate: resolved.scheduledDate,
          scheduledTime: resolved.scheduledTime,
          deadline: resolved.deadline,
          areaId: resolved.areaId,
          projectId: resolved.projectId,
          projectName: resolved.projectName,
          sectionId: resolved.sectionId,
          sectionName: resolved.sectionName,
          status: baseStatus,
          isImportant: resolved.isImportant,
          isUrgent: resolved.isUrgent,
          isEvent: resolved.isEvent,
          tags: resolved.tags,
          inheritedFields: resolved.inheritedFields,
          localFields: resolved.localFields,
          issues: allIssues,
        ),
      );
    }

    // Finalize headers with task counts and empty-header warnings.
    final finalizedHeaders = <CaptureHeaderGroup>[];
    for (var g = 0; g < headers.length; g++) {
      final h = headers[g];
      final count = taskCountsByGroup[g] ?? 0;
      final issues = <CaptureLineIssue>[
        ...h.issues,
        if (count == 0 && !isSingleLine)
          CaptureLineIssue(
            severity: CaptureIssueSeverity.warning,
            code: 'empty_header',
            messageRu: 'Нет задач под заголовком',
            lineNumber: h.lineNumber,
          ),
      ];
      finalizedHeaders.add(
        CaptureHeaderGroup(
          lineNumber: h.lineNumber,
          rawText: h.rawText,
          startOffset: h.startOffset,
          endOffset: h.endOffset,
          parseResult: h.parseResult,
          resolvedScheduledDate: h.resolvedScheduledDate,
          resolvedDeadline: h.resolvedDeadline,
          resolvedScheduledTime: h.resolvedScheduledTime,
          resolvedProjectId: h.resolvedProjectId,
          resolvedProjectName: h.resolvedProjectName,
          resolvedSectionId: h.resolvedSectionId,
          resolvedSectionName: h.resolvedSectionName,
          resolvedAreaId: h.resolvedAreaId,
          resolvedTags: h.resolvedTags,
          isImportant: h.isImportant,
          isUrgent: h.isUrgent,
          isEvent: h.isEvent,
          taskCount: count,
          issues: issues,
        ),
      );
    }

    return CaptureBatchPlan(
      normalizedText: normalized,
      referenceDate: refDate,
      context: context,
      lines: lineItems,
      headers: finalizedHeaders,
      generation: generation,
    );
  }

  /// Finds the `@project` (incl. quoted `@"..."`) or `#tag` token intersecting
  /// a collapsed caret at [cursorOffset] within the current logical line.
  static CaptureTokenMatch? matchCursorToken(
    String text,
    int cursorOffset,
  ) {
    if (cursorOffset < 0 || cursorOffset > text.length) return null;

    var lineStart = text.lastIndexOf('\n', cursorOffset == 0 ? 0 : cursorOffset - 1);
    lineStart = lineStart < 0 ? 0 : lineStart + 1;
    var lineEnd = text.indexOf('\n', cursorOffset);
    if (lineEnd < 0) lineEnd = text.length;
    if (cursorOffset < lineStart || cursorOffset > lineEnd) return null;

    final line = text.substring(lineStart, lineEnd);
    final localCursor = cursorOffset - lineStart;

    // 1. Check quoted project @"..."
    final quotedRe = RegExp(r'(?:^|(?<=\s))@"([^"\n]*)"?', unicode: true);
    for (final m in quotedRe.allMatches(line)) {
      if (localCursor > m.start && localCursor <= m.end) {
        final raw = m.group(0)!;
        final query = m.group(1) ?? '';
        return CaptureTokenMatch(
          kind: CaptureSuggestionKind.project,
          start: lineStart + m.start,
          end: lineStart + m.end,
          query: query,
          rawText: raw,
          quoted: true,
        );
      }
    }

    // 2. Check unquoted @project or #tag token
    final tokenRe =
        RegExp(r'(?:^|(?<=\s))([@#])([A-Za-zА-Яа-яЁё0-9_-]*)', unicode: true);
    for (final m in tokenRe.allMatches(line)) {
      if (localCursor > m.start && localCursor <= m.end) {
        final sigil = m.group(1)!;
        final query = m.group(2) ?? '';
        return CaptureTokenMatch(
          kind: sigil == '@'
              ? CaptureSuggestionKind.project
              : CaptureSuggestionKind.tag,
          start: lineStart + m.start,
          end: lineStart + m.end,
          query: query,
          rawText: m.group(0)!,
        );
      }
    }

    return null;
  }

  /// Builds ranked autocomplete suggestions for [match] (exact matches first).
  /// Never silently creates a project; offers `Создать #тег` for valid new tags.
  static List<CaptureSuggestion> buildSuggestions({
    required CaptureTokenMatch match,
    required List<CaptureProjectRef> projects,
    required List<CaptureTagRef> tags,
    int limit = 12,
  }) {
    final q = match.query.trim().toLowerCase();

    if (match.kind == CaptureSuggestionKind.project) {
      final accessible = projects.where((p) => p.canCreate).toList();
      final exact = <CaptureProjectRef>[];
      final prefix = <CaptureProjectRef>[];
      final contains = <CaptureProjectRef>[];

      for (final p in accessible) {
        final lower = p.name.toLowerCase();
        if (q.isEmpty) {
          prefix.add(p);
        } else if (lower == q) {
          exact.add(p);
        } else if (lower.startsWith(q)) {
          prefix.add(p);
        } else if (lower.contains(q)) {
          contains.add(p);
        }
      }

      final ordered = <CaptureProjectRef>[...exact, ...prefix, ...contains];
      return ordered.take(limit).map((p) {
        final needsQuotes = p.name.contains(RegExp(r'\s'));
        return CaptureSuggestion(
          kind: CaptureSuggestionKind.project,
          label: '@${p.name}',
          insertText: needsQuotes ? '@"${p.name}" ' : '@${p.name} ',
          id: p.id,
          colorToken: p.colorToken,
        );
      }).toList(growable: false);
    }

    // Tags
    final exact = <CaptureTagRef>[];
    final prefix = <CaptureTagRef>[];
    final contains = <CaptureTagRef>[];
    var hasExactMatch = false;

    for (final t in tags) {
      final lower = t.name.toLowerCase();
      if (q.isEmpty) {
        prefix.add(t);
      } else if (lower == q) {
        hasExactMatch = true;
        exact.add(t);
      } else if (lower.startsWith(q)) {
        prefix.add(t);
      } else if (lower.contains(q)) {
        contains.add(t);
      }
    }

    final result = <CaptureSuggestion>[
      for (final t in <CaptureTagRef>[...exact, ...prefix, ...contains])
        CaptureSuggestion(
          kind: CaptureSuggestionKind.tag,
          label: '#${t.name}',
          insertText: '#${t.name} ',
          id: t.id,
          colorToken: t.colorToken,
        ),
    ];

    final rawClean = match.query.trim();
    if (!hasExactMatch &&
        rawClean.isNotEmpty &&
        _validTagNameRe.hasMatch(rawClean)) {
      result.insert(
        0,
        CaptureSuggestion(
          kind: CaptureSuggestionKind.tag,
          label: 'Создать #$rawClean',
          insertText: '#$rawClean ',
          isCreateNew: true,
        ),
      );
    }

    return result.take(limit).toList(growable: false);
  }

  /// Replaces only [match] inside [text] and returns the updated string + caret offset.
  static ({String text, int cursorOffset}) applySuggestion({
    required String text,
    required CaptureTokenMatch match,
    required CaptureSuggestion suggestion,
  }) {
    final safeStart = match.start.clamp(0, text.length);
    final safeEnd = match.end.clamp(safeStart, text.length);
    final replacement = suggestion.insertText;
    final after = text.substring(safeEnd);
    final needsTrimLeadingSpace =
        replacement.endsWith(' ') && after.startsWith(' ');
    final finalReplacement = needsTrimLeadingSpace
        ? replacement.substring(0, replacement.length - 1)
        : replacement;
    final nextText =
        '${text.substring(0, safeStart)}$finalReplacement$after';
    final nextCursor = safeStart + replacement.length;
    return (
      text: nextText,
      cursorOffset: nextCursor.clamp(0, nextText.length),
    );
  }

  static _ProjectMatch _matchProject(
    String? rawName,
    List<CaptureProjectRef> projects,
  ) {
    if (rawName == null || rawName.trim().isEmpty) {
      return const _ProjectMatch.empty();
    }
    final needle = rawName.trim().toLowerCase();
    final exact = projects
        .where((p) => p.name.trim().toLowerCase() == needle)
        .toList(growable: false);
    if (exact.length == 1) {
      return _ProjectMatch.found(exact.first);
    }
    if (exact.length > 1) {
      return _ProjectMatch.ambiguous(exact);
    }
    final prefix = projects
        .where((p) => p.name.trim().toLowerCase().startsWith(needle))
        .toList(growable: false);
    if (prefix.length == 1) {
      return _ProjectMatch.found(prefix.first);
    }
    if (prefix.length > 1) {
      return _ProjectMatch.ambiguous(prefix);
    }
    return const _ProjectMatch.none();
  }

  static _ResolvedFields _resolveTaskFromSources({
    required CaptureContext base,
    required String baseStatus,
    required _HeaderState? header,
    required _LineOverride? line,
    required Map<String, CaptureProjectRef> projectsById,
    required Map<String, CaptureSectionRef> sectionsById,
    required int lineNumber,
    required bool isBaseStatusClosed,
  }) {
    final inherited = <String>{};
    final local = <String>{};
    final issues = <CaptureLineIssue>[];

    // Start from base context.
    var scheduledDate = base.scheduledDate;
    var deadline = base.deadline;
    String? scheduledTime;
    var projectId = base.projectId;
    var projectName = base.projectName;
    var sectionId = base.sectionId;
    var sectionName = base.sectionName;
    var areaId = base.areaId;
    var isImportant = false;
    var isUrgent = false;
    var isEvent = false;
    final tags = <String>[];

    if (scheduledDate != null) inherited.add('scheduledDate');
    if (deadline != null) inherited.add('deadline');
    if (projectId != null) inherited.add('project');
    if (sectionId != null) inherited.add('section');

    // Apply active header.
    if (header != null) {
      final hHasDate = header.parseResult.scheduledDate != null ||
          header.parseResult.deadline != null;
      if (hHasDate) {
        scheduledDate = header.resolvedScheduledDate;
        deadline = header.resolvedDeadline;
        if (scheduledDate != null) inherited.add('scheduledDate');
        if (deadline != null) inherited.add('deadline');
      }
      if (header.resolvedScheduledTime != null) {
        scheduledTime = header.resolvedScheduledTime;
        inherited.add('scheduledTime');
      }
      if (header.parseResult.projectName != null &&
          header.resolvedProjectId != null) {
        final changedProject = header.resolvedProjectId != projectId;
        projectId = header.resolvedProjectId;
        projectName = header.resolvedProjectName;
        areaId = header.resolvedAreaId;
        inherited.add('project');
        if (changedProject) {
          sectionId = null;
          sectionName = null;
          inherited.remove('section');
        }
      }
      if (header.isImportant) {
        isImportant = true;
        inherited.add('isImportant');
      }
      if (header.isUrgent) {
        isUrgent = true;
        inherited.add('isUrgent');
      }
      if (header.isEvent) {
        isEvent = true;
        inherited.add('isEvent');
      }
      for (final tag in header.resolvedTags) {
        _addUniqueTag(tags, tag);
        inherited.add('tags');
      }
    }

    // Apply task line overrides.
    if (line != null) {
      final p = line.parsed;
      final hasDateOverride = p.scheduledDate != null || p.deadline != null;
      if (hasDateOverride) {
        // Explicit date or range replaces the inherited date pair.
        scheduledDate = p.scheduledDate;
        deadline = p.deadline;
        inherited
          ..remove('scheduledDate')
          ..remove('deadline');
        if (scheduledDate != null) local.add('scheduledDate');
        if (deadline != null) local.add('deadline');
      }
      if (p.scheduledTime != null) {
        scheduledTime = p.scheduledTime;
        inherited.remove('scheduledTime');
        local.add('scheduledTime');
      }
      if (line.hasExplicitProjectToken && line.matchedProject != null) {
        final newProj = line.matchedProject!;
        final changedProject = newProj.id != projectId;
        projectId = newProj.id;
        projectName = newProj.name;
        areaId = newProj.areaId;
        inherited.remove('project');
        local.add('project');
        if (changedProject) {
          sectionId = null;
          sectionName = null;
          inherited.remove('section');
        }
      }
      if (p.isImportant) {
        isImportant = true;
        inherited.remove('isImportant');
        local.add('isImportant');
      }
      if (p.isUrgent) {
        isUrgent = true;
        inherited.remove('isUrgent');
        local.add('isUrgent');
      }
      if (p.isEvent) {
        isEvent = true;
        inherited.remove('isEvent');
        local.add('isEvent');
      }
      for (final tag in p.tags) {
        _addUniqueTag(tags, tag);
        local.add('tags');
      }
    }

    // Convert inherited deadline-only date to event date for events.
    if (isEvent && scheduledDate == null && deadline != null) {
      scheduledDate = deadline;
      deadline = null;
    }

    // Reject creating an event in a closed status.
    if (isEvent && isBaseStatusClosed) {
      issues.add(
        CaptureLineIssue(
          severity: CaptureIssueSeverity.error,
          code: 'event_closed_status',
          messageRu: 'Событие нельзя создать в закрытом статусе',
          lineNumber: lineNumber,
        ),
      );
    }

    // Validate section ownership if present.
    if (sectionId != null) {
      final sec = sectionsById[sectionId];
      if (sec == null) {
        issues.add(
          CaptureLineIssue(
            severity: CaptureIssueSeverity.error,
            code: 'section_missing',
            messageRu: 'Выбранная секция больше не существует',
            lineNumber: lineNumber,
          ),
        );
      } else if (projectId != null && sec.projectId != projectId) {
        sectionId = null;
        sectionName = null;
        inherited.remove('section');
      }
    }

    // Validate project create permission from context if not already checked.
    if (projectId != null && (line == null || !line.hasExplicitProjectToken)) {
      final proj = projectsById[projectId];
      if (proj != null && !proj.canCreate) {
        issues.add(
          CaptureLineIssue(
            severity: CaptureIssueSeverity.error,
            code: 'project_forbidden',
            messageRu: 'Нет права «Создаёт» в проекте «${proj.name}»',
            lineNumber: lineNumber,
          ),
        );
      }
    }

    return _ResolvedFields(
      scheduledDate: scheduledDate,
      scheduledTime: scheduledTime,
      deadline: deadline,
      areaId: areaId,
      projectId: projectId,
      projectName: projectName,
      sectionId: sectionId,
      sectionName: sectionName,
      isImportant: isImportant,
      isUrgent: isUrgent,
      isEvent: isEvent,
      tags: tags,
      inheritedFields: inherited,
      localFields: local,
      issues: issues,
    );
  }

  static void _addUniqueTag(List<String> target, String candidate) {
    final lower = candidate.toLowerCase();
    if (!target.any((t) => t.toLowerCase() == lower)) {
      target.add(candidate);
    }
  }
}

enum _ProjectMatchKind { empty, none, found, ambiguous }

class _ProjectMatch {
  final _ProjectMatchKind kind;
  final CaptureProjectRef? project;
  final List<CaptureProjectRef> candidates;

  const _ProjectMatch._(
    this.kind, {
    this.project,
    this.candidates = const <CaptureProjectRef>[],
  });

  const _ProjectMatch.empty() : this._(_ProjectMatchKind.empty);
  const _ProjectMatch.none() : this._(_ProjectMatchKind.none);
  const _ProjectMatch.found(CaptureProjectRef p)
      : this._(_ProjectMatchKind.found, project: p);
  const _ProjectMatch.ambiguous(List<CaptureProjectRef> list)
      : this._(_ProjectMatchKind.ambiguous, candidates: list);
}

class _LineOverride {
  final QuickCaptureParseResult parsed;
  final CaptureProjectRef? matchedProject;
  final bool hasExplicitProjectToken;

  const _LineOverride({
    required this.parsed,
    required this.matchedProject,
    required this.hasExplicitProjectToken,
  });
}

class _ResolvedFields {
  final LocalDate? scheduledDate;
  final String? scheduledTime;
  final LocalDate? deadline;
  final String? areaId;
  final String? projectId;
  final String? projectName;
  final String? sectionId;
  final String? sectionName;
  final bool isImportant;
  final bool isUrgent;
  final bool isEvent;
  final List<String> tags;
  final Set<String> inheritedFields;
  final Set<String> localFields;
  final List<CaptureLineIssue> issues;

  const _ResolvedFields({
    required this.scheduledDate,
    required this.scheduledTime,
    required this.deadline,
    required this.areaId,
    required this.projectId,
    required this.projectName,
    required this.sectionId,
    required this.sectionName,
    required this.isImportant,
    required this.isUrgent,
    required this.isEvent,
    required this.tags,
    required this.inheritedFields,
    required this.localFields,
    required this.issues,
  });
}

class _HeaderState {
  final int lineNumber;
  final String rawText;
  final int startOffset;
  final int endOffset;
  final QuickCaptureParseResult parseResult;
  final LocalDate? resolvedScheduledDate;
  final LocalDate? resolvedDeadline;
  final String? resolvedScheduledTime;
  final String? resolvedProjectId;
  final String? resolvedProjectName;
  final String? resolvedSectionId;
  final String? resolvedSectionName;
  final String? resolvedAreaId;
  final List<String> resolvedTags;
  final bool isImportant;
  final bool isUrgent;
  final bool isEvent;
  final List<CaptureLineIssue> issues;

  const _HeaderState({
    required this.lineNumber,
    required this.rawText,
    required this.startOffset,
    required this.endOffset,
    required this.parseResult,
    required this.resolvedScheduledDate,
    required this.resolvedDeadline,
    required this.resolvedScheduledTime,
    required this.resolvedProjectId,
    required this.resolvedProjectName,
    required this.resolvedSectionId,
    required this.resolvedSectionName,
    required this.resolvedAreaId,
    required this.resolvedTags,
    required this.isImportant,
    required this.isUrgent,
    required this.isEvent,
    required this.issues,
  });

  factory _HeaderState.fromParsed({
    required int lineNumber,
    required String rawText,
    required int startOffset,
    required int endOffset,
    required QuickCaptureParseResult parsed,
    required CaptureProjectRef? matchedProject,
    required CaptureContext base,
    required Map<String, CaptureProjectRef> projectsById,
    required Map<String, CaptureSectionRef> sectionsById,
    required List<CaptureLineIssue> issues,
  }) {
    final hasDate = parsed.scheduledDate != null || parsed.deadline != null;
    final sched = hasDate ? parsed.scheduledDate : base.scheduledDate;
    final dead = hasDate ? parsed.deadline : base.deadline;
    String? projectId = base.projectId;
    String? projectName = base.projectName;
    String? sectionId = base.sectionId;
    String? sectionName = base.sectionName;
    String? areaId = base.areaId;

    if (parsed.projectName != null && matchedProject != null) {
      final changed = matchedProject.id != projectId;
      projectId = matchedProject.id;
      projectName = matchedProject.name;
      areaId = matchedProject.areaId;
      if (changed) {
        sectionId = null;
        sectionName = null;
      }
    } else if (sectionId != null) {
      final sec = sectionsById[sectionId];
      if (sec != null && projectId != null && sec.projectId != projectId) {
        sectionId = null;
        sectionName = null;
      }
    }

    return _HeaderState(
      lineNumber: lineNumber,
      rawText: rawText,
      startOffset: startOffset,
      endOffset: endOffset,
      parseResult: parsed,
      resolvedScheduledDate: sched,
      resolvedDeadline: dead,
      resolvedScheduledTime: parsed.scheduledTime,
      resolvedProjectId: projectId,
      resolvedProjectName: projectName,
      resolvedSectionId: sectionId,
      resolvedSectionName: sectionName,
      resolvedAreaId: areaId,
      resolvedTags: List<String>.unmodifiable(parsed.tags),
      isImportant: parsed.isImportant,
      isUrgent: parsed.isUrgent,
      isEvent: parsed.isEvent,
      issues: issues,
    );
  }

  CaptureHeaderGroup toHeaderGroup({required int taskCount}) =>
      CaptureHeaderGroup(
        lineNumber: lineNumber,
        rawText: rawText,
        startOffset: startOffset,
        endOffset: endOffset,
        parseResult: parseResult,
        resolvedScheduledDate: resolvedScheduledDate,
        resolvedDeadline: resolvedDeadline,
        resolvedScheduledTime: resolvedScheduledTime,
        resolvedProjectId: resolvedProjectId,
        resolvedProjectName: resolvedProjectName,
        resolvedSectionId: resolvedSectionId,
        resolvedSectionName: resolvedSectionName,
        resolvedAreaId: resolvedAreaId,
        resolvedTags: resolvedTags,
        isImportant: isImportant,
        isUrgent: isUrgent,
        isEvent: isEvent,
        taskCount: taskCount,
        issues: issues,
      );
}
