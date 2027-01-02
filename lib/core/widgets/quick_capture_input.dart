import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/shell/quick_capture_dialog.dart' show dispatchCaptureResult;
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../data/db/app_database.dart';
import '../../features/multiwork/multiwork_providers.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_models.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../date/local_date.dart';
import '../parser/quick_capture_batch.dart';
import '../parser/russian_quick_capture_parser.dart';
import 'app_button.dart';

/// Shared helper to create a task + resolve `@project` + ensure/attach `#tags`
/// from a [QuickCaptureParseResult] via [TaskRepository] (and `SyncCoordinator`).
Future<String?> createTaskFromQuickCapture({
  required TaskRepository repo,
  required QuickCaptureParseResult parsed,
  required List<Project> projects,
  LocalDate? defaultScheduledDate,
  LocalDate? defaultDeadline,
  String? defaultAreaId,
  String? defaultProjectId,
  String? defaultSectionId,
  TaskStatus defaultStatus = TaskStatus.todo,
}) async {
  final title = parsed.cleanTitle.trim();
  if (title.isEmpty) return null;

  String? projectId = defaultProjectId;
  String? areaId = defaultAreaId;
  if (parsed.projectName != null) {
    final targetLower = parsed.projectName!.toLowerCase();
    final matched =
        projects
            .where((p) => p.name.toLowerCase() == targetLower)
            .firstOrNull ??
        projects
            .where((p) => p.name.toLowerCase().startsWith(targetLower))
            .firstOrNull;
    if (matched != null) {
      projectId = matched.id;
      if (matched.areaId != null) areaId = matched.areaId;
    }
  }

  final hasParsedDate =
      parsed.scheduledDate != null || parsed.deadline != null;
  final effectiveScheduled =
      parsed.scheduledDate ??
      (parsed.isEvent ? defaultDeadline : null) ??
      (hasParsedDate ? null : defaultScheduledDate);
  final effectiveDeadline = parsed.isEvent
      ? parsed.deadline
      : (parsed.deadline ?? (hasParsedDate ? null : defaultDeadline));

  final taskId = await repo.createTask(
    title: title,
    areaId: areaId,
    projectId: projectId,
    sectionId: projectId == defaultProjectId ? defaultSectionId : null,
    status: defaultStatus,
    isImportant: parsed.isImportant,
    isUrgent: parsed.isUrgent,
    isEvent: parsed.isEvent,
    scheduledDate: effectiveScheduled,
    scheduledTime: parsed.scheduledTime,
    deadline: effectiveDeadline,
  );

  for (final tagName in parsed.tags) {
    final tagId = await repo.ensureTag(tagName);
    await repo.setTaskTag(taskId: taskId, tagId: tagId, attached: true);
  }
  return taskId;
}

/// Height-matched `Несколько` toggle button matching `AppIconButton` (`32px`
/// desktop / `48px` mobile in dialogs, or explicit [height] in bottom bars).
/// When [compact] is `true`, renders a sleek square icon-only toggle.
class QuickCaptureBatchToggleButton extends StatefulWidget {
  final bool active;
  final VoidCallback? onPressed;
  final bool compact;
  final double? height;

  const QuickCaptureBatchToggleButton({
    super.key,
    required this.active,
    required this.onPressed,
    this.compact = false,
    this.height,
  });

  @override
  State<QuickCaptureBatchToggleButton> createState() =>
      _QuickCaptureBatchToggleButtonState();
}

