import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../platform/platform_info.dart';
import '../../data/health_repository.dart';
import '../health_providers.dart';

/// Opens the Markdown daily note editor for [date] inside the current branch
/// navigator so the navigation shell and window header remain visible.
Future<void> openDailyNoteEditor(BuildContext context, LocalDate date) {
  final isMobile =
      MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
  return Navigator.of(context, rootNavigator: isMobile).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => DailyNoteEditorScreen(date: date),
    ),
  );
}

/// Full-screen distraction-free Markdown editor & reader for a day's note.
class DailyNoteEditorScreen extends ConsumerStatefulWidget {
  final LocalDate date;

  const DailyNoteEditorScreen({
    super.key,
    required this.date,
  });

  @override
  ConsumerState<DailyNoteEditorScreen> createState() =>
      _DailyNoteEditorScreenState();
}

class _DailyNoteEditorScreenState extends ConsumerState<DailyNoteEditorScreen> {
  late final TextEditingController _controller;
  late final HealthRepository _repo;
  Timer? _saveDebounce;
  bool _previewMode = false;
  bool _dirty = false;
  bool _saving = false;
  String _lastPersisted = '';
  int _editRevision = 0;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(healthRepositoryProvider);
    final log = ref.read(healthLogsMapProvider)[widget.date];
    final initial =
        (log != null && log.deletedAt == null) ? (log.notesMd ?? '') : '';
    _controller = TextEditingController(text: initial);
    _lastPersisted = initial.trim();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    if (_controller.text.trim() != _lastPersisted) {
      unawaited(_repo.setNotes(widget.date, _controller.text));
    }
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _saveDebounce?.cancel();
    _editRevision++;
    if (mounted) {
      setState(() {
        _dirty = true;
        _saveError = null;
      });
    }
    _saveDebounce = Timer(const Duration(milliseconds: 450), _flushSave);
  }

  Future<void> _flushSave() async {
    _saveDebounce?.cancel();
    final rev = _editRevision;
    final rawText = _controller.text;
    final trimmed = rawText.trim();
    if (trimmed == _lastPersisted && _saveError == null) {
      if (mounted && _dirty && rev == _editRevision) {
        setState(() => _dirty = false);
      }
      return;
    }
    if (mounted) {
      setState(() {
        _saving = true;
        _saveError = null;
      });
    }
    try {
      await _repo.setNotes(widget.date, rawText);
      _lastPersisted = trimmed;
      if (!mounted) return;
      if (rev == _editRevision) {
        setState(() {
          _saving = false;
          _dirty = false;
        });
      } else {
        // User continued editing while write was in flight; schedule follow-up save
        setState(() {
          _saving = false;
          _dirty = true;
        });
        _saveDebounce?.cancel();
        _saveDebounce = Timer(const Duration(milliseconds: 300), _flushSave);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = true;
        _saveError = 'Ошибка сохранения';
      });
    }
  }

  Future<void> _handleBack() async {
    await _flushSave();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _insertSnippet(String prefix, {String suffix = ''}) {
    final value = _controller.value;
    final sel = value.selection;
    final text = value.text;
    if (!sel.isValid) {
      final insertion = '$prefix$suffix';
      _controller.value = TextEditingValue(
        text: '$text$insertion',
        selection: TextSelection.collapsed(
          offset: text.length + prefix.length,
        ),
      );
      _onChanged(_controller.text);
      return;
    }
    final selected = sel.textInside(text);
    final replacement = '$prefix$selected$suffix';
    final nextText = text.replaceRange(sel.start, sel.end, replacement);
    final cursor = sel.isCollapsed
        ? sel.start + prefix.length
        : sel.start + replacement.length;
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _onChanged(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBack();
      },
      child: Scaffold(
        backgroundColor: c.bgCanvas,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Header: Back button left of the full date + Preview toggle
              Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.pagePadding(!isMobile),
                  isMobile ? AppSpacing.md : AppSpacing.lg,
                  AppSpacing.pagePadding(!isMobile),
                  AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: c.bgCanvas,
                  border: Border(
                    bottom: BorderSide(color: c.borderSubtle, width: 1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    AppIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Назад',
                      onPressed: _handleBack,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            widget.date.formatFullRussian(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.screenTitle(c).copyWith(
                              fontSize: isMobile ? 17 : 20,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  _saveError != null
                                      ? _saveError!
                                      : (_saving || _dirty
                                          ? 'Сохранение...'
                                          : 'Заметка дня · Markdown'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11.5,
                                    color: _saveError != null
                                        ? c.semanticDanger
                                        : c.textMuted,
                                  ),
                                ),
                              ),
                              if (_saveError != null) ...<Widget>[
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: _flushSave,
                                  child: Text(
                                    'Повторить',
                                    style: AppTypography.meta(c).copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.accentPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: _previewMode ? 'Редактор' : 'Просмотр',
                      icon: _previewMode
                          ? Icons.edit_outlined
                          : Icons.visibility_outlined,
                      size: AppButtonSize.sm,
                      variant: AppButtonVariant.secondary,
                      onPressed: () async {
                        if (!_previewMode) {
                          await _flushSave();
                        }
                        if (mounted) {
                          setState(() => _previewMode = !_previewMode);
                        }
                      },
                    ),
                  ],
                ),
              ),
              // Markdown quick-format bar in edit mode
              if (!_previewMode)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 14 : 24,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSurface1,
                    border: Border(
                      bottom: BorderSide(color: c.borderSubtle, width: 1),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _MdFormatChip(
                          label: 'H1',
                          tooltip: 'Заголовок',
                          onTap: () => _insertSnippet('# '),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: 'H2',
                          tooltip: 'Подзаголовок',
                          onTap: () => _insertSnippet('## '),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: isMobile ? 'B' : 'Жирный',
                          tooltip: 'Жирный текст',
                          onTap: () => _insertSnippet('**', suffix: '**'),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: isMobile ? 'I' : 'Курсив',
                          tooltip: 'Курсив',
                          onTap: () => _insertSnippet('*', suffix: '*'),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: isMobile ? '•' : 'Список',
                          tooltip: 'Пункт списка',
                          onTap: () => _insertSnippet('- '),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: isMobile ? '☐' : 'Чекбокс',
                          tooltip: 'Задача в заметке',
                          onTap: () => _insertSnippet('- [ ] '),
                        ),
                        const SizedBox(width: 6),
                        _MdFormatChip(
                          label: isMobile ? '>' : 'Цитата',
                          tooltip: 'Цитата',
                          onTap: () => _insertSnippet('> '),
                        ),
                      ],
                    ),
                  ),
                ),
              // Editor / Preview body
              Expanded(
                child: _previewMode
                    ? SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 16 : 32,
                          vertical: 20,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _controller.text.trim().isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 40),
                                    child: Text(
                                      'Заметка за этот день пока пуста.',
                                      style: AppTypography.bodyDesktop(c)
                                          .copyWith(color: c.textMuted),
                                    ),
                                  )
                                : MarkdownBody(
                                    data: _controller.text,
                                    selectable: true,
                                    onTapLink: (_, href, _) {
                                      if (href == null) return;
                                      final uri = Uri.tryParse(href);
                                      if (uri != null) launchUrl(uri);
                                    },
                                    styleSheet: MarkdownStyleSheet(
                                      h1: AppTypography.screenTitle(c)
                                          .copyWith(fontSize: 22),
                                      h2: AppTypography.sectionTitle(c)
                                          .copyWith(fontSize: 17),
                                      h3: AppTypography.sectionTitle(c),
                                      p: AppTypography.bodyDesktop(c)
                                          .copyWith(height: 1.55, fontSize: 14.5),
                                      listBullet: AppTypography.bodyDesktop(c)
                                          .copyWith(color: c.accentPrimary),
                                      blockquote: AppTypography.bodyDesktop(c)
                                          .copyWith(color: c.textSecondary),
                                      blockquoteDecoration: BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: c.accentPrimary,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                      a: AppTypography.bodyDesktop(c).copyWith(
                                        color: c.accentPrimary,
                                        decoration: TextDecoration.underline,
                                      ),
                                      code: AppTypography.meta(c).copyWith(
                                        color: c.textPrimary,
                                        backgroundColor: c.bgSurface2,
                                      ),
                                      codeblockDecoration: BoxDecoration(
                                        color: c.bgSurface1,
                                        borderRadius: BorderRadius.circular(8),
                                        border:
                                            Border.all(color: c.borderSubtle),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      )
                    : Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 16 : 32,
                          vertical: 16,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: TextField(
                              controller: _controller,
                              autofocus: PlatformInfo.isDesktop,
                              expands: true,
                              maxLines: null,
                              textAlignVertical: TextAlignVertical.top,
                              onChanged: _onChanged,
                              style: AppTypography.bodyDesktop(c).copyWith(
                                fontSize: isMobile ? 15.5 : 14.5,
                                height: 1.55,
                                color: c.textPrimary,
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                fillColor: c.bgCanvas,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                hintText:
                                    '# Итоги и мысли дня\n\nЗапишите самочувствие, энергию, ключевые наблюдения...',
                                hintStyle: AppTypography.bodyDesktop(c).copyWith(
                                  fontSize: isMobile ? 15 : 14,
                                  color: c.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MdFormatChip extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  const _MdFormatChip({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (PlatformInfo.isMobile) {
            HapticFeedback.selectionClick();
          }
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: c.bgSurface2,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: c.borderSubtle, width: 1),
          ),
          child: Text(
            label,
            style: AppTypography.meta(c).copyWith(
              fontSize: 11.5,
              color: c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
