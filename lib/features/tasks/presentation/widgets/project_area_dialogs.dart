import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/sync/sync_status.dart';
import '../../../../data/sync/webdav_client.dart';
import '../../../multiwork/multiwork_models.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../../multiwork/multiwork_repository.dart';
import '../../../multiwork/project_notification_settings_dialog.dart';
import '../tasks_providers.dart';

void _announce(BuildContext context, String message) {
  final view = View.maybeOf(context);
  if (view != null) {
    SemanticsService.sendAnnouncement(view, message, TextDirection.ltr);
  }
}

/// Minimalist dialog for creating a Life Area.
Future<void> showCreateAreaDialog(
  BuildContext context, {
  required Future<void> Function(String name, String colorToken) onSubmit,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Новая сфера жизни',
      hintText: 'Например: Работа, Здоровье, Личное',
      submitLabel: 'Создать сферу',
      showColorPicker: true,
      onSubmit: (name, colorToken, _) => onSubmit(name, colorToken),
    ),
  );
}

/// Minimalist dialog for editing an existing Life Area.
Future<void> showEditAreaDialog(
  BuildContext context, {
  required Area area,
  required Future<void> Function(String name, String colorToken) onSubmit,
  Future<bool> Function()? onDelete,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Редактировать сферу',
      hintText: 'Название сферы',
      submitLabel: 'Сохранить',
      showColorPicker: true,
      initialName: area.name,
      initialColorToken: area.colorToken,
      onSubmit: (name, colorToken, _) => onSubmit(name, colorToken),
      onDelete: onDelete,
    ),
  );
}

/// Opens [ProjectEntryDialog] to create a local project or join a Multiwork
/// project by invite code (§5).
Future<void> showCreateProjectDialog(
  BuildContext context, {
  required List<Area> areas,
  String? initialAreaId,
  required Future<void> Function(String name, String colorToken, String? areaId)
      onSubmit,
  void Function(String projectId)? onJoinedProject,
  bool openJoinTab = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => ProjectEntryDialog(
      areas: areas,
      initialAreaId: initialAreaId,
      onCreate: onSubmit,
      onJoinedProject: onJoinedProject,
      openJoinTab: openJoinTab,
    ),
  );
}

/// Opens [ProjectSettingsDialog] with `Общие | Команда` tabs (§5).
Future<void> showEditProjectDialog(
  BuildContext context, {
  required Project project,
  required List<Area> areas,
  required Future<void> Function(String name, String colorToken, String? areaId)
      onSubmit,
  Future<bool> Function()? onDelete,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => ProjectSettingsDialog(
      project: project,
      areas: areas,
      onSubmit: onSubmit,
      onDelete: onDelete,
    ),
  );
}

/// Minimalist dialog for creating a Section inside a Project.
Future<void> showCreateSectionDialog(
  BuildContext context, {
  required Future<void> Function(String name) onSubmit,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Новая секция',
      hintText: 'Например: План, В работе, Идеи',
      submitLabel: 'Добавить секцию',
      showColorPicker: false,
      onSubmit: (name, _, _) => onSubmit(name),
    ),
  );
}

/// Minimalist dialog for renaming an existing Project or Area Section.
Future<void> showRenameSectionDialog(
  BuildContext context, {
  required String initialName,
  required Future<void> Function(String name) onSubmit,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Переименовать секцию',
      hintText: 'Название секции',
      submitLabel: 'Сохранить',
      showColorPicker: false,
      initialName: initialName,
      onSubmit: (name, _, _) => onSubmit(name),
    ),
  );
}

/// Dialog for managing sections: inline renaming, drag-and-drop or button
/// reordering, and deletion with confirmation.
Future<void> showManageSectionsDialog(
  BuildContext context, {
  required String title,
  required String deleteMessage,
  required List<Section> initialSections,
  required Future<void> Function(String sectionId, String newName) onRename,
  required Future<void> Function(List<String> orderedSectionIds) onReorder,
  required Future<void> Function(String sectionId) onDelete,
  bool canManage = true,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _ManageSectionsDialog(
      title: title,
      deleteMessage: deleteMessage,
      initialSections: initialSections,
      onRename: onRename,
      onReorder: onReorder,
      onDelete: onDelete,
      canManage: canManage,
    ),
  );
}

/// Shows a confirmation dialog before deleting an Area, Project, Member, or Section.
Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Удалить',
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final c = ctx.colors;
      final isMobile =
          MediaQuery.sizeOf(ctx).width < AppSpacing.desktopBreakpoint;
      var popped = false;
      void finish(bool value) {
        if (popped || !ctx.mounted) return;
        popped = true;
        safePopModalRoute<bool>(ctx, value);
      }

      return Dialog(
        insetPadding: isMobile
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        backgroundColor: c.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
          side: BorderSide(color: c.borderStrong, width: 1),
        ),
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: isMobile ? double.infinity : 420),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  style: isMobile
                      ? AppTypography.bodyMobile(c)
                      : AppTypography.bodyDesktop(c),
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    AppButton(
                      label: 'Отмена',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => finish(false),
                    ),
                    AppButton(
                      label: confirmLabel,
                      variant: AppButtonVariant.danger,
                      onPressed: () => finish(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return res ?? false;
}

// =============================================================================
// Shared form pieces (Area / Section / Project colors & chips)
// =============================================================================

class _AreaSelectChip extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool selected;
  final VoidCallback onTap;

  const _AreaSelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
  });

  @override
  Widget build(BuildContext context) {
    return AppChoiceChip(
      label: label,
      selected: selected,
      dotToken: colorToken,
      onTap: onTap,
    );
  }
}

class _DotColorPicker extends StatelessWidget {
  final String selectedToken;
  final ValueChanged<String> onSelected;

  const _DotColorPicker({
    required this.selectedToken,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hitSize = isMobile ? AppSpacing.touchTargetMobile : 32.0;

    return Wrap(
      spacing: isMobile ? 2 : 4,
      runSpacing: isMobile ? 2 : 4,
      children: <Widget>[
        for (final dot in DotColorToken.values)
          _DotColorSwatch(
            dot: dot,
            selected: selectedToken == dot.token,
            hitSize: hitSize,
            colors: c,
            onTap: () => onSelected(dot.token),
          ),
      ],
    );
  }
}

class _DotColorSwatch extends StatefulWidget {
  final DotColorToken dot;
  final bool selected;
  final double hitSize;
  final AppColors colors;
  final VoidCallback onTap;

  const _DotColorSwatch({
    required this.dot,
    required this.selected,
    required this.hitSize,
    required this.colors,
    required this.onTap,
  });

