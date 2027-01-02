import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/date/local_date.dart';
import '../../core/parser/quick_capture_batch.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../features/multiwork/multiwork_providers.dart';
import '../../features/tasks/domain/task_models.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/task_detail_panel.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../state/ui_prefs_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

export '../../core/parser/quick_capture_batch.dart'
    show CaptureContext, CaptureResult;

/// Shared provider bridging Today's selected task ID into the unified post-create
/// inspector dispatch (§1).
class TodaySelectedTaskIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? taskId) => state = taskId;
}

final todaySelectedTaskIdProvider =
    NotifierProvider<TodaySelectedTaskIdNotifier, String?>(
  TodaySelectedTaskIdNotifier.new,
);

/// Tracks whether the shell is currently showing Dynamics so the mobile FAB
/// hides cleanly (§1).
class DynamicsActiveNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setActive(bool value) {
    if (state != value) state = value;
  }
}

final isDynamicsActiveProvider =
    NotifierProvider<DynamicsActiveNotifier, bool>(DynamicsActiveNotifier.new);

/// Tracks the active shell branch index so [dispatchCaptureResult] routes single
/// created tasks to the matching inspector slot (Today vs Tasks vs full-window).
class AppShellActiveBranchNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) {
    if (state != index) state = index;
  }
}

final appShellActiveBranchProvider =
    NotifierProvider<AppShellActiveBranchNotifier, int>(
  AppShellActiveBranchNotifier.new,
);

class _CaptureDraft {
  final String text;
  final CaptureContext context;

  const _CaptureDraft({required this.text, required this.context});
}

/// In-memory draft store keyed by origin source (§1). Preserved across dismiss
/// until cleared, committed, or app exits.
final Map<String, _CaptureDraft> _draftsBySource = <String, _CaptureDraft>{};

/// Guard ensuring only one Quick Capture dialog instance can exist at once (§1).
bool _isQuickCaptureDialogOpen = false;

/// Merges optional convenience defaults onto [initialContext].
CaptureContext _mergeCaptureContext({
  CaptureContext? initialContext,
  LocalDate? defaultScheduledDate,
  DateTime? defaultDate,
  LocalDate? defaultDeadline,
  String? defaultProjectId,
  String? defaultAreaId,
  String? defaultSectionId,
  TaskStatus? defaultStatus,
}) {
  var ctx = initialContext ?? const CaptureContext();
  if (defaultDate != null) {
    ctx = ctx.copyWith(scheduledDate: LocalDate.fromDateTime(defaultDate));
  }
  if (defaultScheduledDate != null) {
    ctx = ctx.copyWith(scheduledDate: defaultScheduledDate);
  }
  if (defaultDeadline != null) {
    ctx = ctx.copyWith(deadline: defaultDeadline);
  }
  if (defaultAreaId != null) {
    ctx = ctx.copyWith(areaId: defaultAreaId);
  }
  if (defaultProjectId != null) {
    ctx = ctx.copyWith(projectId: defaultProjectId);
  }
  if (defaultSectionId != null) {
    ctx = ctx.copyWith(sectionId: defaultSectionId);
  }
  if (defaultStatus != null) {
    ctx = ctx.copyWith(status: defaultStatus.value);
  }
  return ctx;
}

/// Single unified Quick Capture dialog for desktop & mobile (§1).
///
/// Supports both single-line rapid capture and multi-line batch task creation
/// with group headers, live preview, cursor-aware `@project` / `#tag`
/// suggestions, dismissible context pills, and partial-commit retry.
Future<CaptureResult?> showQuickCaptureDialog(
  BuildContext context, {
  CaptureContext? initialContext,
  String? initialText,
  LocalDate? defaultScheduledDate,
  DateTime? defaultDate,
  LocalDate? defaultDeadline,
  String? defaultProjectId,
  String? defaultAreaId,
  String? defaultSectionId,
  TaskStatus? defaultStatus,
}) async {
  if (_isQuickCaptureDialogOpen) return null;
  _isQuickCaptureDialogOpen = true;
  final mergedContext = _mergeCaptureContext(
    initialContext: initialContext,
    defaultScheduledDate: defaultScheduledDate,
    defaultDate: defaultDate,
    defaultDeadline: defaultDeadline,
    defaultProjectId: defaultProjectId,
    defaultAreaId: defaultAreaId,
    defaultSectionId: defaultSectionId,
    defaultStatus: defaultStatus,
  );
  final c = context.colors;
  final scrimColor = (c.isLight ? c.textPrimary : c.bgCanvas)
      .withValues(alpha: c.isLight ? 0.35 : 0.72);
  final animDuration = AppSpacing.anim(context, AppSpacing.animStandard);
  final reverseDuration = AppSpacing.anim(context, AppSpacing.animFast);

  try {
    return await showGeneralDialog<CaptureResult>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Закрыть быструю задачу',
      barrierColor: scrimColor,
      transitionDuration: animDuration,
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final effectiveAnim = animation.status == AnimationStatus.reverse
            ? CurvedAnimation(
                parent: animation,
                curve: AppSpacing.animCurve,
              )
            : CurvedAnimation(
                parent: animation,
                curve: AppSpacing.animCurve,
              );
        final yOffset = animation.status == AnimationStatus.reverse
            ? 0.0
            : (1.0 - effectiveAnim.value) * 8.0;
        if (animDuration == Duration.zero && reverseDuration == Duration.zero) {
          return child;
        }
        return FadeTransition(
          opacity: effectiveAnim,
          child: Transform.translate(
            offset: Offset(0, yOffset),
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, _) => _QuickCaptureDialog(
        initialContext: mergedContext,
        initialText: initialText,
      ),
    );
  } finally {
    _isQuickCaptureDialogOpen = false;
  }
}