class _QuickCaptureBatchToggleButtonState
    extends State<QuickCaptureBatchToggleButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final height =
        widget.height ?? (isMobile ? AppSpacing.touchTargetMobile : 32.0);
    final iconSize = isMobile ? 20.0 : 18.0;

    final bg = _pressed && enabled
        ? c.selectedSurface
        : (widget.active
              ? (widget.compact ? c.activeFill : c.selectedSurface)
              : (_hovered && enabled ? c.hoverFill : c.controlSurface));
    final border = _focused && enabled
        ? c.accentPrimary
        : (widget.active
              ? (widget.compact ? c.accentPrimary : c.borderStrong)
              : (_hovered && enabled ? c.borderStrong : c.borderSubtle));
    final fg = enabled
        ? (widget.active
              ? (widget.compact ? c.accentPrimary : c.textPrimary)
              : (_hovered ? c.textPrimary : c.textSecondary))
        : c.textMuted.withValues(alpha: 0.45);

    return Semantics(
      button: true,
      enabled: enabled,
      toggled: widget.active,
      label: widget.active
          ? 'Вернуться в режим одной задачи'
          : 'Несколько задач по строкам',
      child: Tooltip(
        message: widget.active
            ? 'Вернуться в режим одной задачи'
            : 'Несколько задач по строкам',
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: FocusableActionDetector(
            enabled: enabled,
            onShowFocusHighlight: (v) {
              if (_focused != v) setState(() => _focused = v);
            },
            shortcuts: const <ShortcutActivator, Intent>{
              SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed?.call();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown:
                  enabled ? (_) => setState(() => _pressed = true) : null,
              onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
              onTapCancel: () {
                if (_pressed) setState(() => _pressed = false);
              },
              onTap: widget.onPressed,
              child: AnimatedContainer(
                duration: AppSpacing.anim(context),
                curve: AppSpacing.animCurve,
                width: widget.compact ? height : null,
                height: height,
                padding: widget.compact
                    ? EdgeInsets.zero
                    : EdgeInsets.symmetric(horizontal: isMobile ? 12 : 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: enabled ? bg : bg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(
                    color: border,
                    width: _focused && enabled ? 1.5 : 1,
                  ),
                ),
                child: widget.compact
                    ? Icon(
                        Icons.playlist_add_rounded,
                        size: iconSize,
                        color: fg,
                      )
                    : Text(
                        'Несколько',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c).copyWith(
                          color: fg,
                          fontWeight:
                              widget.active ? FontWeight.w600 : FontWeight.w500,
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

/// Collapses multi-line batch text cleanly into a single line when toggling
/// back from batch mode to single-line mode.
String collapseBatchTextToSingleLine(String text) {
  final parts = text
      .split(RegExp(r'\r\n|\r|\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);
  return parts.join(' ');
}

/// Reusable multiline-capable text editor styled like `AppInput` for both the
/// unified Quick Capture dialog and the bottom Quick Capture bar (§1).
class QuickCaptureEditorField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final bool enabled;
  final bool isBatchMode;
  final bool hasError;
  final int maxBatchLines;
  final double? minHeight;
  final String hintText;
  final VoidCallback onSubmitSingle;
  final VoidCallback onSubmitBatch;
  final VoidCallback onShiftEnter;
  final ValueChanged<String>? onChanged;
  final KeyEventResult Function(FocusNode node, KeyEvent event)? onKeyEvent;

  const QuickCaptureEditorField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.autofocus = true,
    this.enabled = true,
    this.isBatchMode = false,
    this.hasError = false,
    this.maxBatchLines = 8,
    this.minHeight,
    this.hintText = 'Название, дата, время, #тег, @проект',
    required this.onSubmitSingle,
    required this.onSubmitBatch,
    required this.onShiftEnter,
    this.onChanged,
    this.onKeyEvent,
  });

  @override
  State<QuickCaptureEditorField> createState() =>
      _QuickCaptureEditorFieldState();
}

class _QuickCaptureEditorFieldState extends State<QuickCaptureEditorField> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChange);
    _focused = widget.focusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant QuickCaptureEditorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
      _focused = widget.focusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() => _focused = widget.focusNode.hasFocus);
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (widget.onKeyEvent != null) {
      final res = widget.onKeyEvent!(node, event);
      if (res != KeyEventResult.ignored) return res;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final isEnter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!isEnter) return KeyEventResult.ignored;

    final hardware = HardwareKeyboard.instance;
    final ctrlOrMeta = hardware.isControlPressed || hardware.isMetaPressed;
    final shift = hardware.isShiftPressed;

    // Do not hijack IME composing Enter.
    final composing = widget.controller.value.composing;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }

    if (ctrlOrMeta) {
      widget.onSubmitBatch();
      return KeyEventResult.handled;
    }

    if (shift) {
      widget.onShiftEnter();
      return KeyEventResult.handled;
    }

    if (!widget.isBatchMode) {
      widget.onSubmitSingle();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final baseStyle = isMobile
        ? AppTypography.bodyMobile(c)
        : AppTypography.bodyDesktop(c);
    final minVisualHeight =
        widget.minHeight ?? (isMobile ? AppSpacing.touchTargetMobile : 32.0);

    final borderColor = widget.hasError
        ? c.semanticDanger
        : (_focused && widget.enabled ? c.accentPrimary : c.borderSubtle);

    return Semantics(
      textField: true,
      enabled: widget.enabled,
      label: 'Текст задачи',
      child: Focus(
        onKeyEvent: _handleKey,
        child: AnimatedContainer(
          duration: AppSpacing.anim(context),
          curve: AppSpacing.animCurve,
          constraints: BoxConstraints(minHeight: minVisualHeight),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: widget.isBatchMode ? 8 : (isMobile ? 8 : 6),
          ),
          alignment: widget.isBatchMode
              ? Alignment.topLeft
              : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: widget.enabled
                ? c.controlSurface
                : c.controlSurface.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(
              color: borderColor,
              width: (_focused && widget.enabled) || widget.hasError ? 1.5 : 1,
            ),
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            expands: false,
            minLines: widget.isBatchMode ? 3 : 1,
            maxLines: widget.isBatchMode ? widget.maxBatchLines : 1,
            keyboardType: widget.isBatchMode
                ? TextInputType.multiline
                : TextInputType.text,
            textInputAction: widget.isBatchMode
                ? TextInputAction.newline
                : TextInputAction.done,
            inputFormatters: widget.isBatchMode
                ? null
                : <TextInputFormatter>[
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      if (newValue.text.contains('\n') ||
                          newValue.text.contains('\r')) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          widget.controller.value = newValue;
                        });
                      }
                      return newValue;
                    }),
                  ],
            cursorColor: c.accentPrimary,
            style: AppTypography.tabular(
              widget.enabled ? baseStyle : baseStyle.copyWith(color: c.textMuted),
            ),
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: widget.hintText,
              hintMaxLines: 1,
              hintStyle: baseStyle.copyWith(
                color: c.textMuted,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            onChanged: widget.onChanged,
            onSubmitted: (_) {
              if (!widget.isBatchMode) {
                widget.onSubmitSingle();
              }
            },
          ),
        ),
      ),
    );
  }
}