  @override
  State<_DotColorSwatch> createState() => _DotColorSwatchState();
}

class _DotColorSwatchState extends State<_DotColorSwatch> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final dot = widget.dot;
    final checkFg =
        dot.color.computeLuminance() > 0.35 ? c.bgCanvas : c.textPrimary;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: 'Цвет: ${dot.label}',
      child: Tooltip(
        message: dot.label,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowFocusHighlight: (v) {
            if (_focused != v) setState(() => _focused = v);
          },
          onShowHoverHighlight: (v) {
            if (_hovered != v) setState(() => _hovered = v);
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: SizedBox(
              width: widget.hitSize,
              height: widget.hitSize,
              child: Center(
                child: AnimatedContainer(
                  duration: AppSpacing.anim(context),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: dot.color.withValues(
                      alpha: widget.selected ? 0.92 : (_hovered ? 0.32 : 0.18),
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _focused
                          ? c.accentPrimary
                          : (widget.selected
                              ? c.textPrimary
                              : (_hovered ? dot.color : c.borderSubtle)),
                      width: _focused || widget.selected ? 1.8 : 1,
                    ),
                  ),
                  child: Center(
                    child: widget.selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: checkFg,
                          )
                        : ColorDot(color: dot.color, size: 10),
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

class _AdaptiveTeamSwitch extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool compact;

  const _AdaptiveTeamSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final minHeight = compact
        ? (isMobile ? AppSpacing.touchTargetMobile : 36.0)
        : (isMobile ? 56.0 : 40.0);
    final enabled = onChanged != null;

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        splashFactory: NoSplash.splashFactory,
        hoverColor: enabled ? c.hoverFill : null,
        highlightColor: enabled ? c.pressedFill : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: (isMobile
                                ? AppTypography.bodyMobile(c)
                                : AppTypography.bodyDesktop(c))
                            .copyWith(
                          fontWeight: compact ? FontWeight.w400 : FontWeight.w500,
                          color: enabled ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: AppTypography.meta(c).copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                ExcludeSemantics(
                  child: Switch.adaptive(
                    value: value,
                    onChanged: onChanged,
                    activeTrackColor: c.accentPrimary,
                    activeThumbColor: c.accentForeground,
                    inactiveTrackColor: c.controlSurface,
                    inactiveThumbColor: c.textSecondary,
                    trackOutlineColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return c.accentPrimary;
                      }
                      return c.borderStrong;
                    }),
                    trackOutlineWidth: const WidgetStatePropertyAll(1.0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Simple Area / Section dialog
// =============================================================================

class _CreateNamedEntityDialog extends StatefulWidget {
  final String title;
  final String hintText;
  final String submitLabel;
  final bool showColorPicker;
  final String? initialName;
  final String? initialColorToken;
  final Future<void> Function(String name, String colorToken, String? areaId)
      onSubmit;
  final Future<bool> Function()? onDelete;

  const _CreateNamedEntityDialog({
    required this.title,
    required this.hintText,
    required this.submitLabel,
    required this.showColorPicker,
    required this.onSubmit,
    this.onDelete,
    this.initialName,
    this.initialColorToken,
  });

  @override
  State<_CreateNamedEntityDialog> createState() =>
      _CreateNamedEntityDialogState();
}

class _CreateNamedEntityDialogState extends State<_CreateNamedEntityDialog> {
  late final TextEditingController _controller;
  late String _selectedColor;
  String? _nameError;
  String? _submitError;
  bool _saving = false;
  bool _closing = false;

  bool get _hasUnsavedChanges =>
      _controller.text.trim() != (widget.initialName ?? '').trim() ||
      _selectedColor !=
          (widget.initialColorToken ?? DotColorToken.indigo.token);

  Future<void> _confirmDiscard() async {
    if (_saving || _closing) return;
    if (!_hasUnsavedChanges) {
      _closeDialog();
      return;
    }
    final discard = await showConfirmDeleteDialog(
      context,
      title: 'Закрыть без сохранения?',
      message: 'Изменения не сохранятся.',
      confirmLabel: 'Закрыть',
    );
    if (discard && mounted) {
      _closeDialog();
    }
  }

  void _closeDialog() {
    if (_closing || !mounted) return;
    _closing = true;
    safePopModalRoute<void>(context);
  }

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
    _selectedColor = widget.initialColorToken ?? DotColorToken.indigo.token;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();
    if (_saving) return;
    if (name.isEmpty) {
      setState(() => _nameError = 'Введите название');
      return;
    }
    setState(() {
      _nameError = null;
      _submitError = null;
      _saving = true;
    });
    try {
      await widget.onSubmit(name, _selectedColor, null);
      if (mounted) _closeDialog();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = 'Не удалось сохранить. Попробуйте ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;

    return PopScope(
      canPop: _closing || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Dialog(
        insetPadding: isMobile
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        backgroundColor: c.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
          side: BorderSide(color: c.borderStrong, width: 1),
        ),
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: isMobile ? double.infinity : 480),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? AppSpacing.lg : AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  widget.title,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                AppInput(
                  controller: _controller,
                  autofocus: true,
                  hintText: widget.hintText,
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                  onSubmitted: (_) => _submit(),
                ),
                if (widget.showColorPicker) ...<Widget>[
                  const SizedBox(height: 14),
                  Text('Цвет', style: AppTypography.meta(c)),
                  const SizedBox(height: 6),
                  _DotColorPicker(
                    selectedToken: _selectedColor,
                    onSelected: (token) =>
                        setState(() => _selectedColor = token),
                  ),
                ],
                if (_submitError != null) ...<Widget>[
                  const SizedBox(height: 10),
                  _InlineErrorRow(message: _submitError!),
                ],
                const SizedBox(height: 20),
                Wrap(
                  alignment: widget.onDelete != null
                      ? WrapAlignment.spaceBetween
                      : WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (widget.onDelete != null)
                      AppButton(
                        label: 'Удалить',
                        variant: AppButtonVariant.danger,
                        onPressed: _saving
                            ? null
                            : () async {
                                final deleted = await widget.onDelete!();
                                if (deleted && mounted) _closeDialog();
                              },
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        AppButton(
                          label: 'Отмена',
                          variant: AppButtonVariant.ghost,
                          onPressed: _saving ? null : _confirmDiscard,
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          label: widget.submitLabel,
                          variant: AppButtonVariant.primary,
                          onPressed: _saving ? null : _submit,
                        ),
                      ],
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

// =============================================================================
// Surface 5: ProjectEntryDialog (Новый проект | Войти по коду)
// =============================================================================

enum _ProjectEntryMode { create, join }

class ProjectEntryDialog extends ConsumerStatefulWidget {
  final List<Area> areas;
  final String? initialAreaId;
  final Future<void> Function(String name, String colorToken, String? areaId)
      onCreate;
  final void Function(String projectId)? onJoinedProject;
  final bool openJoinTab;

  const ProjectEntryDialog({
    super.key,
    required this.areas,
    required this.onCreate,
    this.initialAreaId,
    this.onJoinedProject,
    this.openJoinTab = false,
  });

  @override
  ConsumerState<ProjectEntryDialog> createState() => _ProjectEntryDialogState();
}

class _ProjectEntryDialogState extends ConsumerState<ProjectEntryDialog> {
  _ProjectEntryMode _mode = _ProjectEntryMode.create;

  // Create draft
  late final TextEditingController _nameController;
  late String _selectedColor;
  String? _selectedAreaId;
  String? _nameError;
  String? _createError;
  bool _creating = false;

  // Join draft
  late final TextEditingController _codeController;
  late final FocusNode _codeFocusNode;
  Timer? _decodeDebounce;
  int _decodeRevision = 0;
  InviteDecodeResult? _decodeResult;
  bool _permissionsExpanded = false;
  String? _clipboardError;
  String? _joinError;
  bool _joining = false;
  bool _codeObscured = false;

  bool _closing = false;

  bool get _hasCreateDraft =>
      _nameController.text.trim().isNotEmpty ||
      _selectedColor != DotColorToken.indigo.token ||
      _selectedAreaId != widget.initialAreaId;

  bool get _hasJoinDraft => _codeController.text.trim().isNotEmpty;

  bool get _hasUnsavedChanges => _hasCreateDraft || _hasJoinDraft;

  @override
  void initState() {
    super.initState();
    _mode = widget.openJoinTab
        ? _ProjectEntryMode.join
        : _ProjectEntryMode.create;
    _nameController = TextEditingController();
    _selectedColor = DotColorToken.indigo.token;
    _selectedAreaId = widget.initialAreaId;

    _codeController = TextEditingController();
    _codeFocusNode = FocusNode()..addListener(_onCodeFocusChanged);
    _nameController.addListener(_onDraftChanged);
    _codeController.addListener(_onDraftChanged);
  }

  @override
  void dispose() {
    _decodeDebounce?.cancel();
    _codeFocusNode.removeListener(_onCodeFocusChanged);
    _codeFocusNode.dispose();
    _nameController.removeListener(_onDraftChanged);
    _codeController.removeListener(_onDraftChanged);
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  void _onCodeFocusChanged() {
    if (!mounted) return;
    setState(() {
      _codeObscured =
          !_codeFocusNode.hasFocus && _codeController.text.trim().isNotEmpty;
    });
  }

  void _scheduleDecode(String raw, {bool immediate = false}) {
    _decodeDebounce?.cancel();
    final rev = ++_decodeRevision;
    final trimmed = raw.trim();
    setState(() {
      _clipboardError = null;
      _joinError = null;
      if (trimmed.isEmpty) {
        _decodeResult = null;
        _permissionsExpanded = false;
      } else {
        // Clear stale preview while debouncing.
        _decodeResult = null;
      }
    });
    if (trimmed.isEmpty) return;

    void runDecode() {
      if (!mounted || rev != _decodeRevision) return;
      final res = ref.read(multiworkRepositoryProvider).decodeInviteCode(raw);
      setState(() => _decodeResult = res);
    }

    if (immediate) {
      runDecode();
    } else {
      _decodeDebounce = Timer(const Duration(milliseconds: 150), runDecode);
    }
  }

  Future<void> _pasteCode() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted) return;
      if (text.isEmpty) {
        setState(() => _clipboardError = 'В буфере нет кода');
        return;
      }
      _codeController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _scheduleDecode(text, immediate: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _clipboardError = 'Вставьте код вручную');
    }
  }

  void _clearCode() {
    _decodeDebounce?.cancel();
    _decodeRevision++;
    _codeController.clear();
    setState(() {
      _decodeResult = null;
      _clipboardError = null;
      _joinError = null;
      _permissionsExpanded = false;
      _codeObscured = false;
    });
    _codeFocusNode.requestFocus();
  }

  Future<void> _confirmDiscard() async {
    if (_creating || _joining || _closing) return;
    if (!_hasUnsavedChanges) {
      _closeDialog();
      return;
    }
    final discard = await showConfirmDeleteDialog(
      context,
      title: 'Закрыть без сохранения?',
      message: 'Введённые данные не сохранятся.',
      confirmLabel: 'Закрыть',
    );
    if (discard && mounted) _closeDialog();
  }

  void _closeDialog() {
    if (_closing || !mounted) return;
    _closing = true;
    safePopModalRoute<void>(context);
  }

  Future<void> _submitCreate() async {
    final name = _nameController.text.trim();
    if (_creating) return;
    if (name.isEmpty) {
      setState(() => _nameError = 'Введите название');
      return;
    }
    setState(() {
      _nameError = null;
      _createError = null;
      _creating = true;
    });
    try {
      await widget.onCreate(name, _selectedColor, _selectedAreaId);
      if (mounted) _closeDialog();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _createError = 'Не удалось создать проект. Попробуйте ещё раз.';
      });
    }
  }

  Future<void> _submitJoin(
    MultiworkInvitePayload payload, {
    required bool alreadyConnectedSameIdentity,
  }) async {
    if (_joining) return;
    if (alreadyConnectedSameIdentity) {
      final pid = payload.preview.projectId;
      _closeDialog();
      if (widget.onJoinedProject != null) {
        widget.onJoinedProject!(pid);
      } else {
        ref
            .read(taskListScopeProvider.notifier)
            .setScope(TaskListScope.project(pid));
      }
      return;
    }
    setState(() {
      _joinError = null;
      _joining = true;
    });
    _announce(context, 'Подключаем…');
    try {
      final repo = ref.read(multiworkRepositoryProvider);
      final res = await repo.joinProjectByInvite(payload);
      if (!mounted) return;
      _announce(context, res.alreadyConnected ? 'Проект уже подключён' : 'Проект подключён');
      _codeController.clear();
      _closeDialog();
      if (widget.onJoinedProject != null) {
        widget.onJoinedProject!(res.projectId);
      } else {
        ref
            .read(taskListScopeProvider.notifier)
            .setScope(TaskListScope.project(res.projectId));
      }
    } on MultiworkOperationException catch (e) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _joinError = e.messageRu;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _joinError = 'Нет соединения. Повторить';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < 600;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final fullPage =
        isMobile && (size.height < 460 || textScale >= 1.5);
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];

    final decoded = _decodeResult;
    final preview = decoded?.preview;
    final payload = decoded?.payload;

    Project? existingMatch;
    if (preview != null) {
      for (final p in projects) {
        if (p.id == preview.projectId && p.isMultiwork) {
          existingMatch = p;
          break;
        }
      }
    }
    final alreadyConnectedSame = existingMatch != null &&
        preview != null &&
        existingMatch.currentMemberId == preview.memberId;
    final conflictingIdentity = existingMatch != null &&
        preview != null &&
        existingMatch.currentMemberId != preview.memberId;

    final canConnect = payload != null && !conflictingIdentity && !_joining;

    final segmented = AppSegmentedControl<_ProjectEntryMode>(
      expanded: true,
      selected: _mode,
      items: const <({_ProjectEntryMode value, String label})>[
        (value: _ProjectEntryMode.create, label: 'Новый проект'),
        (value: _ProjectEntryMode.join, label: 'Войти по коду'),
      ],
      onChanged: (next) {
        if (_creating || _joining) return;
        setState(() => _mode = next);
      },
    );

    final body = FocusTraversalGroup(
      child: Column(
        mainAxisSize: fullPage ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isMobile) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Проект',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                AppIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Закрыть',
                  onPressed: (_creating || _joining) ? null : _confirmDiscard,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            segmented,
          ] else
            Row(
              children: <Widget>[
                Expanded(child: segmented),
                const SizedBox(width: AppSpacing.sm),
                AppIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Закрыть',
                  onPressed: (_creating || _joining) ? null : _confirmDiscard,
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.lg),
          Flexible(
            fit: fullPage ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              child: AnimatedCrossFade(
                duration: AppSpacing.anim(context),
                crossFadeState: _mode == _ProjectEntryMode.create
                    ? CrossFadeState.showFirst
                    : CrossFadeState.showSecond,
                firstChild: _buildCreateForm(c),
                secondChild: _buildJoinForm(
                  c,
                  decoded: decoded,
                  preview: preview,
                  payload: payload,
                  alreadyConnectedSame: alreadyConnectedSame,
                  conflictingIdentity: conflictingIdentity,
                  canConnect: canConnect,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AppButton(
                label: 'Отмена',
                variant: AppButtonVariant.ghost,
                onPressed: (_creating || _joining) ? null : _confirmDiscard,
              ),
              if (_mode == _ProjectEntryMode.create)
                AppButton(
                  label: _creating ? 'Создаём…' : 'Создать проект',
                  variant: AppButtonVariant.primary,
                  onPressed: _creating ? null : _submitCreate,
                )
              else
                AppButton(
                  label: _joining
                      ? 'Подключаем…'
                      : (alreadyConnectedSame
                          ? 'Открыть проект'
                          : 'Подключить проект'),
                  variant: AppButtonVariant.primary,
                  onPressed: canConnect
                      ? () => _submitJoin(
                            payload,
                            alreadyConnectedSameIdentity: alreadyConnectedSame,
                          )
                      : null,
                ),
            ],
          ),
        ],
      ),
    );

    return PopScope(
      canPop: _closing || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: fullPage
          ? Dialog.fullscreen(
              backgroundColor: c.cardSurface,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: body,
                ),
              ),
            )
          : Dialog(
              insetPadding: isMobile
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
                  : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
              backgroundColor: c.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                side: BorderSide(color: c.borderStrong, width: 1),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight:
                      (size.height - (isMobile ? 32 : 48)).clamp(240.0, 720.0),
                ),
                child: Padding(
                  padding:
                      EdgeInsets.all(isMobile ? AppSpacing.lg : AppSpacing.xl),
                  child: body,
                ),
              ),
            ),
    );
  }

  Widget _buildCreateForm(AppColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppInput(
          labelText: 'Название проекта',
          controller: _nameController,
          autofocus: _mode == _ProjectEntryMode.create,
          hintText: 'Например: Запуск сайта',
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
          onSubmitted: (_) => _submitCreate(),
        ),
        if (widget.areas.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Text('Сфера жизни', style: AppTypography.meta(c)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _AreaSelectChip(
                label: 'Без сферы',
                selected: _selectedAreaId == null,
                onTap: () => setState(() => _selectedAreaId = null),
              ),
              for (final area in widget.areas)
                _AreaSelectChip(
                  label: area.name,
                  colorToken: area.colorToken,
                  selected: _selectedAreaId == area.id,
                  onTap: () => setState(() => _selectedAreaId = area.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Цвет', style: AppTypography.meta(c)),
        const SizedBox(height: 6),
        _DotColorPicker(
          selectedToken: _selectedColor,
          onSelected: (token) => setState(() => _selectedColor = token),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Совместную работу (Multiwork) можно включить после создания во вкладке «Команда» настроек проекта.',
          style: AppTypography.meta(c).copyWith(color: c.textMuted),
        ),
        if (_createError != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _InlineErrorRow(message: _createError!),
        ],
      ],
    );
  }

  Widget _buildJoinForm(
    AppColors c, {
    required InviteDecodeResult? decoded,
    required MultiworkInvitePreview? preview,
    required MultiworkInvitePayload? payload,
    required bool alreadyConnectedSame,
    required bool conflictingIdentity,
    required bool canConnect,
  }) {
    final hasCode = _codeController.text.trim().isNotEmpty;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
          if (canConnect && payload != null) {
            _submitJoin(
              payload,
              alreadyConnectedSameIdentity: alreadyConnectedSame,
            );
          }
        },
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): () {
          if (canConnect && payload != null) {
            _submitJoin(
              payload,
              alreadyConnectedSameIdentity: alreadyConnectedSame,
            );
          }
        },
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text('Код приглашения', style: AppTypography.meta(c)),
              ),
              if (hasCode)
                AppButton(
                  label: 'Очистить',
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed: _joining ? null : _clearCode,
                ),
              const SizedBox(width: 4),
              AppButton(
                label: 'Вставить',
                variant: AppButtonVariant.ghost,
                size: AppButtonSize.sm,
                icon: Icons.content_paste_rounded,
                onPressed: _joining ? null : _pasteCode,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_codeObscured && hasCode)
            Semantics(
              button: true,
              label: 'Код приглашения введён и скрыт. Нажмите, чтобы изменить',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _codeObscured = false);
                  _codeFocusNode.requestFocus();
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 72),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: c.controlSurface,
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusControl),
                    border: Border.all(color: c.borderSubtle, width: 1),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Код скрыт — нажмите, чтобы изменить',
                          style: AppTypography.meta(c).copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: c.controlSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                border: Border.all(
                  color: (decoded != null &&
                          !decoded.isSuccess &&
                          decoded.errorKind != InviteDecodeErrorKind.empty)
                      ? c.semanticDanger
                      : (_codeFocusNode.hasFocus
                          ? c.accentPrimary
                          : c.borderSubtle),
                  width: _codeFocusNode.hasFocus ? 1.5 : 1,
                ),
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: TextField(
                controller: _codeController,
                focusNode: _codeFocusNode,
                minLines: 3,
                maxLines: 6,
                enableSuggestions: false,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                keyboardType: TextInputType.multiline,
                cursorColor: c.accentPrimary,
                style: AppTypography.tabular(
                  TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    height: 1.35,
                    color: c.textPrimary,
                  ),
                ),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: 'ORG1:...',
                  hintStyle: AppTypography.tabular(
                    TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13.5,
                      color: c.textMuted,
                    ),
                  ),
                ),
                onChanged: (value) => _scheduleDecode(value),
              ),
            ),
          if (_clipboardError != null) ...<Widget>[
            const SizedBox(height: 6),
            _InlineErrorRow(message: _clipboardError!),
          ],
          const SizedBox(height: AppSpacing.md),
          if (!hasCode)
            Text(
              'Вставьте код приглашения, чтобы увидеть данные проекта и права доступа.',
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            )
          else if (decoded != null && !decoded.isSuccess)
            Row(
              children: <Widget>[
                Expanded(
                  child: _InlineErrorRow(
                    message: decoded.errorMessageRu ?? 'Код повреждён',
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                  label: 'Заменить',
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed: _clearCode,
                ),
              ],
            )
          else if (preview != null)
            _InvitePreviewBox(
              preview: preview,
              permissionsExpanded: _permissionsExpanded,
              onTogglePermissions: () => setState(
                () => _permissionsExpanded = !_permissionsExpanded,
              ),
              alreadyConnectedSame: alreadyConnectedSame,
              conflictingIdentity: conflictingIdentity,
            ),
          if (_joinError != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _InlineErrorRow(message: _joinError!),
          ],
        ],
      ),
    );
  }
}