/// Shell-level coordinator: opens [showQuickCaptureDialog] and dispatches its
/// [CaptureResult] (1 task -> immediately open detail inspector/full-page;
/// >1 tasks -> stay on current view + floating tabular snackbar).
Future<CaptureResult?> openUnifiedQuickCapture(
  BuildContext context,
  WidgetRef ref, {
  CaptureContext? initialContext,
  String? initialText,
  LocalDate? defaultScheduledDate,
  DateTime? defaultDate,
  LocalDate? defaultDeadline,
  String? defaultProjectId,
  String? defaultAreaId,
  String? defaultSectionId,
  TaskStatus? defaultStatus,
}) async {
  var ctx = _mergeCaptureContext(
    initialContext: initialContext,
    defaultScheduledDate: defaultScheduledDate,
    defaultDate: defaultDate,
    defaultDeadline: defaultDeadline,
    defaultProjectId: defaultProjectId,
    defaultAreaId: defaultAreaId,
    defaultSectionId: defaultSectionId,
    defaultStatus: defaultStatus,
  );

  // Enrich human names from live providers so context pills always show labels.
  final projects = ref.read(projectsProvider).asData?.value ?? const <Project>[];
  final areas = ref.read(areasProvider).asData?.value ?? const <Area>[];
  final sections =
      ref.read(allSectionsProvider).asData?.value ?? const <Section>[];

  if (ctx.projectId != null && ctx.projectName == null) {
    final p = projects.where((e) => e.id == ctx.projectId).firstOrNull;
    if (p != null) {
      ctx = ctx.copyWith(
        projectName: p.name,
        areaId: ctx.areaId ?? p.areaId,
      );
    }
  }
  if (ctx.sectionId != null && ctx.sectionName == null) {
    final s = sections.where((e) => e.id == ctx.sectionId).firstOrNull;
    if (s != null) {
      ctx = ctx.copyWith(sectionName: s.name);
    }
  }
  if (ctx.areaId != null && ctx.areaName == null) {
    final a = areas.where((e) => e.id == ctx.areaId).firstOrNull;
    if (a != null) {
      ctx = ctx.copyWith(areaName: a.name);
    }
  }

  final result = await showQuickCaptureDialog(
    context,
    initialContext: ctx,
    initialText: initialText,
  );

  if (result != null && context.mounted) {
    dispatchCaptureResult(context, ref, result);
  }
  return result;
}

/// Dispatches a committed [CaptureResult] from any mounted host (§1).
void dispatchCaptureResult(
  BuildContext context,
  WidgetRef ref,
  CaptureResult result,
) {
  if (!result.hasCreated) return;
  final ids = result.createdTaskIds;

  if (ids.length == 1) {
    final taskId = ids.first;
    final size = MediaQuery.sizeOf(context);
    final isDesktop = size.width >= AppSpacing.desktopBreakpoint;
    final useDesktopShell = isDesktop || WindowsDesktopService.isSupportedRuntime;

    if (!useDesktopShell) {
      openTaskDetailObsidian(context, taskId: taskId);
      return;
    }

    final sidebarCollapsed = ref.read(uiPrefsProvider).sidebarCollapsed ||
        size.width < AppSpacing.desktopBreakpoint;
    final sidebarWidth = sidebarCollapsed
        ? AppSpacing.sidebarCollapsedWidth
        : AppSpacing.sidebarWidth;
    final canSide = AppSpacing.canShowSideInspector(size.width - sidebarWidth);
    final branch = ref.read(appShellActiveBranchProvider);

    if (!canSide) {
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    } else if (branch == 0) {
      ref.read(fullWindowTaskIdProvider.notifier).select(null);
      ref.read(todaySelectedTaskIdProvider.notifier).select(taskId);
    } else if (branch == 1) {
      ref.read(fullWindowTaskIdProvider.notifier).select(null);
      ref.read(selectedTaskIdProvider.notifier).select(taskId);
    } else {
      ref.read(fullWindowTaskIdProvider.notifier).select(taskId);
    }
    return;
  }

  final countText = result.deferredSync
      ? 'Создано задач: ${ids.length} · ожидает синхронизации'
      : 'Создано задач: ${ids.length}';
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger != null) {
    messenger.hideCurrentSnackBar();
    final c = context.colors;
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        persist: false,
        content: Text(
          countText,
          style: AppTypography.tabular(
            AppTypography.meta(c).copyWith(color: c.textPrimary),
          ),
        ),
        backgroundColor: c.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          side: BorderSide(color: c.borderStrong, width: 1),
        ),
      ),
    );
  }
  if (context.mounted) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      countText,
      TextDirection.ltr,
    );
  }
}

class _QuickCaptureDialog extends ConsumerStatefulWidget {
  final CaptureContext initialContext;
  final String? initialText;

  const _QuickCaptureDialog({
    required this.initialContext,
    this.initialText,
  });

