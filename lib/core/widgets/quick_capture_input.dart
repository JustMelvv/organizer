import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../data/db/app_database.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_models.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/task_editor_dialog.dart';
import '../date/local_date.dart';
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
    final matched = projects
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
  final effectiveScheduled = parsed.scheduledDate ??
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

/// Smart quick-capture input with live Russian NLP token chips, `@project`/`#tag`
/// autocomplete, and one-click token dismissal.
class QuickCaptureInput extends ConsumerStatefulWidget {
  final String hintText;
  final String submitLabel;
  final AppButtonVariant submitVariant;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final LocalDate? defaultScheduledDate;
  final String? defaultAreaId;
  final String? defaultProjectId;
  final TaskStatus defaultStatus;
  final VoidCallback? onCreated;

  const QuickCaptureInput({
    super.key,
    required this.hintText,
    this.submitLabel = 'Добавить',
    this.submitVariant = AppButtonVariant.primary,
    this.controller,
    this.focusNode,
    this.autofocus = false,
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
  final Set<int> _ignoredStarts = <int>{};
  String _lastText = '';
  bool _focused = false;
  bool _submitting = false;
  bool _showSyntaxHint = false;
  String? _errorText;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _effectiveFocusNode.addListener(_onFocusChanged);
    _focused = _effectiveFocusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant QuickCaptureInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChanged);
      _effectiveFocusNode.addListener(_onFocusChanged);
      _focused = _effectiveFocusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _effectiveFocusNode.removeListener(_onFocusChanged);
    _ownedController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) {
      setState(() => _focused = _effectiveFocusNode.hasFocus);
    }
  }

  void _onTextChanged() {
    final text = _controller.text;
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
    if (text != _lastText) {
      _lastText = text;
      _ignoredStarts.removeWhere((s) => s >= text.length);
      if (mounted) setState(() {});
    }
  }

  Future<void> _openDetailedEditor() async {
    final createdId = await showTaskEditorDialog(
      context,
      initialScheduledDate: widget.defaultScheduledDate,
      initialAreaId: widget.defaultAreaId,
      initialProjectId: widget.defaultProjectId,
      initialStatus: widget.defaultStatus,
    );
    if (createdId != null) {
      widget.onCreated?.call();
    }
  }

  Future<void> _submit(List<Project> projects) async {
    if (_submitting) return;
    final text = _controller.text;
    if (text.trim().isEmpty) {
      return;
    }

    final parsed = RussianQuickCaptureParser.parse(
      text,
      knownProjectNames: projects.map((p) => p.name).toList(),
      ignoredTokenStarts: _ignoredStarts,
    );
    final effectiveParsed = parsed.cleanTitle.isEmpty
        ? QuickCaptureParseResult(
            cleanTitle: text.trim(),
            scheduledDate: null,
            scheduledTime: null,
            deadline: null,
            isImportant: false,
            isUrgent: false,
            tags: const <String>[],
            projectName: null,
            tokens: const <ParsedTokenSpan>[],
          )
        : parsed;

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await createTaskFromQuickCapture(
        repo: ref.read(taskRepositoryProvider),
        parsed: effectiveParsed,
        projects: projects,
        defaultScheduledDate: widget.defaultScheduledDate,
        defaultAreaId: widget.defaultAreaId,
        defaultProjectId: widget.defaultProjectId,
        defaultStatus: widget.defaultStatus,
      );
      if (!mounted) return;
      _controller.clear();
      _ignoredStarts.clear();
      widget.onCreated?.call();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorText = 'Не удалось сохранить задачу. Проверьте текст и повторите.',
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  List<(String label, String replacement)> _computeSuggestions(
    String text,
    List<Project> projects,
    List<Tag> tags,
  ) {
    final projectMatch = RegExp(r'(?:^|\s)@([^\s]*)$').firstMatch(text);
    if (projectMatch != null) {
      final prefix = projectMatch.group(1)!.toLowerCase();
      return projects
          .where((p) => p.name.toLowerCase().contains(prefix))
          .take(5)
          .map((p) {
            final formatted = p.name.contains(' ') ? '@"${p.name}" ' : '@${p.name} ';
            return ('@${p.name}', formatted);
          })
          .toList();
    }
    final tagMatch = RegExp(r'(?:^|\s)#([^\s]*)$').firstMatch(text);
    if (tagMatch != null) {
      final prefix = tagMatch.group(1)!.toLowerCase();
      return tags
          .where((t) => t.name.toLowerCase().contains(prefix))
          .take(5)
          .map((t) => ('#${t.name}', '#${t.name} '))
          .toList();
    }
    return const <(String, String)>[];
  }

  void _applySuggestion(String replacement) {
    final text = _controller.text;
    final match = RegExp(r'[@#][^\s]*$').firstMatch(text);
    if (match == null) return;
    final nextText =
        text.substring(0, match.start) + replacement;
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    _effectiveFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final text = _controller.text;
    final parsed = text.trim().isEmpty
        ? null
        : RussianQuickCaptureParser.parse(
            text,
            knownProjectNames: projects.map((p) => p.name).toList(),
            ignoredTokenStarts: _ignoredStarts,
          );
    final suggestions = _computeSuggestions(text, projects, tags);

    final hasTopBar = _errorText != null ||
        _showSyntaxHint ||
        suggestions.isNotEmpty ||
        (parsed != null && parsed.tokens.isNotEmpty);

    return AnimatedContainer(
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: _errorText != null
              ? c.semanticDanger
              : (_focused ? c.accentPrimary : c.borderSubtle),
          width: _focused || _errorText != null ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (hasTopBar)
            KeyedSubtree(
              key: const ValueKey<String>('quick_capture_top_bar'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (_errorText != null) ...<Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.error_outline_rounded,
                                size: 14,
                                color: c.semanticDanger,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _errorText!,
                                  style: AppTypography.meta(c)
                                      .copyWith(color: c.semanticDanger),
                                ),
                              ),
                            ],
                          ),
                          if (_showSyntaxHint ||
                              suggestions.isNotEmpty ||
                              (parsed != null && parsed.tokens.isNotEmpty))
                            const SizedBox(height: 6),
                        ],
                        if (_showSyntaxHint) ...<Widget>[
                          Text(
                            'Подсказка: завтра · 14:00 · до пт · !важно · #тег · @проект',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11.5,
                              color: c.textSecondary,
                            ),
                          ),
                          if (suggestions.isNotEmpty ||
                              (parsed != null && parsed.tokens.isNotEmpty))
                            const SizedBox(height: 6),
                        ],
                        if (suggestions.isNotEmpty)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: <Widget>[
                                for (final (label, repl) in suggestions) ...<Widget>[
                                  GestureDetector(
                                    onTap: () => _applySuggestion(repl),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.controlSurface,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: c.borderStrong,
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        style: AppTypography.meta(c).copyWith(
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                              ],
                            ),
                          ),
                        if (suggestions.isNotEmpty &&
                            parsed != null &&
                            parsed.tokens.isNotEmpty)
                          const SizedBox(height: 6),
                        if (parsed != null && parsed.tokens.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: <Widget>[
                              for (final token in parsed.tokens)
                                _ParsedTokenChip(
                                  token: token,
                                  onDismiss: () {
                                    setState(
                                      () => _ignoredStarts.add(token.start),
                                    );
                                    _effectiveFocusNode.requestFocus();
                                  },
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  Divider(color: c.borderSubtle, height: 1),
                ],
              ),
            ),
          Padding(
            key: const ValueKey<String>('quick_capture_input_row'),
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3.0),
                      child: TextField(
                        key: const ValueKey<String>('quick_capture_text_field'),
                        controller: _controller,
                        focusNode: _effectiveFocusNode,
                        autofocus: widget.autofocus,
                        maxLines: 1,
                        textAlignVertical: TextAlignVertical.center,
                        cursorColor: c.accentPrimary,
                        style: AppTypography.tabular(
                          AppTypography.bodyDesktop(c).copyWith(
                            height: 1.25,
                            leadingDistribution: TextLeadingDistribution.even,
                          ),
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: widget.hintText,
                          hintStyle: AppTypography.bodyDesktop(c).copyWith(
                            height: 1.25,
                            leadingDistribution: TextLeadingDistribution.even,
                            color: c.textMuted,
                          ),
                        ),
                        onSubmitted: (_) => _submit(projects),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Подсказка синтаксиса',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(30, 30),
                    fixedSize: const Size(30, 30),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(
                    Icons.help_outline_rounded,
                    size: 16,
                    color: _showSyntaxHint ? c.accentPrimary : c.textMuted,
                  ),
                  onPressed: () =>
                      setState(() => _showSyntaxHint = !_showSyntaxHint),
                ),
                IconButton(
                  tooltip: 'Подробно',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(30, 30),
                    fixedSize: const Size(30, 30),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                  onPressed: _submitting ? null : _openDetailedEditor,
                ),
                const SizedBox(width: 4),
                AppButton(
                  label: _submitting ? '...' : widget.submitLabel,
                  variant: widget.submitVariant,
                  size: AppButtonSize.sm,
                  onPressed: _submitting ? null : () => _submit(projects),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ParsedTokenChip extends StatelessWidget {
  final ParsedTokenSpan token;
  final VoidCallback onDismiss;

  const _ParsedTokenChip({
    required this.token,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Color color = switch (token.kind) {
      QuickTokenKind.deadline ||
      QuickTokenKind.urgent =>
        c.semanticDanger,
      QuickTokenKind.important => c.semanticImportant,
      _ => c.textSecondary,
    };
    final Color chipBg = c.subtleBadgeSurface;
    final Color chipBorder = c.borderSubtle;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: chipBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: chipBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            token.displayLabel,
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onDismiss,
            child: Icon(Icons.close_rounded, size: 11, color: color),
          ),
        ],
      ),
    );
  }
}