class _InvitePreviewBox extends StatelessWidget {
  final MultiworkInvitePreview preview;
  final bool permissionsExpanded;
  final VoidCallback onTogglePermissions;
  final bool alreadyConnectedSame;
  final bool conflictingIdentity;

  const _InvitePreviewBox({
    required this.preview,
    required this.permissionsExpanded,
    required this.onTogglePermissions,
    required this.alreadyConnectedSame,
    required this.conflictingIdentity,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final allowed = preview.permissions.allowedNames;
    final denied = preview.permissions.deniedNames;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: c.bgSurface1,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Данные приглашения',
            style: AppTypography.sectionTitle(c),
          ),
          const SizedBox(height: AppSpacing.sm),
          _PreviewMetaRow(label: 'Проект', value: preview.projectName),
          const SizedBox(height: 6),
          _PreviewMetaRow(label: 'Ваш никнейм', value: preview.nickname),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTogglePermissions,
            borderRadius: BorderRadius.circular(6),
            splashFactory: NoSplash.splashFactory,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 112,
                    child: Text('Права', style: AppTypography.meta(c)),
                  ),
                  Expanded(
                    child: Text(
                      '${preview.roleLabel} · ${preview.permissions.summaryRu()}',
                      style: AppTypography.tabular(
                        AppTypography.bodyDesktop(c).copyWith(fontSize: 13.5),
                      ),
                    ),
                  ),
                  Icon(
                    permissionsExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (permissionsExpanded) ...<Widget>[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final name in allowed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: c.semanticSuccess,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              name,
                              style: AppTypography.meta(c)
                                  .copyWith(color: c.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final name in denied)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: c.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              name,
                              style: AppTypography.meta(c)
                                  .copyWith(color: c.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          _PreviewMetaRow(label: 'WebDAV', value: preview.webDavHost),
          if (alreadyConnectedSame) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 14,
                  color: c.semanticSuccess,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Проект уже подключён',
                    style: AppTypography.meta(c).copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (conflictingIdentity) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            const _InlineErrorRow(
              message: 'Запросите новый код у владельца',
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewMetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewMetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 112,
          child: Text(label, style: AppTypography.meta(c)),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTypography.tabular(
              AppTypography.bodyDesktop(c).copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Surface 5: ProjectSettingsDialog (Общие | Команда)
// =============================================================================

enum _ProjectSettingsTab { general, team }

class ProjectSettingsDialog extends ConsumerStatefulWidget {
  final Project project;
  final List<Area> areas;
  final Future<void> Function(String name, String colorToken, String? areaId)
      onSubmit;
  final Future<bool> Function()? onDelete;

  const ProjectSettingsDialog({
    super.key,
    required this.project,
    required this.areas,
    required this.onSubmit,
    this.onDelete,
  });

  @override
  ConsumerState<ProjectSettingsDialog> createState() =>
      _ProjectSettingsDialogState();
}

class _DraftMember {
  final String id;
  final String nickname;
  final bool isNew;
  final bool isOwner;
  final bool isRemoved;
  MultiworkPermissions permissions;
  final MultiworkPermissions originalPermissions;

  _DraftMember({
    required this.id,
    required this.nickname,
    required this.permissions,
    this.isNew = false,
    this.isOwner = false,
    this.isRemoved = false,
  }) : originalPermissions = permissions;

  bool get isDirty => isNew || permissions != originalPermissions;
}

class _ProjectSettingsDialogState extends ConsumerState<ProjectSettingsDialog> {
  _ProjectSettingsTab _tab = _ProjectSettingsTab.general;

  final ScrollController _generalScroll = ScrollController();
  final ScrollController _teamScroll = ScrollController();

  // General tab draft
  late final TextEditingController _nameController;
  late String _selectedColor;
  String? _selectedAreaId;
  String? _nameError;

  // Team tab draft
  late bool _multiworkEnabled;
  late final TextEditingController _ownerNickController;
  late final TextEditingController _newMemberController;
  String? _ownerNickError;
  String? _newMemberError;

  // Isolated WebDAV draft
  WebDavProviderPreset _webDavPreset = WebDavProviderPreset.custom;
  late final TextEditingController _webDavUrlController;
  late final TextEditingController _webDavUserController;
  late final TextEditingController _webDavPassController;
  bool _obscurePassword = true;
  bool _webDavInitialized = false;
  bool _webDavDirty = false;
  bool _urlManuallyEdited = false;

  bool _testingWebDav = false;
  bool? _lastTestOk;
  String _lastTestMessage = 'Не проверено';
  int _webDavTestGeneration = 0;

  bool _syncingProject = false;
  bool? _lastSyncOk;
  String? _lastSyncMessage;

  // Members draft
  List<_DraftMember> _draftMembers = <_DraftMember>[];
  bool _membersInitialized = false;
  final Set<String> _expandedMemberIds = <String>{};
  final Set<String> _copiedMemberIds = <String>{};
  final Map<String, Timer> _copyTimers = <String, Timer>{};
  String? _memberActionError;

  String? _saveError;
  bool _saving = false;
  bool _closing = false;

  bool get _generalDirty =>
      _nameController.text.trim() != widget.project.name.trim() ||
      _selectedColor !=
          (widget.project.colorToken ?? DotColorToken.indigo.token) ||
      _selectedAreaId != widget.project.areaId;

  bool get _teamDirty {
    if (_multiworkEnabled != widget.project.isMultiwork) return true;
    final initialNick = (widget.project.currentMemberNickname ?? '').trim();
    if (_ownerNickController.text.trim() != initialNick) return true;
    if (_webDavDirty) return true;
    return _draftMembers.any((m) => m.isDirty);
  }

  bool get _hasUnsavedChanges => _generalDirty || _teamDirty;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.project.name);
    _selectedColor = widget.project.colorToken ?? DotColorToken.indigo.token;
    _selectedAreaId = widget.project.areaId;

    _multiworkEnabled = widget.project.isMultiwork;
    _ownerNickController = TextEditingController(
      text: widget.project.currentMemberNickname ?? '',
    );
    _newMemberController = TextEditingController();

    _webDavUrlController = TextEditingController();
    _webDavUserController = TextEditingController();
    _webDavPassController = TextEditingController();

    _nameController.addListener(_markChanged);
    _ownerNickController.addListener(_markChanged);
  }

  @override
  void dispose() {
    for (final timer in _copyTimers.values) {
      timer.cancel();
    }
    _copyTimers.clear();
    _generalScroll.dispose();
    _teamScroll.dispose();
    _nameController.removeListener(_markChanged);
    _ownerNickController.removeListener(_markChanged);
    _nameController.dispose();
    _ownerNickController.dispose();
    _newMemberController.dispose();
    _webDavUrlController.dispose();
    _webDavUserController.dispose();
    _webDavPassController.dispose();
    super.dispose();
  }

  void _markChanged() {
    if (mounted) setState(() {});
  }

  WebDavProviderPreset _detectPresetFromUrl(String rawUrl) {
    final normalized = rawUrl.trim().toLowerCase();
    if (normalized.isEmpty) return WebDavProviderPreset.custom;
    if (normalized.contains('koofr.net')) return WebDavProviderPreset.koofr;
    if (normalized.contains('webdav.yandex.')) {
      return WebDavProviderPreset.yandex;
    }
    return WebDavProviderPreset.custom;
  }

  void _prefillFromPersonalWebDavIfEmpty() {
    final hasAnyInput = _webDavUrlController.text.trim().isNotEmpty ||
        _webDavUserController.text.trim().isNotEmpty ||
        _webDavPassController.text.isNotEmpty;
    if (hasAnyInput) return;

    final prefs = ref.read(uiPrefsProvider);
    final url = prefs.webDavUrl.trim();
    final user = prefs.webDavUsername.trim();
    final pass = prefs.webDavPassword;
    if (url.isEmpty && user.isEmpty && pass.isEmpty) return;

    _webDavPreset = _detectPresetFromUrl(url);
    _webDavUrlController.text = url;
    _webDavUserController.text = user;
    _webDavPassController.text = pass;
    _urlManuallyEdited = false;
    _lastTestOk = null;
    _lastTestMessage = 'Не проверено';
    _webDavDirty = true;
  }

  void _seedWebDavIfNeeded(ProjectWebDavConfigModel? config) {
    if (_webDavInitialized) return;
    _webDavInitialized = true;
    final hasSavedConfig = config != null &&
        (config.url.trim().isNotEmpty ||
            config.username.trim().isNotEmpty ||
            config.password.isNotEmpty);
    if (hasSavedConfig) {
      _webDavPreset = config.preset;
      _webDavUrlController.text = config.url;
      _webDavUserController.text = config.username;
      _webDavPassController.text = config.password;
      _lastTestOk = config.lastTestOk;
      _lastTestMessage = config.lastTestMessage ?? 'Не проверено';
      _webDavDirty = false;
    } else if (_multiworkEnabled) {
      _prefillFromPersonalWebDavIfEmpty();
    }
  }

  void _seedMembersIfNeeded(List<ProjectMemberModel> members) {
    if (_membersInitialized) return;
    if (members.isEmpty && !widget.project.isMultiwork) {
      _membersInitialized = true;
      return;
    }
    if (members.isNotEmpty) {
      _membersInitialized = true;
      _draftMembers = members
          .where((m) => !m.isRemoved)
          .map(
            (m) => _DraftMember(
              id: m.id,
              nickname: m.nickname,
              permissions: m.permissions,
              isOwner: m.isOwner,
              isRemoved: m.isRemoved,
            ),
          )
          .toList();
    }
  }

  void _onWebDavFieldEdited({bool urlChanged = false}) {
    _webDavTestGeneration++;
    setState(() {
      _webDavDirty = true;
      if (urlChanged) _urlManuallyEdited = true;
      _testingWebDav = false;
      _lastTestOk = null;
      _lastTestMessage = 'Не проверено';
    });
  }

  Future<void> _selectWebDavPreset(WebDavProviderPreset preset) async {
    if (preset == _webDavPreset) return;
    final currentUrl = _webDavUrlController.text.trim();
    final targetUrl = preset.defaultUrl;

    if (preset != WebDavProviderPreset.custom &&
        currentUrl.isNotEmpty &&
        _urlManuallyEdited &&
        currentUrl != targetUrl) {
      final replace = await showConfirmDeleteDialog(
        context,
        title: 'Заменить URL сервера?',
        message: 'Текущий URL будет заменён адресом «${preset.label}», пароль будет очищен.',
        confirmLabel: 'Заменить',
      );
      if (!replace || !mounted) return;
    }

    final hostChanged = preset != WebDavProviderPreset.custom &&
        currentUrl != targetUrl &&
        currentUrl.isNotEmpty;

    _webDavTestGeneration++;
    setState(() {
      _webDavPreset = preset;
      if (preset != WebDavProviderPreset.custom) {
        _webDavUrlController.text = targetUrl;
        _urlManuallyEdited = false;
      }
      if (hostChanged) {
        _webDavPassController.clear();
      }
      _webDavDirty = true;
      _testingWebDav = false;
      _lastTestOk = null;
      _lastTestMessage = 'Не проверено';
    });
  }

  Future<void> _testWebDavConnection() async {
    final url = _webDavUrlController.text.trim();
    final user = _webDavUserController.text.trim();
    final pass = _webDavPassController.text;
    if (url.isEmpty || user.isEmpty || pass.isEmpty) {
      setState(() {
        _lastTestOk = false;
        _lastTestMessage = 'Заполните URL, логин и пароль';
      });
      return;
    }
    final gen = ++_webDavTestGeneration;
    setState(() {
      _testingWebDav = true;
      _lastTestOk = null;
      _lastTestMessage = 'Проверяем…';
    });
    final model = ProjectWebDavConfigModel(
      projectId: widget.project.id,
      preset: _webDavPreset,
      url: url,
      username: user,
      password: pass,
      remoteFolder: ProjectWebDavConfigModel.folderForProject(widget.project.id),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    try {
      final res = await ref
          .read(projectWebDavServiceProvider)
          .testConnection(model, ensureFolder: true);
      if (!mounted || gen != _webDavTestGeneration) return;
      setState(() {
        _testingWebDav = false;
        _lastTestOk = res.ok;
        _lastTestMessage = res.messageRu;
      });
    } catch (_) {
      if (!mounted || gen != _webDavTestGeneration) return;
      setState(() {
        _testingWebDav = false;
        _lastTestOk = false;
        _lastTestMessage = 'Сервер не отвечает';
      });
    }
  }

  Future<void> _testMemberWebDavConnection(
    ProjectWebDavConfigModel? config,
  ) async {
    if (config == null || !config.isComplete) {
      setState(() {
        _lastTestOk = false;
        _lastTestMessage = 'Настройки WebDAV не найдены';
      });
      return;
    }
    final gen = ++_webDavTestGeneration;
    setState(() {
      _testingWebDav = true;
      _lastTestOk = null;
      _lastTestMessage = 'Проверяем…';
    });
    try {
      final res = await ref
          .read(projectWebDavServiceProvider)
          .testConnection(config, ensureFolder: false);
      if (!mounted || gen != _webDavTestGeneration) return;
      setState(() {
        _testingWebDav = false;
        _lastTestOk = res.ok;
        _lastTestMessage = res.messageRu;
      });
    } catch (_) {
      if (!mounted || gen != _webDavTestGeneration) return;
      setState(() {
        _testingWebDav = false;
        _lastTestOk = false;
        _lastTestMessage = 'Сервер не отвечает';
      });
    }
  }

  Future<void> _syncProjectNow() async {
    if (_syncingProject) return;
    setState(() {
      _syncingProject = true;
      _lastSyncOk = null;
      _lastSyncMessage = 'Синхронизация…';
    });
    try {
      final snap = await ref
          .read(projectSyncCoordinatorProvider)
          .syncProject(widget.project.id);
      if (!mounted) return;
      setState(() {
        _syncingProject = false;
        if (snap.state == SyncConnectionState.synced) {
          _lastSyncOk = true;
          _lastSyncMessage = 'Синхронизировано';
        } else if (snap.state == SyncConnectionState.error) {
          _lastSyncOk = false;
          _lastSyncMessage = snap.errorMessage ?? 'Ошибка синхронизации';
        } else {
          _lastSyncOk = null;
          _lastSyncMessage = snap.label;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _syncingProject = false;
        _lastSyncOk = false;
        _lastSyncMessage = 'Ошибка синхронизации';
      });
    }
  }

  Future<void> _handleToggleMultiwork(
    bool nextValue, {
    required ProjectWebDavConfigModel? savedDav,
  }) async {
    if (nextValue == _multiworkEnabled) return;
    if (!nextValue && widget.project.isMultiwork) {
      final confirm = await showConfirmDeleteDialog(
        context,
        title: 'Отключить командную работу?',
        message:
            'Участники потеряют доступ после синхронизации. Локальная копия и файлы на сервере сохранятся.',
        confirmLabel: 'Отключить',
      );
      if (!confirm || !mounted) return;
      if (savedDav != null && savedDav.isComplete) {
        setState(() {
          _lastTestMessage = 'Проверяем…';
          _testingWebDav = true;
        });
        try {
          final check = await ref
              .read(projectWebDavServiceProvider)
              .testConnection(savedDav, ensureFolder: false);
          if (!mounted) return;
          setState(() => _testingWebDav = false);
          if (!check.ok) {
            setState(() {
              _saveError = 'Для отключения нужно подключение';
            });
            return;
          }
        } catch (_) {
          if (!mounted) return;
          setState(() {
            _testingWebDav = false;
            _saveError = 'Для отключения нужно подключение';
          });
          return;
        }
      }
      setState(() {
        _multiworkEnabled = false;
        _saveError = null;
      });
      return;
    }

    if (nextValue && !widget.project.isMultiwork) {
      final tasks = ref.read(allTasksProvider).asData?.value ?? const <Task>[];
      final count = tasks
          .where((t) => t.projectId == widget.project.id && t.deletedAt == null)
          .length;
      if (count > 0) {
        final confirm = await showConfirmDeleteDialog(
          context,
          title: 'Открыть проект «${widget.project.name}» команде?',
          message:
              'Общим станет только этот проект ($count задач). Остальные проекты, привычки и личный WebDAV не затрагиваются.',
          confirmLabel: 'Включить',
        );
        if (!confirm || !mounted) return;
      }
    }
    setState(() {
      _multiworkEnabled = nextValue;
      _saveError = null;
      if (nextValue) {
        _prefillFromPersonalWebDavIfEmpty();
      }
    });
  }

  void _addDraftMember() {
    final raw = _newMemberController.text;
    final existingModels = _draftMembers
        .map(
          (m) => ProjectMemberModel(
            id: m.id,
            projectId: widget.project.id,
            nickname: m.nickname,
            isOwner: m.isOwner,
            permissions: m.permissions,
            createdAt: 0,
            updatedAt: 0,
          ),
        )
        .toList();
    final ownerNick = _ownerNickController.text.trim().toLowerCase();
    final err = MultiworkRepository.validateNickname(
      raw,
      existingMembers: existingModels,
    );
    if (err != null) {
      setState(() => _newMemberError = err);
      return;
    }
    if (ownerNick.isNotEmpty && raw.trim().toLowerCase() == ownerNick) {
      setState(() => _newMemberError = 'Этот никнейм уже занят вами');
      return;
    }

    final draftId = 'draft_${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _newMemberError = null;
      _memberActionError = null;
      _draftMembers.add(
        _DraftMember(
          id: draftId,
          nickname: raw.trim(),
          permissions: const MultiworkPermissions.restricted(),
          isNew: true,
        ),
      );
      _expandedMemberIds.add(draftId);
      _newMemberController.clear();
    });
  }

  Future<void> _removeMember(_DraftMember member) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Удалить участника «${member.nickname}»?',
      message: member.isNew
          ? 'Черновик участника будет удалён.'
          : 'Доступ и приглашения будут отозваны, активные назначения сняты, история сохранится.',
      confirmLabel: 'Удалить',
    );
    if (!confirmed || !mounted) return;
    if (member.isNew) {
      setState(() {
        _draftMembers.removeWhere((m) => m.id == member.id);
        _expandedMemberIds.remove(member.id);
      });
      return;
    }
    try {
      await ref.read(multiworkRepositoryProvider).removeMember(
            projectId: widget.project.id,
            memberId: member.id,
          );
      if (!mounted) return;
      setState(() {
        _draftMembers.removeWhere((m) => m.id == member.id);
        _expandedMemberIds.remove(member.id);
        _memberActionError = null;
      });
    } on MultiworkOperationException catch (e) {
      if (!mounted) return;
      setState(() => _memberActionError = e.messageRu);
    } catch (_) {
      if (!mounted) return;
      setState(() => _memberActionError = 'Не удалось удалить участника.');
    }
  }

  Future<void> _copyInviteCode(_DraftMember member) async {
    setState(() => _memberActionError = null);
    try {
      final code = await ref.read(multiworkRepositoryProvider).generateInviteCode(
            projectId: widget.project.id,
            memberId: member.id,
          );
      await Clipboard.setData(ClipboardData(text: code));
      if (!mounted) return;
      _copyTimers[member.id]?.cancel();
      setState(() => _copiedMemberIds.add(member.id));
      _announce(context, 'Код приглашения скопирован');
      _copyTimers[member.id] = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() => _copiedMemberIds.remove(member.id));
      });
    } on MultiworkOperationException catch (e) {
      if (!mounted) return;
      setState(() => _memberActionError = e.messageRu);
    } catch (_) {
      if (!mounted) return;
      setState(() => _memberActionError = 'Не удалось скопировать код');
    }
  }

  Future<void> _confirmDiscard() async {
    if (_saving || _closing) return;
    if (!_hasUnsavedChanges) {
      _closeDialog();
      return;
    }
    final discard = await showConfirmDeleteDialog(
      context,
      title: 'Закрыть без сохранения?',
      message: 'Изменения не сохранятся.',
      confirmLabel: 'Закрыть',
    );
    if (discard && mounted) _closeDialog();
  }

  void _closeDialog() {
    if (_closing || !mounted) return;
    _closing = true;
    safePopModalRoute<void>(context);
  }

  Future<void> _save(ProjectTeamState teamState) async {
    if (_saving) return;
    final projectName = _nameController.text.trim();
    if (projectName.isEmpty) {
      setState(() {
        _tab = _ProjectSettingsTab.general;
        _nameError = 'Введите название';
      });
      return;
    }

    final isOwnerOrSolo = !teamState.isMultiwork || teamState.isOwner;
    if (isOwnerOrSolo && _multiworkEnabled) {
      final ownerNickErr = MultiworkRepository.validateNickname(
        _ownerNickController.text,
      );
      if (ownerNickErr != null) {
        setState(() {
          _tab = _ProjectSettingsTab.team;
          _ownerNickError = ownerNickErr;
        });
        return;
      }
    }

    setState(() {
      _nameError = null;
      _ownerNickError = null;
      _saveError = null;
      _saving = true;
    });

    try {
      if (_generalDirty) {
        await widget.onSubmit(projectName, _selectedColor, _selectedAreaId);
      }

      final repo = ref.read(multiworkRepositoryProvider);
      if (isOwnerOrSolo) {
        if (_multiworkEnabled) {
          final hasDavInput = _webDavUrlController.text.trim().isNotEmpty ||
              _webDavUserController.text.trim().isNotEmpty ||
              _webDavPassController.text.isNotEmpty;
          ProjectWebDavConfigModel? savedDav;
          if (_webDavDirty || (!widget.project.isMultiwork && hasDavInput)) {
            savedDav = await repo.saveWebDavConfig(
              projectId: widget.project.id,
              preset: _webDavPreset,
              url: _webDavUrlController.text.trim(),
              username: _webDavUserController.text.trim(),
              password: _webDavPassController.text,
              lastTestOk: _lastTestOk,
              lastTestMessage:
                  _lastTestOk != null ? _lastTestMessage : null,
              lastTestedAt: _lastTestOk != null
                  ? DateTime.now().millisecondsSinceEpoch
                  : null,
            );
          }

          if (!widget.project.isMultiwork) {
            await repo.enableMultiwork(
              projectId: widget.project.id,
              ownerNickname: _ownerNickController.text.trim(),
              webDavConfig: savedDav,
            );
          } else {
            final selfId = teamState.currentMemberId ?? widget.project.ownerMemberId;
            final prevNick = (teamState.currentNickname ??
                    widget.project.currentMemberNickname ??
                    '')
                .trim();
            final nextNick = _ownerNickController.text.trim();
            if (selfId != null && nextNick != prevNick) {
              await repo.updateCurrentNickname(
                projectId: widget.project.id,
                memberId: selfId,
                nickname: nextNick,
              );
            }
          }

          for (final m in _draftMembers) {
            if (m.isOwner) continue;
            if (m.isNew) {
              await repo.addMember(
                projectId: widget.project.id,
                nickname: m.nickname,
                permissions: m.permissions,
              );
            } else if (m.isDirty) {
              await repo.updateMemberPermissions(
                memberId: m.id,
                permissions: m.permissions,
              );
            }
          }

          unawaited(
            ref
                .read(projectSyncCoordinatorProvider)
                .syncProject(widget.project.id),
          );
        } else if (widget.project.isMultiwork) {
          await repo.disableMultiwork(widget.project.id);
        }
      } else {
        // Non-owner member: may update own nickname if allowed/changed.
        final selfId = teamState.currentMemberId;
        final prevNick = (teamState.currentNickname ?? '').trim();
        final nextNick = _ownerNickController.text.trim();
        if (selfId != null && nextNick.isNotEmpty && nextNick != prevNick) {
          await repo.updateCurrentNickname(
            projectId: widget.project.id,
            memberId: selfId,
            nickname: nextNick,
          );
        }
      }

      if (mounted) _closeDialog();
    } on MultiworkOperationException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e.messageRu;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Не удалось сохранить настройки. Попробуйте ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < 600;
    final teamState = ref.watch(projectTeamStateProvider(widget.project.id));
    final davAsync = ref.watch(projectWebDavConfigProvider(widget.project.id));
    final membersAsync = ref.watch(projectMembersProvider(widget.project.id));

    if (davAsync.hasValue) {
      _seedWebDavIfNeeded(davAsync.value);
    }
    if (membersAsync.hasValue) {
      _seedMembersIfNeeded(membersAsync.value!);
    }

    final isOwnerOrSolo = !teamState.isMultiwork || teamState.isOwner;
    final titleText = 'Настройки проекта «${_nameController.text.trim().isEmpty ? widget.project.name : _nameController.text.trim()}»';

    final content = FocusTraversalGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    titleText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Закрыть',
                onPressed: _saving ? null : _confirmDiscard,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppSegmentedControl<_ProjectSettingsTab>(
            expanded: true,
            selected: _tab,
            items: const <({_ProjectSettingsTab value, String label})>[
              (value: _ProjectSettingsTab.general, label: 'Общие'),
              (value: _ProjectSettingsTab.team, label: 'Команда'),
            ],
            onChanged: (next) => setState(() => _tab = next),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: IndexedStack(
              index: _tab == _ProjectSettingsTab.general ? 0 : 1,
              children: <Widget>[
                SingleChildScrollView(
                  controller: _generalScroll,
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _buildGeneralTab(c, isOwnerOrSolo: isOwnerOrSolo),
                ),
                SingleChildScrollView(
                  controller: _teamScroll,
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _buildTeamTab(
                    c,
                    teamState: teamState,
                    isOwnerOrSolo: isOwnerOrSolo,
                    isMobile: isMobile,
                  ),
                ),
              ],
            ),
          ),
          if (_saveError != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            _InlineErrorRow(message: _saveError!),
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AppButton(
                label: 'Отмена',
                variant: AppButtonVariant.ghost,
                onPressed: _saving ? null : _confirmDiscard,
              ),
              AppButton(
                label: _saving ? 'Сохраняем…' : 'Сохранить',
                variant: AppButtonVariant.primary,
                onPressed: _saving ? null : () => _save(teamState),
              ),
            ],
          ),
        ],
      ),
    );

    return PopScope(
      canPop: _closing || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: isMobile
          ? Dialog.fullscreen(
              backgroundColor: c.cardSurface,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: content,
                ),
              ),
            )
          : Dialog(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
              backgroundColor: c.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                side: BorderSide(color: c.borderStrong, width: 1),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 640,
                  maxHeight: (size.height - 48).clamp(320.0, 760.0),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: content,
                ),
              ),
            ),
    );
  }

  Widget _buildGeneralTab(AppColors c, {required bool isOwnerOrSolo}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppInput(
          labelText: 'Название проекта',
          controller: _nameController,
          hintText: 'Название проекта',
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        if (widget.areas.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Text('Сфера жизни', style: AppTypography.meta(c)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _AreaSelectChip(
                label: 'Без сферы',
                selected: _selectedAreaId == null,
                onTap: () => setState(() => _selectedAreaId = null),
              ),
              for (final area in widget.areas)
                _AreaSelectChip(
                  label: area.name,
                  colorToken: area.colorToken,
                  selected: _selectedAreaId == area.id,
                  onTap: () => setState(() => _selectedAreaId = area.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Цвет', style: AppTypography.meta(c)),
        const SizedBox(height: 6),
        _DotColorPicker(
          selectedToken: _selectedColor,
          onSelected: (token) => setState(() => _selectedColor = token),
        ),
        if (widget.project.isMultiwork) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.lg),
          Builder(
            builder: (ctx) {
              final notifSettings = ref
                      .watch(
                        projectNotificationSettingsProvider(widget.project.id),
                      )
                      .asData
                      ?.value ??
                  ProjectNotificationSettings.defaults;
              return Row(
                children: <Widget>[
                  Icon(
                    notifSettings.enabled
                        ? Icons.notifications_outlined
                        : Icons.notifications_off_outlined,
                    size: 18,
                    color: notifSettings.enabled
                        ? c.textSecondary
                        : c.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Уведомления проекта',
                          style: AppTypography.sectionTitle(c)
                              .copyWith(color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notifSettings.summaryRu(),
                          style: AppTypography.meta(c)
                              .copyWith(color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  AppButton(
                    label: 'Настроить',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => showProjectNotificationSettingsDialog(
                      context,
                      project: widget.project,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
        if (widget.onDelete != null && isOwnerOrSolo) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Удаление проекта',
                      style: AppTypography.sectionTitle(c)
                          .copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Проект и секции будут удалены. Задачи сохранятся.',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppButton(
                label: 'Удалить',
                variant: AppButtonVariant.danger,
                onPressed: _saving
                    ? null
                    : () async {
                        final deleted = await widget.onDelete!();
                        if (deleted && mounted) _closeDialog();
                      },
              ),
            ],
          ),
        ] else if (widget.onDelete != null && !isOwnerOrSolo) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Удалить только у себя',
                      style: AppTypography.sectionTitle(c)
                          .copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Проект удалится только на этом устройстве и останется у владельца и других участников.',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppButton(
                label: 'Удалить',
                variant: AppButtonVariant.danger,
                onPressed: _saving
                    ? null
                    : () async {
                        final deleted = await widget.onDelete!();
                        if (deleted && mounted) _closeDialog();
                      },
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTeamTab(
    AppColors c, {
    required ProjectTeamState teamState,
    required bool isOwnerOrSolo,
    required bool isMobile,
  }) {
    if (!isOwnerOrSolo) {
      return _buildMemberReadOnlyTeamTab(c, teamState);
    }

    final folderPath =
        ProjectWebDavConfigModel.displayFolderForProject(widget.project.id);
    final nonOwnerMembers =
        _draftMembers.where((m) => !m.isOwner && !m.isRemoved).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _AdaptiveTeamSwitch(
          label: 'Командная работа (Multiwork)',
          subtitle: _multiworkEnabled
              ? null
              : 'Общим станет только этот проект. Личные задачи, привычки и WebDAV не затрагиваются.',
          value: _multiworkEnabled,
          onChanged: _saving
              ? null
              : (v) => _handleToggleMultiwork(
                    v,
                    savedDav: teamState.webDavConfig,
                  ),
        ),
        AnimatedSize(
          duration: AppSpacing.anim(context, AppSpacing.animStandard),
          curve: AppSpacing.animCurve,
          alignment: Alignment.topCenter,
          child: !_multiworkEnabled
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: AppSpacing.md),
                    AppInput(
                      labelText: 'Ваш никнейм',
                      controller: _ownerNickController,
                      hintText: 'Например: Антон',
                      errorText: _ownerNickError,
                      onChanged: (_) {
                        if (_ownerNickError != null) {
                          setState(() => _ownerNickError = null);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Divider(color: c.borderSubtle, height: 1),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'WebDAV проекта',
                      style: AppTypography.sectionTitle(c)
                          .copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        AppChoiceChip(
                          label: 'Koofr',
                          selected:
                              _webDavPreset == WebDavProviderPreset.koofr,
                          onTap: () => _selectWebDavPreset(
                            WebDavProviderPreset.koofr,
                          ),
                        ),
                        AppChoiceChip(
                          label: 'Яндекс.Диск',
                          selected:
                              _webDavPreset == WebDavProviderPreset.yandex,
                          onTap: () => _selectWebDavPreset(
                            WebDavProviderPreset.yandex,
                          ),
                        ),
                        AppChoiceChip(
                          label: 'Свой',
                          selected:
                              _webDavPreset == WebDavProviderPreset.custom,
                          onTap: () => _selectWebDavPreset(
                            WebDavProviderPreset.custom,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppInput(
                      labelText: 'HTTPS URL',
                      controller: _webDavUrlController,
                      hintText: 'https://webdav.example.com',
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) =>
                          _onWebDavFieldEdited(urlChanged: true),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    LayoutBuilder(
                      builder: (ctx, constraints) {
                        final loginField = AppInput(
                          labelText: 'Логин',
                          controller: _webDavUserController,
                          hintText: 'user@example.com',
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => _onWebDavFieldEdited(),
                        );
                        final passwordField = AppInput(
                          labelText: 'Пароль',
                          controller: _webDavPassController,
                          obscureText: _obscurePassword,
                          hintText: 'Пароль приложения',
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => _onWebDavFieldEdited(),
                          suffixIcon: Semantics(
                            button: true,
                            label: _obscurePassword
                                ? 'Показать пароль'
                                : 'Скрыть пароль',
                            child: Tooltip(
                              message: _obscurePassword
                                  ? 'Показать пароль'
                                  : 'Скрыть пароль',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 16,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );

                        if (constraints.maxWidth >= 480) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(child: loginField),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: passwordField),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            loginField,
                            const SizedBox(height: AppSpacing.sm),
                            passwordField,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Папка проекта', style: AppTypography.meta(c)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSurface1,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusControl),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: SelectableText(
                        folderPath,
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        AppButton(
                          label: _testingWebDav
                              ? 'Проверяем…'
                              : 'Проверить соединение',
                          variant: AppButtonVariant.secondary,
                          onPressed:
                              _testingWebDav ? null : _testWebDavConnection,
                        ),
                        _WebDavStatusInline(
                          testing: _testingWebDav,
                          ok: _lastTestOk,
                          message: _lastTestMessage,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Divider(color: c.borderSubtle, height: 1),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Участники и права',
                      style: AppTypography.sectionTitle(c)
                          .copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: AppInput(
                            controller: _newMemberController,
                            hintText: 'Никнейм участника',
                            errorText: _newMemberError,
                            onChanged: (_) {
                              if (_newMemberError != null) {
                                setState(() => _newMemberError = null);
                              }
                            },
                            onSubmitted: (_) => _addDraftMember(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        if (isMobile)
                          AppIconButton(
                            icon: Icons.add_rounded,
                            tooltip: 'Добавить участника',
                            onPressed: _addDraftMember,
                          )
                        else
                          AppButton(
                            label: 'Добавить',
                            variant: AppButtonVariant.secondary,
                            onPressed: _addDraftMember,
                          ),
                      ],
                    ),
                    if (_memberActionError != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      _InlineErrorRow(message: _memberActionError!),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (nonOwnerMembers.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Text(
                          'Пока только вы',
                          style: AppTypography.meta(c)
                              .copyWith(color: c.textMuted),
                        ),
                      )
                    else
                      Column(
                        children: <Widget>[
                          for (final member in nonOwnerMembers)
                            _MemberPermissionsRow(
                              member: member,
                              expanded:
                                  _expandedMemberIds.contains(member.id),
                              copied: _copiedMemberIds.contains(member.id),
                              codeBlockedByDirty: member.isDirty ||
                                  _webDavDirty ||
                                  !widget.project.isMultiwork,
                              isMobile: isMobile,
                              onToggleExpand: () => setState(() {
                                if (_expandedMemberIds.contains(member.id)) {
                                  _expandedMemberIds.remove(member.id);
                                } else {
                                  _expandedMemberIds.add(member.id);
                                }
                              }),
                              onSetExpanded: (exp) => setState(() {
                                if (exp) {
                                  _expandedMemberIds.add(member.id);
                                } else {
                                  _expandedMemberIds.remove(member.id);
                                }
                              }),
                              onPermissionChanged: (next) => setState(() {
                                member.permissions = next;
                              }),
                              onCopyCode: () => _copyInviteCode(member),
                              onDelete: () => _removeMember(member),
                            ),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildMemberReadOnlyTeamTab(
    AppColors c,
    ProjectTeamState teamState,
  ) {
    final host = teamState.webDavConfig?.displayHost ?? 'Не задан';
    final perms = teamState.access.permissions;
    final activeMembers =
        teamState.members.where((m) => !m.isRemoved).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppInput(
          labelText: 'Ваш никнейм',
          controller: _ownerNickController,
          hintText: 'Никнейм',
          errorText: _ownerNickError,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Ваши права · ${perms.summaryRu()}',
          style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final desc in MultiworkPermissions.descriptors)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Icon(
                  _readPermValue(perms, desc.key)
                      ? Icons.check_rounded
                      : Icons.lock_outline_rounded,
                  size: 14,
                  color: _readPermValue(perms, desc.key)
                      ? c.semanticSuccess
                      : c.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    desc.label,
                    style: AppTypography.bodyDesktop(c).copyWith(
                      color: _readPermValue(perms, desc.key)
                          ? c.textPrimary
                          : c.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        Divider(color: c.borderSubtle, height: 1),
        const SizedBox(height: AppSpacing.md),
        _PreviewMetaRow(label: 'WebDAV', value: host),
        const SizedBox(height: 6),
        _PreviewMetaRow(
          label: 'Папка проекта',
          value: ProjectWebDavConfigModel.displayFolderForProject(
            widget.project.id,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            AppButton(
              label: _testingWebDav ? 'Проверяем…' : 'Проверить соединение',
              variant: AppButtonVariant.secondary,
              onPressed: (_testingWebDav || _syncingProject)
                  ? null
                  : () => _testMemberWebDavConnection(teamState.webDavConfig),
            ),
            AppButton(
              label: _syncingProject ? 'Синхронизация…' : 'Синхронизировать',
              variant: AppButtonVariant.secondary,
              onPressed:
                  (_testingWebDav || _syncingProject) ? null : _syncProjectNow,
            ),
          ],
        ),
        if (_testingWebDav || _lastTestOk != null || _lastTestMessage != 'Не проверено') ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _WebDavStatusInline(
            testing: _testingWebDav,
            ok: _lastTestOk,
            message: _lastTestMessage,
          ),
        ],
        if (_lastSyncMessage != null) ...<Widget>[
          const SizedBox(height: 6),
          _WebDavStatusInline(
            testing: _syncingProject,
            ok: _lastSyncOk,
            message: _lastSyncMessage!,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text('Участники', style: AppTypography.sectionTitle(c)),
        const SizedBox(height: 6),
        for (final m in activeMembers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    m.nickname,
                    style: AppTypography.bodyDesktop(c),
                  ),
                ),
                Text(
                  m.roleLabel,
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

bool _readPermValue(MultiworkPermissions p, String key) {
  return switch (key) {
    'canViewOthers' => p.canViewOthers,
    'canCreate' => p.canCreate,
    'canEdit' => p.canEdit,
    'canDelete' => p.canDelete,
    'canAssign' => p.canAssign,
    'canManageSections' => p.canManageSections,
    _ => false,
  };
}

MultiworkPermissions _writePermValue(
  MultiworkPermissions p,
  String key,
  bool value,
) {
  return switch (key) {
    'canViewOthers' => p.copyWith(canViewOthers: value),
    'canCreate' => p.copyWith(canCreate: value),
    'canEdit' => p.copyWith(canEdit: value),
    'canDelete' => p.copyWith(canDelete: value),
    'canAssign' => p.copyWith(canAssign: value),
    'canManageSections' => p.copyWith(canManageSections: value),
    _ => p,
  };
}

class _MemberPermissionsRow extends StatelessWidget {
  final _DraftMember member;
  final bool expanded;
  final bool copied;
  final bool codeBlockedByDirty;
  final bool isMobile;
  final VoidCallback onToggleExpand;
  final ValueChanged<bool> onSetExpanded;
  final ValueChanged<MultiworkPermissions> onPermissionChanged;
  final VoidCallback onCopyCode;
  final VoidCallback onDelete;

  const _MemberPermissionsRow({
    required this.member,
    required this.expanded,
    required this.copied,
    required this.codeBlockedByDirty,
    required this.isMobile,
    required this.onToggleExpand,
    required this.onSetExpanded,
    required this.onPermissionChanged,
    required this.onCopyCode,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final minHeight = isMobile ? 56.0 : 44.0;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  onSetExpanded(false),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  onSetExpanded(true),
            },
            child: InkWell(
              onTap: onToggleExpand,
              splashFactory: NoSplash.splashFactory,
              hoverColor: c.hoverFill,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.keyboard_arrow_right_rounded,
                        size: 16,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              member.nickname,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: (isMobile
                                      ? AppTypography.bodyMobile(c)
                                      : AppTypography.bodyDesktop(c))
                                  .copyWith(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              isMobile
                                  ? member.permissions.summaryShort()
                                  : member.permissions.summaryRu(),
                              style: AppTypography.meta(c).copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: isMobile ? 72 : 112,
                        ),
                        child: AppButton(
                          label: copied ? 'Скопировано' : 'Код',
                          icon: copied ? Icons.check_rounded : Icons.key_rounded,
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.secondary,
                          onPressed: codeBlockedByDirty ? null : onCopyCode,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (isMobile)
                        AppIconButton(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Удалить участника «${member.nickname}»',
                          iconColor: c.semanticDanger,
                          onPressed: onDelete,
                        )
                      else
                        AppButton(
                          label: 'Удалить',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.danger,
                          onPressed: onDelete,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (codeBlockedByDirty)
            Padding(
              padding: EdgeInsets.only(
                left: isMobile ? 8 : 24,
                bottom: 6,
              ),
              child: Text(
                'Сохраните изменения, чтобы получить код',
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11.5,
                  color: c.textMuted,
                ),
              ),
            ),
          if (expanded)
            Padding(
              padding: EdgeInsets.only(
                left: isMobile ? 8 : 24,
                bottom: AppSpacing.sm,
              ),
              child: Column(
                children: <Widget>[
                  for (final desc in MultiworkPermissions.descriptors)
                    _AdaptiveTeamSwitch(
                      compact: true,
                      label: desc.label,
                      value: _readPermValue(member.permissions, desc.key),
                      onChanged: (next) => onPermissionChanged(
                        _writePermValue(member.permissions, desc.key, next),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WebDavStatusInline extends StatelessWidget {
  final bool testing;
  final bool? ok;
  final String message;

  const _WebDavStatusInline({
    required this.testing,
    required this.ok,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (testing) {
      return Text(
        'Проверяем…',
        style: AppTypography.meta(c).copyWith(color: c.textSecondary),
      );
    }
    if (ok == true) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.check_rounded, size: 15, color: c.semanticSuccess),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              message,
              style: AppTypography.meta(c).copyWith(color: c.textPrimary),
            ),
          ),
        ],
      );
    }
    if (ok == false) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 15, color: c.semanticDanger),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              message,
              style: AppTypography.meta(c).copyWith(color: c.semanticDanger),
            ),
          ),
        ],
      );
    }
    return Text(
      message,
      style: AppTypography.meta(c).copyWith(color: c.textMuted),
    );
  }
}

class _InlineErrorRow extends StatelessWidget {
  final String message;

  const _InlineErrorRow({required this.message});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Icons.error_outline_rounded,
            size: 14,
            color: c.semanticDanger,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            message,
            style: AppTypography.meta(c).copyWith(
              color: c.semanticDanger,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Manage Sections dialog (rename, reorder via drag or arrows, delete)
// =============================================================================

class _ManageSectionsDialog extends StatefulWidget {
  final String title;
  final String deleteMessage;
  final List<Section> initialSections;
  final Future<void> Function(String sectionId, String newName) onRename;
  final Future<void> Function(List<String> orderedSectionIds) onReorder;
  final Future<void> Function(String sectionId) onDelete;
  final bool canManage;

  const _ManageSectionsDialog({
    required this.title,
    required this.deleteMessage,
    required this.initialSections,
    required this.onRename,
    required this.onReorder,
    required this.onDelete,
    required this.canManage,
  });

  @override
  State<_ManageSectionsDialog> createState() => _ManageSectionsDialogState();
}

class _ManageSectionsDialogState extends State<_ManageSectionsDialog> {
  late List<Section> _sections;
  final TextEditingController _editController = TextEditingController();
  final FocusNode _editFocusNode = FocusNode();
  String? _editingSectionId;
  String? _editError;
  String? _actionError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sections = List<Section>.from(widget.initialSections)
      ..sort((a, b) {
        final cmp = a.sortOrder.compareTo(b.sortOrder);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
  }

  @override
  void dispose() {
    _editController.dispose();
    _editFocusNode.dispose();
    super.dispose();
  }

  void _startEdit(Section section) {
    if (!widget.canManage || _busy) return;
    setState(() {
      _editingSectionId = section.id;
      _editController.text = section.name;
      _editController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: section.name.length,
      );
      _editError = null;
      _actionError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingSectionId == section.id) {
        _editFocusNode.requestFocus();
      }
    });
  }

  void _cancelEdit() {
    if (_busy) return;
    setState(() {
      _editingSectionId = null;
      _editError = null;
    });
  }

  Future<void> _saveEdit(Section section) async {
    if (!widget.canManage || _busy) return;
    final clean = _editController.text.trim();
    if (clean.isEmpty) {
      setState(() => _editError = 'Введите название');
      return;
    }
    if (clean == section.name) {
      setState(() {
        _editingSectionId = null;
        _editError = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _editError = null;
      _actionError = null;
    });
    try {
      await widget.onRename(section.id, clean);
      if (!mounted) return;
      final idx = _sections.indexWhere((s) => s.id == section.id);
      setState(() {
        if (idx >= 0) {
          _sections[idx] = _sections[idx].copyWith(name: clean);
        }
        _editingSectionId = null;
        _busy = false;
      });
      _announce(context, 'Секция переименована в «$clean»');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _editError = 'Не удалось переименовать';
      });
    }
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (!widget.canManage || _busy) return;
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= _sections.length ||
        newIndex < 0 ||
        newIndex >= _sections.length) {
      return;
    }
    final previous = List<Section>.from(_sections);
    final moved = _sections.removeAt(oldIndex);
    _sections.insert(newIndex, moved);
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await widget.onReorder(_sections.map((s) => s.id).toList());
      if (!mounted) return;
      setState(() => _busy = false);
      _announce(
        context,
        'Секция «${moved.name}» перемещена на позицию ${newIndex + 1}',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sections = previous;
        _busy = false;
        _actionError = 'Не удалось изменить порядок секций';
      });
    }
  }

  Future<void> _deleteSection(Section section) async {
    if (!widget.canManage || _busy) return;
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Удалить секцию «${section.name}»?',
      message: widget.deleteMessage,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await widget.onDelete(section.id);
      if (!mounted) return;
      setState(() {
        _sections.removeWhere((s) => s.id == section.id);
        if (_editingSectionId == section.id) {
          _editingSectionId = null;
          _editError = null;
        }
        _busy = false;
      });
      _announce(context, 'Секция «${section.name}» удалена');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _actionError = 'Не удалось удалить секцию';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final canReorder = widget.canManage &&
        !_busy &&
        _editingSectionId == null &&
        _sections.length > 1;
    final btnSize = isMobile ? 32.0 : 28.0;

    return Dialog(
      insetPadding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      backgroundColor: c.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
        side: BorderSide(color: c.borderStrong, width: 1),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 480,
          maxHeight: 540,
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? AppSpacing.lg : AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.title,
                          style: AppTypography.screenTitle(c)
                              .copyWith(fontSize: 16),
                        ),
                        if (_sections.length > 1 && widget.canManage) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            'Перетащите за иконку или используйте стрелки',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11.5,
                              color: c.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Закрыть',
                    onPressed: _busy
                        ? null
                        : () => safePopModalRoute<void>(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_sections.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'Нет секций',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: _sections.length,
                    onReorderItem: (oldIndex, newIndex) {
                      _reorder(oldIndex, newIndex);
                    },
                    itemBuilder: (ctx, idx) {
                      final section = _sections[idx];
                      final isEditing = _editingSectionId == section.id;

                      return Container(
                        key: ValueKey<String>('manage_sec_row_${section.id}'),
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: isEditing ? 6 : 4,
                        ),
                        decoration: BoxDecoration(
                          color: isEditing ? c.selectedSurface : c.controlSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusControl),
                          border: Border.all(
                            color: isEditing ? c.accentPrimary : c.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: isEditing
                            ? CallbackShortcuts(
                                bindings: <ShortcutActivator, VoidCallback>{
                                  const SingleActivator(
                                    LogicalKeyboardKey.escape,
                                  ): _cancelEdit,
                                },
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      child: AppInput(
                                        key: ValueKey<String>(
                                          'manage_sec_input_${section.id}',
                                        ),
                                        controller: _editController,
                                        focusNode: _editFocusNode,
                                        hintText: 'Название секции',
                                        errorText: _editError,
                                        onChanged: (_) {
                                          if (_editError != null) {
                                            setState(() => _editError = null);
                                          }
                                        },
                                        onSubmitted: (_) => _saveEdit(section),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    AppIconButton(
                                      key: ValueKey<String>(
                                        'manage_sec_save_${section.id}',
                                      ),
                                      icon: Icons.check_rounded,
                                      tooltip: 'Сохранить',
                                      size: btnSize,
                                      iconSize: 16,
                                      onPressed: _busy
                                          ? null
                                          : () => _saveEdit(section),
                                    ),
                                    const SizedBox(width: 2),
                                    AppIconButton(
                                      key: ValueKey<String>(
                                        'manage_sec_cancel_${section.id}',
                                      ),
                                      icon: Icons.close_rounded,
                                      tooltip: 'Отмена',
                                      size: btnSize,
                                      iconSize: 16,
                                      onPressed: _busy ? null : _cancelEdit,
                                    ),
                                  ],
                                ),
                              )
                            : ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: isMobile ? 40 : 34,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    if (widget.canManage &&
                                        _sections.length > 1) ...<Widget>[
                                      ReorderableDragStartListener(
                                        index: idx,
                                        enabled: canReorder,
                                        child: Tooltip(
                                          message: 'Перетащить для изменения порядка',
                                          child: SizedBox(
                                            width: 22,
                                            height: 28,
                                            child: Icon(
                                              Icons.drag_indicator_rounded,
                                              size: 16,
                                              color: canReorder
                                                  ? c.textMuted
                                                  : c.borderStrong,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Expanded(
                                      child: Text(
                                        section.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodyDesktop(c),
                                      ),
                                    ),
                                    if (widget.canManage) ...<Widget>[
                                      if (_sections.length > 1) ...<Widget>[
                                        AppIconButton(
                                          key: ValueKey<String>(
                                            'manage_sec_up_${section.id}',
                                          ),
                                          icon: Icons.keyboard_arrow_up_rounded,
                                          tooltip: 'Переместить выше',
                                          size: btnSize,
                                          iconSize: 16,
                                          onPressed: canReorder && idx > 0
                                              ? () => _reorder(idx, idx - 1)
                                              : null,
                                        ),
                                        AppIconButton(
                                          key: ValueKey<String>(
                                            'manage_sec_down_${section.id}',
                                          ),
                                          icon: Icons.keyboard_arrow_down_rounded,
                                          tooltip: 'Переместить ниже',
                                          size: btnSize,
                                          iconSize: 16,
                                          onPressed: canReorder &&
                                                  idx + 1 < _sections.length
                                              ? () => _reorder(idx, idx + 1)
                                              : null,
                                        ),
                                      ],
                                      AppIconButton(
                                        key: ValueKey<String>(
                                          'manage_sec_edit_${section.id}',
                                        ),
                                        icon: Icons.edit_outlined,
                                        tooltip:
                                            'Переименовать секцию ${section.name}',
                                        size: btnSize,
                                        iconSize: 15,
                                        onPressed: _busy
                                            ? null
                                            : () => _startEdit(section),
                                      ),
                                      AppIconButton(
                                        key: ValueKey<String>(
                                          'manage_sec_delete_${section.id}',
                                        ),
                                        icon: Icons.delete_outline_rounded,
                                        tooltip:
                                            'Удалить секцию ${section.name}',
                                        size: btnSize,
                                        iconSize: 16,
                                        onPressed: _busy
                                            ? null
                                            : () => _deleteSection(section),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      );
                    },
                  ),
                ),
              if (_actionError != null) ...<Widget>[
                const SizedBox(height: 10),
                _InlineErrorRow(message: _actionError!),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AppButton(
                    label: 'Закрыть',
                    onPressed: _busy
                        ? null
                        : () => safePopModalRoute<void>(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