  @override
  ConsumerState<_QuickCaptureDialog> createState() =>
      _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends ConsumerState<_QuickCaptureDialog> {
  late final TextEditingController _controller;
  final FocusNode _editorFocus = FocusNode(debugLabel: 'QuickCaptureEditor');
  final ScrollController _previewScroll = ScrollController();

  late CaptureContext _captureContext;
  late LocalDate _refDate;
  late String _lastText;
  int _parseGeneration = 0;
  bool _restoredDraft = false;
  bool _submitting = false;
  bool _previewExpanded = true;
  String? _submitError;
  String? _partialMessage;
  final List<String> _accumulatedCreatedIds = <String>[];
  bool _accumulatedDeferredSync = false;

  // Suggestion state
  CaptureTokenMatch? _activeTokenMatch;
  List<CaptureSuggestion> _suggestions = const <CaptureSuggestion>[];
  int? _highlightedSuggestionIndex;
  int? _dismissedTokenStart;

  // Debounced live announcement timer
  Timer? _announceTimer;
  int? _lastAnnouncedTaskCount;

  // Cached plan
  CaptureBatchPlan? _plan;

  @override
  void initState() {
    super.initState();
    _refDate = LocalDate.today();

    final origin = widget.initialContext.source;
    final saved =
        widget.initialText == null ? _draftsBySource[origin] : null;
    if (saved != null && saved.text.isNotEmpty) {
      _captureContext = saved.context;
      _controller = TextEditingController(text: saved.text);
      _restoredDraft = true;
    } else {
      _captureContext = widget.initialContext;
      _controller = TextEditingController(text: widget.initialText ?? '');
    }
    _controller.selection =
        TextSelection.collapsed(offset: _controller.text.length);
    _lastText = _controller.text;
    _controller.addListener(_onValueChanged);
  }

  @override
  void dispose() {
    _announceTimer?.cancel();
    _controller.removeListener(_onValueChanged);
    _controller.dispose();
    _editorFocus.dispose();
    _previewScroll.dispose();
    super.dispose();
  }

  bool get _hasHardLineBreak =>
      _controller.text.contains('\n') || _controller.text.contains('\r');

  bool get _isBatchMode => _hasHardLineBreak;

  void _onValueChanged() {
    final value = _controller.value;
    final text = value.text;
    final textChanged = text != _lastText;
    if (textChanged) {
      _lastText = text;
      _dismissedTokenStart = null;
      _submitError = null;
      if (_restoredDraft && text.isEmpty) {
        _restoredDraft = false;
      }
      if (text.trim().isEmpty) {
        _draftsBySource.remove(widget.initialContext.source);
      }
    }
    _recomputeSuggestions(value);
    if (textChanged || _plan == null) {
      _scheduleAnnouncementIfNeeded();
    }
    if (mounted) setState(() {});
  }

  void _recomputeSuggestions(TextEditingValue value) {
    final sel = value.selection;
    // Ignore composing text & non-collapsed selections (§1).
    if (!sel.isValid ||
        !sel.isCollapsed ||
        (value.composing.isValid && !value.composing.isCollapsed)) {
      _activeTokenMatch = null;
      _suggestions = const <CaptureSuggestion>[];
      _highlightedSuggestionIndex = null;
      return;
    }

    final match =
        RussianQuickCaptureBatchParser.matchCursorToken(value.text, sel.baseOffset);
    if (match == null) {
      _activeTokenMatch = null;
      _suggestions = const <CaptureSuggestion>[];
      _highlightedSuggestionIndex = null;
      _dismissedTokenStart = null;
      return;
    }
    if (_dismissedTokenStart == match.start) {
      _activeTokenMatch = match;
      _suggestions = const <CaptureSuggestion>[];
      _highlightedSuggestionIndex = null;
      return;
    }

    final projects = _buildProjectRefs();
    final tags = _buildTagRefs();
    final nextSuggestions = RussianQuickCaptureBatchParser.buildSuggestions(
      match: match,
      projects: projects,
      tags: tags,
    );
    _activeTokenMatch = match;
    _suggestions = nextSuggestions;
    if (nextSuggestions.isEmpty) {
      _highlightedSuggestionIndex = null;
    } else if (_highlightedSuggestionIndex != null &&
        _highlightedSuggestionIndex! >= nextSuggestions.length) {
      _highlightedSuggestionIndex = nextSuggestions.length - 1;
    }
  }

  List<CaptureProjectRef> _buildProjectRefs() {
    final projects =
        ref.read(projectsProvider).asData?.value ?? const <Project>[];
    return projects.map((p) {
      final canCreate = ref.read(projectAccessEvaluatorProvider(p.id)).canCreate;
      return CaptureProjectRef(
        id: p.id,
        name: p.name,
        areaId: p.areaId,
        colorToken: p.colorToken,
        canCreate: canCreate,
      );
    }).toList(growable: false);
  }

  List<CaptureSectionRef> _buildSectionRefs() {
    final sections =
        ref.read(allSectionsProvider).asData?.value ?? const <Section>[];
    return sections
        .map(
          (s) => CaptureSectionRef(
            id: s.id,
            projectId: s.projectId,
            name: s.name,
          ),
        )
        .toList(growable: false);
  }

  List<CaptureTagRef> _buildTagRefs() {
    final tags = ref.read(tagsProvider).asData?.value ?? const <Tag>[];
    return tags
        .map(
          (t) => CaptureTagRef(
            id: t.id,
            name: t.name,
            colorToken: t.colorToken,
          ),
        )
        .toList(growable: false);
  }

  CaptureBatchPlan _computePlan(
    List<CaptureProjectRef> projects,
    List<CaptureSectionRef> sections,
  ) {
    final today = LocalDate.today();
    if (today != _refDate) {
      _refDate = today;
    }
    _parseGeneration += 1;
    return RussianQuickCaptureBatchParser.parseBatch(
      _controller.text,
      context: _captureContext,
      relativeTo: _refDate,
      projects: projects,
      sections: sections,
      generation: _parseGeneration,
    );
  }

  void _scheduleAnnouncementIfNeeded() {
    _announceTimer?.cancel();
    _announceTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final count = _plan?.totalTaskCount ?? 0;
      if (_isBatchMode && count != _lastAnnouncedTaskCount) {
        _lastAnnouncedTaskCount = count;
        SemanticsService.sendAnnouncement(
          View.of(context),
          'Задач к созданию: $count',
          TextDirection.ltr,
        );
      }
    });
  }

  void _applySuggestion(CaptureSuggestion suggestion) {
    final match = _activeTokenMatch;
    if (match == null) return;
    final applied = RussianQuickCaptureBatchParser.applySuggestion(
      text: _controller.text,
      match: match,
      suggestion: suggestion,
    );
    _highlightedSuggestionIndex = null;
    _dismissedTokenStart = null;
    _controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursorOffset),
    );
    _editorFocus.requestFocus();
  }

  void _insertLineBreakAtCaret() {
    final value = _controller.value;
    final text = value.text;
    final sel = value.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(start, text.length) : text.length;
    final nextText = '${text.substring(0, start)}\n${text.substring(end)}';
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + 1),
    );
    _editorFocus.requestFocus();
  }

  void _toggleBatchMode() {
    if (_isBatchMode) {
      final collapsed = collapseBatchTextToSingleLine(_controller.text);
      _controller.value = TextEditingValue(
        text: collapsed,
        selection: TextSelection.collapsed(offset: collapsed.length),
      );
      _editorFocus.requestFocus();
      return;
    }
    final current = _controller.text;
    _controller.value = current.isEmpty
        ? const TextEditingValue(
            text: '\n\n',
            selection: TextSelection.collapsed(offset: 0),
          )
        : TextEditingValue(
            text: '$current\n\n',
            selection: TextSelection.collapsed(offset: current.length),
          );
    _editorFocus.requestFocus();
  }

  void _clearDraft() {
    _draftsBySource.remove(widget.initialContext.source);
    _restoredDraft = false;
    _submitError = null;
    _partialMessage = null;
    _controller.clear();
    _editorFocus.requestFocus();
    setState(() {});
  }

  void _dismissDialog() {
    if (_submitting) return;
    final text = _controller.text;
    if (text.trim().isNotEmpty) {
      _draftsBySource[widget.initialContext.source] = _CaptureDraft(
        text: text,
        context: _captureContext,
      );
    } else {
      _draftsBySource.remove(widget.initialContext.source);
    }
    final result = _accumulatedCreatedIds.isNotEmpty
        ? CaptureResult(
            createdTaskIds: List<String>.unmodifiable(_accumulatedCreatedIds),
            deferredSync: _accumulatedDeferredSync,
          )
        : null;
    safePopModalRoute<CaptureResult>(context, result);
  }

  KeyEventResult _onEditorKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      if (_suggestions.isNotEmpty && _activeTokenMatch != null) {
        setState(() {
          _dismissedTokenStart = _activeTokenMatch!.start;
          _suggestions = const <CaptureSuggestion>[];
          _highlightedSuggestionIndex = null;
        });
        return KeyEventResult.handled;
      }
      _dismissDialog();
      return KeyEventResult.handled;
    }

    if (_suggestions.isNotEmpty) {
      if (key == LogicalKeyboardKey.arrowDown) {
        setState(() {
          _highlightedSuggestionIndex = _highlightedSuggestionIndex == null
              ? 0
              : (_highlightedSuggestionIndex! + 1) % _suggestions.length;
        });
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        setState(() {
          _highlightedSuggestionIndex = _highlightedSuggestionIndex == null
              ? _suggestions.length - 1
              : (_highlightedSuggestionIndex! - 1 + _suggestions.length) %
                  _suggestions.length;
        });
        return KeyEventResult.handled;
      }
      final hardware = HardwareKeyboard.instance;
      final hasMod = hardware.isControlPressed ||
          hardware.isMetaPressed ||
          hardware.isShiftPressed;
      if (!hasMod &&
          _highlightedSuggestionIndex != null &&
          (key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.numpadEnter ||
              key == LogicalKeyboardKey.tab)) {
        _applySuggestion(_suggestions[_highlightedSuggestionIndex!]);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _selectSourceLine(CaptureLineItem line) {
    final norm = CaptureBatchPlan.normalizeLineBreaks(_controller.text);
    final toOrig = norm.toOriginalOffsets;
    final start = line.startOffset.clamp(0, toOrig.length - 1);
    final end = line.endOffset.clamp(start, toOrig.length - 1);
    final origStart = toOrig[start];
    final origEnd = toOrig[end];
    _controller.selection =
        TextSelection(baseOffset: origStart, extentOffset: origEnd);
    _editorFocus.requestFocus();
  }

  int _currentCursorLineNumber() {
    final sel = _controller.selection;
    if (!sel.isValid) return 1;
    final offset = sel.baseOffset.clamp(0, _controller.text.length);
    var line = 1;
    for (var i = 0; i < offset; i++) {
      final code = _controller.text.codeUnitAt(i);
      if (code == 0x0A) {
        line += 1;
      } else if (code == 0x0D) {
        line += 1;
        if (i + 1 < offset && _controller.text.codeUnitAt(i + 1) == 0x0A) {
          i += 1;
        }
      }
    }
    return line;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final composing = _controller.value.composing;
    if (composing.isValid && !composing.isCollapsed) return;

    final projects = _buildProjectRefs();
    final sections = _buildSectionRefs();
    final plan = _computePlan(projects, sections);
    _plan = plan;
    if (!plan.canSubmit) return;

    final taskItems = plan.taskItems;
    setState(() {
      _submitting = true;
      _submitError = null;
      _partialMessage = null;
    });

    // Resolve actor identity if all tasks belong to a single Multiwork project.
    String? actorMemberId;
    String? actorNickname;
    final projectIds = taskItems.map((e) => e.projectId).toSet();
    if (projectIds.length == 1 && projectIds.first != null) {
      final team = ref.read(projectTeamStateProvider(projectIds.first!));
      if (team.isMultiwork) {
        actorMemberId = team.currentMemberId;
        actorNickname = team.currentNickname;
      }
    }

    final tags = ref.read(tagsProvider).asData?.value ?? const <Tag>[];
    final tagColors = <String, String>{
      for (final t in tags) t.name.trim().toLowerCase(): t.colorToken,
    };

    try {
      final repo = ref.read(taskRepositoryProvider);
      final commitResult = await repo.createTasksBatch(
        taskItems,
        actorMemberId: actorMemberId,
        actorNickname: actorNickname,
        tagColorTokens: tagColors,
        canCreateInProject: (pid) =>
            ref.read(projectAccessEvaluatorProvider(pid)).canCreate,
      );

      if (!mounted) return;
      _accumulatedCreatedIds.addAll(commitResult.createdTaskIds);
      _accumulatedDeferredSync =
          _accumulatedDeferredSync || commitResult.deferredSync;

      if (commitResult.failedLineNumbers.isEmpty &&
          commitResult.createdTaskIds.isNotEmpty) {
        _draftsBySource.remove(widget.initialContext.source);
        safePopModalRoute<CaptureResult>(
          context,
          CaptureResult(
            createdTaskIds: List<String>.unmodifiable(_accumulatedCreatedIds),
            deferredSync: _accumulatedDeferredSync,
          ),
        );
        return;
      }

      if (commitResult.hasPartialFailure) {
        final failedSet = commitResult.failedLineNumbers.toSet();
        final remainingLines = plan.lines
            .where((l) => failedSet.contains(l.lineNumber))
            .map((l) => l.rawText)
            .toList(growable: false);
        final firstErr = commitResult.errorsByLine.values.firstOrNull;
        _controller.value = TextEditingValue(
          text: remainingLines.join('\n'),
          selection:
              TextSelection.collapsed(offset: remainingLines.join('\n').length),
        );
        setState(() {
          _partialMessage = commitResult.summaryRu;
          _submitError = firstErr ?? 'Не удалось сохранить часть задач.';
          _submitting = false;
        });
        _editorFocus.requestFocus();
        return;
      }

      setState(() {
        _submitError = commitResult.errorsByLine.values.firstOrNull ??
            'Не удалось создать задачи. Повторите попытку.';
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError =
            'Не удалось сохранить задачи. Проверьте данные и повторите.';
        _submitting = false;
      });
    }
  }

  List<_ContextPillData> _buildContextPills() {
    final pills = <_ContextPillData>[];
    if (_captureContext.scheduledDate != null) {
      final label =
          _captureContext.scheduledDate!.formatRelativeRussian(relativeTo: _refDate);
      pills.add(
        _ContextPillData(
          label: label,
          tooltip: 'Убрать дату «$label»',
          onRemove: () {
            setState(() {
              _captureContext =
                  _captureContext.copyWith(clearScheduledDate: true);
            });
            _editorFocus.requestFocus();
          },
        ),
      );
    }
    if (_captureContext.deadline != null) {
      final dl =
          _captureContext.deadline!.formatRelativeRussian(relativeTo: _refDate);
      pills.add(
        _ContextPillData(
          label: 'До $dl',
          tooltip: 'Убрать дедлайн «$dl»',
          onRemove: () {
            setState(() {
              _captureContext = _captureContext.copyWith(clearDeadline: true);
            });
            _editorFocus.requestFocus();
          },
        ),
      );
    }
    if (_captureContext.projectId != null) {
      final pName = _captureContext.projectName ?? 'Проект';
      final sName = _captureContext.sectionName;
      final label = sName != null ? '@$pName · $sName' : '@$pName';
      pills.add(
        _ContextPillData(
          label: label,
          tooltip: 'Убрать проект «$label»',
          onRemove: () {
            setState(() {
              _captureContext = _captureContext.clearProjectScope();
            });
            _editorFocus.requestFocus();
          },
        ),
      );
    } else if (_captureContext.areaId != null) {
      final aName = _captureContext.areaName ?? 'Сфера';
      pills.add(
        _ContextPillData(
          label: 'Сфера: $aName',
          tooltip: 'Убрать сферу «$aName»',
          onRemove: () {
            setState(() {
              _captureContext = _captureContext.copyWith(
                clearAreaId: true,
                clearAreaName: true,
              );
            });
            _editorFocus.requestFocus();
          },
        ),
      );
    }
    if (_captureContext.status != null && _captureContext.status != 'todo') {
      final status = TaskStatus.fromValue(_captureContext.status);
      pills.add(
        _ContextPillData(
          label: status.label,
          tooltip: 'Убрать статус «${status.label}»',
          onRemove: () {
            setState(() {
              _captureContext = _captureContext.copyWith(clearStatus: true);
            });
            _editorFocus.requestFocus();
          },
        ),
      );
    }
    return pills;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mq = MediaQuery.of(context);
    final isMobile = mq.size.width < AppSpacing.desktopBreakpoint;
    final safeHeight = mq.size.height - mq.viewInsets.bottom - mq.padding.vertical;
    final extremeShort = safeHeight < 320;
    final outerInset = extremeShort
        ? const EdgeInsets.all(8)
        : (isMobile ? const EdgeInsets.all(12) : const EdgeInsets.all(24));
    final maxDialogHeight = isMobile
        ? math.max(160.0, safeHeight - (extremeShort ? 16 : 24))
        : math.max(160.0, math.min(720.0, safeHeight - 48));

    // Watch reactive data so suggestions/preview update immediately on changes.
    final projectsAsync = ref.watch(projectsProvider).asData?.value ??
        const <Project>[];
    final sectionsAsync = ref.watch(allSectionsProvider).asData?.value ??
        const <Section>[];
    ref.watch(tagsProvider);

    final projectRefs = projectsAsync.map((p) {
      final canCreate =
          ref.watch(projectAccessEvaluatorProvider(p.id)).canCreate;
      return CaptureProjectRef(
        id: p.id,
        name: p.name,
        areaId: p.areaId,
        colorToken: p.colorToken,
        canCreate: canCreate,
      );
    }).toList(growable: false);
    final sectionRefs = sectionsAsync
        .map(
          (s) => CaptureSectionRef(
            id: s.id,
            projectId: s.projectId,
            name: s.name,
          ),
        )
        .toList(growable: false);

    final plan = _computePlan(projectRefs, sectionRefs);
    _plan = plan;

    final contextPills = _buildContextPills();
    final taskItems = plan.taskItems;
    final blockingHeaderIssues = plan.headers
        .expand((h) => h.issues)
        .where((i) => i.isBlocking)
        .toList(growable: false);
    final showPreview = plan.lines.length >= 2 &&
        (taskItems.isNotEmpty || blockingHeaderIssues.isNotEmpty);
    final maxPreviewHeight = isMobile
        ? math.max(96.0, math.min(192.0, safeHeight * 0.32))
        : math.max(120.0, math.min(240.0, safeHeight * 0.40));
    final maxBatchEditorLines = isMobile ? 5 : 8;
    final singleLineBlockingIssues = !showPreview
        ? plan.lines
            .expand((l) => l.issues)
            .where((i) => i.isBlocking)
            .toList(growable: false)
        : const <CaptureLineIssue>[];
    final activeLineNumber = _currentCursorLineNumber();

    final submitLabel = _submitting ? 'Создаём…' : plan.submitLabel;
    final canPressSubmit = !_submitting && plan.canSubmit;
    final hintText = _isBatchMode
        ? 'Ctrl+Enter — создать все'
        : 'Enter — создать';

    final headerWidget = Row(
      children: <Widget>[
        Expanded(
          child: Text(
            'Быстрая задача',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
          ),
        ),
        if (_restoredDraft && _controller.text.isNotEmpty) ...<Widget>[
          if (isMobile)
            AppIconButton(
              tooltip: 'Очистить черновик',
              icon: Icons.backspace_outlined,
              onPressed: _submitting ? null : _clearDraft,
            )
          else
            AppButton(
              label: 'Очистить',
              variant: AppButtonVariant.ghost,
              size: AppButtonSize.sm,
              onPressed: _submitting ? null : _clearDraft,
            ),
          const SizedBox(width: 6),
        ],
        QuickCaptureBatchToggleButton(
          active: _isBatchMode,
          compact: isMobile,
          onPressed: _submitting ? null : _toggleBatchMode,
        ),
        const SizedBox(width: 6),
        AppIconButton(
          icon: Icons.close_rounded,
          tooltip: 'Закрыть',
          onPressed: _submitting ? null : _dismissDialog,
        ),
      ],
    );

    final contextPillsWidget = contextPills.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final pill in contextPills) _DismissibleContextPill(data: pill),
              ],
            ),
          );

    final editorWidget = QuickCaptureEditorField(
      hintText: mq.size.width < mq.textScaler.scale(300) + 72
          ? 'Название задачи'
          : 'Название, дата, время, #тег, @проект',
      controller: _controller,
      focusNode: _editorFocus,
      autofocus: true,
      enabled: !_submitting,
      isBatchMode: _isBatchMode,
      hasError: _submitError != null || singleLineBlockingIssues.isNotEmpty,
      maxBatchLines: maxBatchEditorLines,
      onSubmitSingle: _submit,
      onSubmitBatch: _submit,
      onShiftEnter: _insertLineBreakAtCaret,
      onKeyEvent: _onEditorKeyEvent,
    );

    final suggestionStrip = _suggestions.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              height: isMobile ? AppSpacing.touchTargetMobile : 32,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < _suggestions.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 8),
                      _SuggestionChip(
                        suggestion: _suggestions[i],
                        highlighted: _highlightedSuggestionIndex == i,
                        onTap: () => _applySuggestion(_suggestions[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );

    final errorBlock = (_submitError != null ||
            _partialMessage != null ||
            singleLineBlockingIssues.isNotEmpty)
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_partialMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      _partialMessage!,
                      style: AppTypography.tabular(
                        AppTypography.meta(c).copyWith(color: c.textPrimary),
                      ),
                    ),
                  ),
                if (_submitError != null)
                  _InlineIssueRow(
                    message: _submitError!,
                    isError: true,
                    actionLabel: canPressSubmit ? 'Повторить' : null,
                    onAction: canPressSubmit ? _submit : null,
                  ),
                for (final issue in singleLineBlockingIssues)
                  _InlineIssueRow(
                    message: issue.messageRu,
                    isError: true,
                    actionLabel: issue.code == 'event_closed_status'
                        ? 'Убрать статус'
                        : null,
                    onAction: issue.code == 'event_closed_status'
                        ? () {
                            setState(() {
                              _captureContext =
                                  _captureContext.copyWith(clearStatus: true);
                            });
                            _editorFocus.requestFocus();
                          }
                        : null,
                  ),
              ],
            ),
          )
        : null;

    final previewSection = !showPreview
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Divider(color: c.borderSubtle, height: 1),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Semantics(
                        button: extremeShort,
                        expanded: _previewExpanded,
                        label: 'Предпросмотр · ${taskItems.length}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: extremeShort
                              ? () => setState(
                                    () => _previewExpanded = !_previewExpanded,
                                  )
                              : null,
                          child: Row(
                            children: <Widget>[
                              Text(
                                'Предпросмотр · ${taskItems.length}',
                                style: AppTypography.tabular(
                                  AppTypography.sectionTitle(c),
                                ),
                              ),
                              if (extremeShort) ...<Widget>[
                                const SizedBox(width: 4),
                                Icon(
                                  _previewExpanded
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 16,
                                  color: c.textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_previewExpanded) ...<Widget>[
                  for (final issue in blockingHeaderIssues)
                    _InlineIssueRow(
                      message: issue.messageRu,
                      isError: true,
                    ),
                  if (taskItems.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxPreviewHeight),
                      child: Scrollbar(
                        controller: _previewScroll,
                        child: ListView.builder(
                          controller: _previewScroll,
                          shrinkWrap: true,
                          itemCount: taskItems.length,
                          itemBuilder: (ctx, index) {
                            final item = taskItems[index];
                            return _PreviewTaskRow(
                              displayIndex: index + 1,
                              item: item,
                              refDate: _refDate,
                              isActive: item.lineNumber == activeLineNumber,
                              onTap: () => _selectSourceLine(item),
                              onClearClosedStatus: () {
                                setState(() {
                                  _captureContext = _captureContext.copyWith(
                                    clearStatus: true,
                                  );
                                });
                                _editorFocus.requestFocus();
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );

    final footerWidget = Padding(
      padding: EdgeInsets.only(top: extremeShort ? 4 : 12),
      child: Row(
        children: <Widget>[
          if (!isMobile)
            Expanded(
              child: Text(
                hintText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            )
          else
            const Spacer(),
          AppButton(
            label: submitLabel,
            variant: AppButtonVariant.primary,
            size: isMobile ? AppButtonSize.md : AppButtonSize.sm,
            onPressed: canPressSubmit ? _submit : null,
          ),
        ],
      ),
    );

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              if (_suggestions.isNotEmpty && _activeTokenMatch != null) {
                setState(() {
                  _dismissedTokenStart = _activeTokenMatch!.start;
                  _suggestions = const <CaptureSuggestion>[];
                  _highlightedSuggestionIndex = null;
                });
                return null;
              }
              _dismissDialog();
              return null;
            },
          ),
        },
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_suggestions.isNotEmpty && _activeTokenMatch != null) {
              setState(() {
                _dismissedTokenStart = _activeTokenMatch!.start;
                _suggestions = const <CaptureSuggestion>[];
                _highlightedSuggestionIndex = null;
              });
              return;
            }
            _dismissDialog();
          },
          child: Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: outerInset,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 580,
                maxHeight: maxDialogHeight,
              ),
              child: Material(
                color: c.bgSurface1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                  side: BorderSide(color: c.borderStrong, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: EdgeInsets.all(extremeShort ? 8 : 16),
                  child: extremeShort
                      ? SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              headerWidget,
                              ?contextPillsWidget,
                              const SizedBox(height: 6),
                              editorWidget,
                              ?suggestionStrip,
                              ?errorBlock,
                              ?previewSection,
                              footerWidget,
                            ],
                          ),
                        )
                      : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      headerWidget,
                      Flexible(
                        fit: FlexFit.loose,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              ?contextPillsWidget,
                              const SizedBox(height: 12),
                              editorWidget,
                              ?suggestionStrip,
                              ?errorBlock,
                              ?previewSection,
                            ],
                          ),
                        ),
                      ),
                      footerWidget,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

}