/// Sleek flat bottom Quick Capture bar powered by the unified batch parser &
/// commit pipeline (`RussianQuickCaptureBatchParser`, `createTasksBatch`,
/// `dispatchCaptureResult`).
class QuickCaptureInput extends ConsumerStatefulWidget {
  final CaptureContext initialContext;
  final String? hintText;
  final String? submitLabel;
  final AppButtonVariant submitVariant;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final String? disabledReason;
  final LocalDate? defaultScheduledDate;
  final String? defaultAreaId;
  final String? defaultProjectId;
  final TaskStatus defaultStatus;
  final VoidCallback? onCreated;

  const QuickCaptureInput({
    super.key,
    this.initialContext = const CaptureContext(),
    this.hintText,
    this.submitLabel,
    this.submitVariant = AppButtonVariant.primary,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.disabledReason,
    this.defaultScheduledDate,
    this.defaultAreaId,
    this.defaultProjectId,
    this.defaultStatus = TaskStatus.todo,
    this.onCreated,
  });

  @override
  ConsumerState<QuickCaptureInput> createState() => _QuickCaptureInputState();
}

class _QuickCaptureInputState extends ConsumerState<QuickCaptureInput> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;
  final ScrollController _previewScroll = ScrollController();

  String _lastText = '';
  bool _submitting = false;
  String? _submitError;
  String? _partialMessage;
  LocalDate _refDate = LocalDate.today();

  CaptureTokenMatch? _activeTokenMatch;
  List<CaptureSuggestion> _suggestions = const <CaptureSuggestion>[];
  int? _highlightedSuggestionIndex;
  int? _dismissedTokenStart;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  bool get _isBatchMode =>
      _controller.text.contains('\n') || _controller.text.contains('\r');

  @override
  void initState() {
    super.initState();
    _lastText = _controller.text;
    _controller.addListener(_onValueChanged);
  }

  @override
  void didUpdateWidget(covariant QuickCaptureInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(
        _onValueChanged,
      );
      _lastText = _controller.text;
      _controller.addListener(_onValueChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onValueChanged);
    _ownedController?.dispose();
    _ownedFocusNode?.dispose();
    _previewScroll.dispose();
    super.dispose();
  }

  CaptureContext _effectiveContext(
    List<Project> projects,
    List<Area> areas,
    List<Section> sections,
  ) {
    var ctx = widget.initialContext;
    if (widget.defaultScheduledDate != null && ctx.scheduledDate == null) {
      ctx = ctx.copyWith(scheduledDate: widget.defaultScheduledDate);
    }
    if (widget.defaultAreaId != null && ctx.areaId == null) {
      ctx = ctx.copyWith(areaId: widget.defaultAreaId);
    }
    if (widget.defaultProjectId != null && ctx.projectId == null) {
      ctx = ctx.copyWith(projectId: widget.defaultProjectId);
    }
    if (ctx.status == null && widget.defaultStatus != TaskStatus.todo) {
      ctx = ctx.copyWith(status: widget.defaultStatus.value);
    }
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
      if (s != null) ctx = ctx.copyWith(sectionName: s.name);
    }
    if (ctx.areaId != null && ctx.areaName == null) {
      final a = areas.where((e) => e.id == ctx.areaId).firstOrNull;
      if (a != null) ctx = ctx.copyWith(areaName: a.name);
    }
    return ctx;
  }

  void _onValueChanged() {
    final value = _controller.value;
    final textChanged = value.text != _lastText;
    if (textChanged) {
      _lastText = value.text;
      _dismissedTokenStart = null;
      _submitError = null;
      if (value.text.trim().isEmpty) {
        _partialMessage = null;
      }
    }
    _recomputeSuggestions(value);
    if (mounted) setState(() {});
  }

  void _recomputeSuggestions(TextEditingValue value) {
    final sel = value.selection;
    if (!widget.enabled ||
        !sel.isValid ||
        !sel.isCollapsed ||
        (value.composing.isValid && !value.composing.isCollapsed)) {
      _activeTokenMatch = null;
      _suggestions = const <CaptureSuggestion>[];
      _highlightedSuggestionIndex = null;
      return;
    }

    final match = RussianQuickCaptureBatchParser.matchCursorToken(
      value.text,
      sel.baseOffset,
    );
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

    final projects =
        ref.read(projectsProvider).asData?.value ?? const <Project>[];
    final tags = ref.read(tagsProvider).asData?.value ?? const <Tag>[];
    final projectRefs = projects
        .map(
          (p) => CaptureProjectRef(
            id: p.id,
            name: p.name,
            areaId: p.areaId,
            colorToken: p.colorToken,
            canCreate: ref.read(projectAccessEvaluatorProvider(p.id)).canCreate,
          ),
        )
        .toList(growable: false);
    final tagRefs = tags
        .map(
          (t) => CaptureTagRef(id: t.id, name: t.name, colorToken: t.colorToken),
        )
        .toList(growable: false);

    final next = RussianQuickCaptureBatchParser.buildSuggestions(
      match: match,
      projects: projectRefs,
      tags: tagRefs,
    );
    _activeTokenMatch = match;
    _suggestions = next;
    if (next.isEmpty) {
      _highlightedSuggestionIndex = null;
    } else if (_highlightedSuggestionIndex != null &&
        _highlightedSuggestionIndex! >= next.length) {
      _highlightedSuggestionIndex = next.length - 1;
    }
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
    _effectiveFocusNode.requestFocus();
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
    _effectiveFocusNode.requestFocus();
  }

  void _toggleBatchMode() {
    if (!widget.enabled || _submitting) return;
    if (_isBatchMode) {
      final collapsed = collapseBatchTextToSingleLine(_controller.text);
      _controller.value = TextEditingValue(
        text: collapsed,
        selection: TextSelection.collapsed(offset: collapsed.length),
      );
      _effectiveFocusNode.requestFocus();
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
    _effectiveFocusNode.requestFocus();
  }

  KeyEventResult _onEditorKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape &&
        _suggestions.isNotEmpty &&
        _activeTokenMatch != null) {
      setState(() {
        _dismissedTokenStart = _activeTokenMatch!.start;
        _suggestions = const <CaptureSuggestion>[];
        _highlightedSuggestionIndex = null;
      });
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
      final hasMod =
          hardware.isControlPressed ||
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
    _controller.selection = TextSelection(
      baseOffset: toOrig[start],
      extentOffset: toOrig[end],
    );
    _effectiveFocusNode.requestFocus();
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
    if (!widget.enabled || _submitting) return;
    final composing = _controller.value.composing;
    if (composing.isValid && !composing.isCollapsed) return;

    final projects =
        ref.read(projectsProvider).asData?.value ?? const <Project>[];
    final areas = ref.read(areasProvider).asData?.value ?? const <Area>[];
    final sections =
        ref.read(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.read(tagsProvider).asData?.value ?? const <Tag>[];

    final projectRefs = projects
        .map(
          (p) => CaptureProjectRef(
            id: p.id,
            name: p.name,
            areaId: p.areaId,
            colorToken: p.colorToken,
            canCreate: ref.read(projectAccessEvaluatorProvider(p.id)).canCreate,
          ),
        )
        .toList(growable: false);
    final sectionRefs = sections
        .map(
          (s) => CaptureSectionRef(
            id: s.id,
            projectId: s.projectId,
            name: s.name,
          ),
        )
        .toList(growable: false);

    final ctx = _effectiveContext(projects, areas, sections);
    final plan = RussianQuickCaptureBatchParser.parseBatch(
      _controller.text,
      context: ctx,
      relativeTo: LocalDate.today(),
      projects: projectRefs,
      sections: sectionRefs,
    );
    if (!plan.canSubmit) return;

    final taskItems = plan.taskItems;
    setState(() {
      _submitting = true;
      _submitError = null;
      _partialMessage = null;
    });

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

      if (commitResult.failedLineNumbers.isEmpty &&
          commitResult.createdTaskIds.isNotEmpty) {
        _controller.clear();
        _suggestions = const <CaptureSuggestion>[];
        _activeTokenMatch = null;
        _highlightedSuggestionIndex = null;
        setState(() => _submitting = false);
        widget.onCreated?.call();
        dispatchCaptureResult(
          context,
          ref,
          CaptureResult(
            createdTaskIds: commitResult.createdTaskIds,
            deferredSync: commitResult.deferredSync,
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
        final joined = remainingLines.join('\n');
        _controller.value = TextEditingValue(
          text: joined,
          selection: TextSelection.collapsed(offset: joined.length),
        );
        setState(() {
          _partialMessage = commitResult.summaryRu;
          _submitError =
              commitResult.errorsByLine.values.firstOrNull ??
              'Не удалось сохранить часть задач.';
          _submitting = false;
        });
        dispatchCaptureResult(
          context,
          ref,
          CaptureResult(
            createdTaskIds: commitResult.createdTaskIds,
            deferredSync: commitResult.deferredSync,
          ),
        );
        return;
      }

      setState(() {
        _submitError =
            commitResult.errorsByLine.values.firstOrNull ??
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mq = MediaQuery.of(context);
    final isMobile = mq.size.width < AppSpacing.desktopBreakpoint;
    final isDesktop = !isMobile;

    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final sections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    ref.watch(tagsProvider);

    final today = LocalDate.today();
    if (today != _refDate) _refDate = today;

    final projectRefs = projects
        .map(
          (p) => CaptureProjectRef(
            id: p.id,
            name: p.name,
            areaId: p.areaId,
            colorToken: p.colorToken,
            canCreate: ref
                .watch(projectAccessEvaluatorProvider(p.id))
                .canCreate,
          ),
        )
        .toList(growable: false);
    final sectionRefs = sections
        .map(
          (s) => CaptureSectionRef(
            id: s.id,
            projectId: s.projectId,
            name: s.name,
          ),
        )
        .toList(growable: false);

    final ctx = _effectiveContext(projects, areas, sections);
    final plan = RussianQuickCaptureBatchParser.parseBatch(
      _controller.text,
      context: ctx,
      relativeTo: _refDate,
      projects: projectRefs,
      sections: sectionRefs,
    );

    final taskItems = plan.taskItems;
    final blockingHeaderIssues = plan.headers
        .expand((h) => h.issues)
        .where((i) => i.isBlocking)
        .toList(growable: false);
    final showPreview = _isBatchMode &&
        plan.lines.length >= 2 &&
        (taskItems.isNotEmpty || blockingHeaderIssues.isNotEmpty);
    final maxPreviewHeight = math.max(
      96.0,
      math.min(220.0, mq.size.height * 0.35),
    );
    final activeLineNumber = _currentCursorLineNumber();
    final singleLineIssues = !showPreview
        ? plan.lines
              .expand((l) => l.issues)
              .where((i) => i.isBlocking)
              .toList(growable: false)
        : const <CaptureLineIssue>[];

    final effectiveHint = !widget.enabled
        ? (widget.disabledReason ?? 'Нет права создавать задачи')
        : (_isBatchMode ? 'По задаче на строку' : widget.hintText ?? 'Новая задача');
    final submitText = _submitting
        ? 'Создаём…'
        : (plan.totalTaskCount > 1
              ? 'Создать ${plan.totalTaskCount}'
              : (widget.submitLabel ?? 'Создать'));
    final canSubmit = widget.enabled && !_submitting && plan.canSubmit;
    final controlHeight = isMobile ? AppSpacing.touchTargetMobile : 32.0;
    final isNarrowPhone = mq.size.width < 380 || (isMobile && mq.textScaler.scale(14) > 18);

    return Tooltip(
      message: !widget.enabled ? (widget.disabledReason ?? '') : '',
      child: Container(
        decoration: BoxDecoration(
          color: c.bgSurface1,
          border: Border(top: BorderSide(color: c.borderSubtle, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            primary: false,
            reverse: true,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.pagePadding(isDesktop),
              vertical: 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (showPreview) ...<Widget>[
                  _BarPreviewSection(
                    plan: plan,
                    refDate: _refDate,
                    activeLineNumber: activeLineNumber,
                    maxHeight: maxPreviewHeight,
                    scrollController: _previewScroll,
                    onTapLine: _selectSourceLine,
                  ),
                  const SizedBox(height: 8),
                ],
                if (_suggestions.isNotEmpty) ...<Widget>[
                  SizedBox(
                    height: isMobile ? AppSpacing.touchTargetMobile : 32,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          for (var i = 0; i < _suggestions.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _BarSuggestionChip(
                              suggestion: _suggestions[i],
                              highlighted: _highlightedSuggestionIndex == i,
                              onTap: () => _applySuggestion(_suggestions[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_partialMessage != null ||
                    _submitError != null ||
                    singleLineIssues.isNotEmpty) ...<Widget>[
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
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 14,
                            color: c.semanticDanger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _submitError!,
                              style: AppTypography.meta(
                                c,
                              ).copyWith(color: c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final issue in singleLineIssues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 14,
                            color: c.semanticDanger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              issue.messageRu,
                              style: AppTypography.meta(
                                c,
                              ).copyWith(color: c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                Row(
                  crossAxisAlignment: _isBatchMode
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: QuickCaptureEditorField(
                        controller: _controller,
                        focusNode: _effectiveFocusNode,
                        autofocus: widget.autofocus,
                        enabled: widget.enabled && !_submitting,
                        isBatchMode: _isBatchMode,
                        hasError:
                            _submitError != null || singleLineIssues.isNotEmpty,
                        maxBatchLines: isMobile ? 4 : 6,
                        minHeight: controlHeight,
                        hintText: effectiveHint,
                        onSubmitSingle: _submit,
                        onSubmitBatch: _submit,
                        onShiftEnter: _insertLineBreakAtCaret,
                        onKeyEvent: _onEditorKeyEvent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    QuickCaptureBatchToggleButton(
                      active: _isBatchMode,
                      compact: true,
                      height: controlHeight,
                      onPressed: widget.enabled && !_submitting
                          ? _toggleBatchMode
                          : null,
                    ),
                    const SizedBox(width: 8),
                    if (isNarrowPhone)
                      _BarCompactSubmitButton(
                        height: controlHeight,
                        count: plan.totalTaskCount,
                        submitting: _submitting,
                        enabled: canSubmit,
                        tooltip: submitText,
                        onPressed: canSubmit ? _submit : null,
                      )
                    else
                      SizedBox(
                        height: controlHeight,
                        child: AppButton(
                          label: submitText,
                          variant: widget.submitVariant,
                          size: AppButtonSize.sm,
                          onPressed: canSubmit ? _submit : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarCompactSubmitButton extends StatelessWidget {
  final double height;
  final int count;
  final bool submitting;
  final bool enabled;
  final String tooltip;
  final VoidCallback? onPressed;

  const _BarCompactSubmitButton({
    required this.height,
    required this.count,
    required this.submitting,
    required this.enabled,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = enabled
        ? c.accentPrimary
        : c.accentPrimary.withValues(alpha: 0.45);
    final fg = enabled
        ? c.accentForeground
        : c.accentForeground.withValues(alpha: 0.65);

    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            child: SizedBox(
              width: count > 1 ? null : height,
              height: height,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: count > 1 ? 10 : 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (submitting)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fg,
                        ),
                      )
                    else
                      Icon(Icons.arrow_upward_rounded, size: 18, color: fg),
                    if (!submitting && count > 1) ...[
                      const SizedBox(width: 4),
                      Text(
                        '$count',
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            color: fg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarSuggestionChip extends StatelessWidget {
  final CaptureSuggestion suggestion;
  final bool highlighted;
  final VoidCallback onTap;

  const _BarSuggestionChip({
    required this.suggestion,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    return Material(
      color: highlighted ? c.selectedSurface : c.controlSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        side: BorderSide(
          color: highlighted ? c.accentPrimary : c.borderSubtle,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        child: Container(
          height: isMobile ? AppSpacing.touchTargetMobile : 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (suggestion.colorToken != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: c.dotColor(suggestion.colorToken),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                suggestion.label,
                style: AppTypography.meta(c).copyWith(color: c.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarPreviewSection extends StatelessWidget {
  final CaptureBatchPlan plan;
  final LocalDate refDate;
  final int activeLineNumber;
  final double maxHeight;
  final ScrollController scrollController;
  final ValueChanged<CaptureLineItem> onTapLine;

  const _BarPreviewSection({
    required this.plan,
    required this.refDate,
    required this.activeLineNumber,
    required this.maxHeight,
    required this.scrollController,
    required this.onTapLine,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final taskItems = plan.taskItems;
    final blockingHeaderIssues = plan.headers
        .expand((h) => h.issues)
        .where((i) => i.isBlocking)
        .toList(growable: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Предпросмотр · ${taskItems.length}',
              style: AppTypography.tabular(AppTypography.sectionTitle(c)),
            ),
          ],
        ),
        for (final issue in blockingHeaderIssues)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 13,
                  color: c.semanticDanger,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    issue.messageRu,
                    style: AppTypography.meta(c).copyWith(color: c.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        if (taskItems.isNotEmpty) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Scrollbar(
              controller: scrollController,
              child: ListView.builder(
                controller: scrollController,
                shrinkWrap: true,
                itemCount: taskItems.length,
                itemBuilder: (ctx, index) {
                  final item = taskItems[index];
                  final tokens = <({String label, bool inherited})>[
                  if (item.isEvent)
                    (
                      label: 'Событие',
                      inherited:
                          item.inheritedFields.contains('isEvent') &&
                          !item.localFields.contains('isEvent'),
                    ),
                  if (item.scheduledDate != null)
                    (
                      label:
                          'План ${item.scheduledDate!.formatRelativeRussian(relativeTo: refDate)}',
                      inherited:
                          item.inheritedFields.contains('scheduledDate') &&
                          !item.localFields.contains('scheduledDate'),
                    ),
                  if (item.deadline != null)
                    (
                      label:
                          'До ${item.deadline!.formatRelativeRussian(relativeTo: refDate)}',
                      inherited:
                          item.inheritedFields.contains('deadline') &&
                          !item.localFields.contains('deadline'),
                    ),
                  if (item.scheduledTime != null)
                    (
                      label: item.scheduledTime!,
                      inherited:
                          item.inheritedFields.contains('scheduledTime') &&
                          !item.localFields.contains('scheduledTime'),
                    ),
                  if (item.projectName != null)
                    (
                      label: item.sectionName != null
                          ? '@${item.projectName} · ${item.sectionName}'
                          : '@${item.projectName}',
                      inherited:
                          item.inheritedFields.contains('project') &&
                          !item.localFields.contains('project'),
                    ),
                  if (item.isImportant)
                    (
                      label: 'Важно',
                      inherited:
                          item.inheritedFields.contains('isImportant') &&
                          !item.localFields.contains('isImportant'),
                    ),
                  if (item.isUrgent)
                    (
                      label: 'Срочно',
                      inherited:
                          item.inheritedFields.contains('isUrgent') &&
                          !item.localFields.contains('isUrgent'),
                    ),
                  for (final tag in item.tags)
                    (
                      label: '#$tag',
                      inherited:
                          !(item.parseResult?.tags.any(
                                (t) => t.toLowerCase() == tag.toLowerCase(),
                              ) ??
                              false),
                    ),
                ];

                return InkWell(
                  onTap: () => onTapLine(item),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: item.lineNumber == activeLineNumber
                          ? c.selectedSurface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(
                              '${index + 1}',
                              style: AppTypography.tabular(
                                AppTypography.meta(
                                  c,
                                ).copyWith(color: c.textMuted),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: AppTypography.tabular(
                                  AppTypography.bodyDesktop(c),
                                ),
                              ),
                              if (tokens.isNotEmpty)
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 2,
                                  children: [
                                    for (final tok in tokens)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (tok.inherited) ...[
                                            Icon(
                                              Icons
                                                  .subdirectory_arrow_right_rounded,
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
                              for (final issue in item.issues)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      Icon(
                                        issue.isBlocking
                                            ? Icons.error_outline_rounded
                                            : Icons.info_outline_rounded,
                                        size: 13,
                                        color: issue.isBlocking
                                            ? c.semanticDanger
                                            : c.semanticWarning,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          issue.messageRu,
                                          style: AppTypography.meta(
                                            c,
                                          ).copyWith(color: c.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        ],
        const SizedBox(height: 6),
        Divider(color: c.borderSubtle, height: 1),
      ],
    );
  }
}