class _ContextPillData {
  final String label;
  final String tooltip;
  final VoidCallback onRemove;

  const _ContextPillData({
    required this.label,
    required this.tooltip,
    required this.onRemove,
  });
}

class _DismissibleContextPill extends StatefulWidget {
  final _ContextPillData data;

  const _DismissibleContextPill({required this.data});

  @override
  State<_DismissibleContextPill> createState() =>
      _DismissibleContextPillState();
}

class _DismissibleContextPillState extends State<_DismissibleContextPill> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final visualHeight = isMobile
        ? AppSpacing.controlHeightSmMobile
        : AppSpacing.controlHeightSm;

    return Semantics(
      button: true,
      label: widget.data.tooltip,
      child: Tooltip(
        message: widget.data.tooltip,
        child: FocusableActionDetector(
          onShowFocusHighlight: (v) {
            if (_focused != v) setState(() => _focused = v);
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.delete): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.backspace): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.data.onRemove();
                return null;
              },
            ),
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.data.onRemove,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: isMobile
                      ? AppSpacing.touchTargetMobile
                      : visualHeight,
                ),
                child: Align(
                  alignment: Alignment.center,
                  widthFactor: 1,
                  child: AnimatedContainer(
                    duration: AppSpacing.anim(context),
                    curve: AppSpacing.animCurve,
                    height: visualHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _hovered ? c.hoverFill : c.controlSurface,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusControl),
                      border: Border.all(
                        color: _focused
                            ? c.accentPrimary
                            : (_hovered ? c.borderStrong : c.borderSubtle),
                        width: _focused ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          widget.data.label,
                          style: AppTypography.tabular(
                            AppTypography.meta(c)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.close_rounded,
                          size: 13,
                          color: _hovered ? c.textPrimary : c.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  final CaptureSuggestion suggestion;
  final bool highlighted;
  final VoidCallback onTap;

  const _SuggestionChip({
    required this.suggestion,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    return AppChoiceChip(
      label: suggestion.label,
      selected: highlighted,
      compact: !isMobile,
      dotToken: suggestion.colorToken,
      activeBorderColor: highlighted ? c.accentPrimary : null,
      onTap: onTap,
    );
  }
}

class _InlineIssueRow extends StatelessWidget {
  final String message;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _InlineIssueRow({
    required this.message,
    required this.isError,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.info_outline_rounded,
            size: 14,
            color: isError ? c.semanticDanger : c.semanticWarning,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: AppTypography.meta(c).copyWith(color: c.textPrimary),
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(width: 8),
            AppButton(
              label: actionLabel!,
              variant: AppButtonVariant.ghost,
              size: AppButtonSize.sm,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewTaskRow extends StatelessWidget {
  final int displayIndex;
  final CaptureLineItem item;
  final LocalDate refDate;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClearClosedStatus;

  const _PreviewTaskRow({
    required this.displayIndex,
    required this.item,
    required this.refDate,
    required this.isActive,
    required this.onTap,
    required this.onClearClosedStatus,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final titleStyle =
        isMobile ? AppTypography.bodyMobile(c) : AppTypography.bodyDesktop(c);

    final metaTokens = <({String label, bool inherited})>[];
    if (item.isEvent) {
      metaTokens.add((
        label: 'Событие',
        inherited: item.inheritedFields.contains('isEvent') &&
            !item.localFields.contains('isEvent'),
      ));
    }
    if (item.scheduledDate != null) {
      metaTokens.add((
        label:
            'План ${item.scheduledDate!.formatRelativeRussian(relativeTo: refDate)}',
        inherited: item.inheritedFields.contains('scheduledDate') &&
            !item.localFields.contains('scheduledDate'),
      ));
    }
    if (item.deadline != null) {
      metaTokens.add((
        label:
            'До ${item.deadline!.formatRelativeRussian(relativeTo: refDate)}',
        inherited: item.inheritedFields.contains('deadline') &&
            !item.localFields.contains('deadline'),
      ));
    }
    if (item.scheduledTime != null) {
      metaTokens.add((
        label: item.scheduledTime!,
        inherited: item.inheritedFields.contains('scheduledTime') &&
            !item.localFields.contains('scheduledTime'),
      ));
    }
    if (item.projectName != null) {
      final pLabel = item.sectionName != null
          ? '@${item.projectName} · ${item.sectionName}'
          : '@${item.projectName}';
      metaTokens.add((
        label: pLabel,
        inherited: item.inheritedFields.contains('project') &&
            !item.localFields.contains('project'),
      ));
    }
    if (item.isImportant) {
      metaTokens.add((
        label: 'Важно',
        inherited: item.inheritedFields.contains('isImportant') &&
            !item.localFields.contains('isImportant'),
      ));
    }
    if (item.isUrgent) {
      metaTokens.add((
        label: 'Срочно',
        inherited: item.inheritedFields.contains('isUrgent') &&
            !item.localFields.contains('isUrgent'),
      ));
    }
    for (final tag in item.tags) {
      final localTag = item.parseResult?.tags
              .any((t) => t.toLowerCase() == tag.toLowerCase()) ??
          false;
      metaTokens.add((label: '#$tag', inherited: !localTag));
    }

    final semanticParts = <String>[
      'Задача $displayIndex',
      item.title,
      for (final tok in metaTokens)
        tok.inherited ? 'унаследовано ${tok.label}' : tok.label,
      for (final issue in item.issues) issue.messageRu,
    ];

    return Semantics(
      button: true,
      label: semanticParts.join(', '),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: isActive ? c.selectedSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 24,
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '$displayIndex',
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.title,
                      style: AppTypography.tabular(titleStyle),
                    ),
                    if (metaTokens.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        children: <Widget>[
                          for (final tok in metaTokens)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (tok.inherited) ...<Widget>[
                                  Icon(
                                    Icons.subdirectory_arrow_right_rounded,
                                    size: 12,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 2),
                                ],
                                Text(
                                  tok.label,
                                  style: AppTypography.tabular(
                                    AppTypography.meta(c).copyWith(
                                      color: tok.inherited
                                          ? c.textSecondary
                                          : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                    for (final issue in item.issues)
                      _InlineIssueRow(
                        message: issue.messageRu,
                        isError: issue.isBlocking,
                        actionLabel: issue.code == 'event_closed_status'
                            ? 'Убрать статус'
                            : null,
                        onAction: issue.code == 'event_closed_status'
                            ? onClearClosedStatus
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
