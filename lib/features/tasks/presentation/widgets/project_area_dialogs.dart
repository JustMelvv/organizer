import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';

/// Minimalist dark dialog for creating a Life Area.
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

/// Minimalist dark dialog for editing an existing Life Area.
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

/// Minimalist dark dialog for creating a Project (optionally linked to an Area).
Future<void> showCreateProjectDialog(
  BuildContext context, {
  required List<Area> areas,
  String? initialAreaId,
  required Future<void> Function(String name, String colorToken, String? areaId)
      onSubmit,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Новый проект',
      hintText: 'Название проекта',
      submitLabel: 'Создать проект',
      showColorPicker: true,
      showAreaPicker: true,
      areas: areas,
      initialAreaId: initialAreaId,
      onSubmit: onSubmit,
    ),
  );
}

/// Minimalist dark dialog for editing an existing Project (name, color, and assigned Area).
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
    builder: (ctx) => _CreateNamedEntityDialog(
      title: 'Редактировать проект',
      hintText: 'Название проекта',
      submitLabel: 'Сохранить',
      showColorPicker: true,
      showAreaPicker: true,
      areas: areas,
      initialName: project.name,
      initialColorToken: project.colorToken,
      initialAreaId: project.areaId,
      onSubmit: onSubmit,
      onDelete: onDelete,
    ),
  );
}

/// Minimalist dark dialog for creating a Section inside a Project.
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

class _CreateNamedEntityDialog extends StatefulWidget {
  final String title;
  final String hintText;
  final String submitLabel;
  final bool showColorPicker;
  final bool showAreaPicker;
  final List<Area> areas;
  final String? initialName;
  final String? initialColorToken;
  final String? initialAreaId;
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
    this.showAreaPicker = false,
    this.areas = const <Area>[],
    this.initialName,
    this.initialColorToken,
    this.initialAreaId,
  });

  @override
  State<_CreateNamedEntityDialog> createState() =>
      _CreateNamedEntityDialogState();
}

class _CreateNamedEntityDialogState extends State<_CreateNamedEntityDialog> {
  late final TextEditingController _controller;
  late String _selectedColor;
  String? _selectedAreaId;
  String? _nameError;
  String? _submitError;
  bool _saving = false;
  bool _closing = false;

  bool get _hasUnsavedChanges =>
      _controller.text.trim() != (widget.initialName ?? '').trim() ||
      _selectedColor !=
          (widget.initialColorToken ?? DotColorToken.indigo.token) ||
      _selectedAreaId != widget.initialAreaId;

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
    _selectedColor =
        widget.initialColorToken ?? DotColorToken.indigo.token;
    _selectedAreaId = widget.initialAreaId;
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
      await widget.onSubmit(name, _selectedColor, _selectedAreaId);
      if (mounted) {
        _closeDialog();
      }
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
        if (!didPop) {
          _confirmDiscard();
        }
      },
      child: Dialog(
      insetPadding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 480),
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
              if (widget.showAreaPicker && widget.areas.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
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
              if (widget.showColorPicker) ...<Widget>[
                const SizedBox(height: 14),
                Text('Цвет', style: AppTypography.meta(c)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final dot in DotColorToken.values)
                      GestureDetector(
                        onTap: () => setState(() => _selectedColor = dot.token),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: dot.color.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _selectedColor == dot.token
                                  ? dot.color
                                  : c.borderSubtle,
                              width: _selectedColor == dot.token ? 1.8 : 1,
                            ),
                          ),
                          child: Center(
                            child: ColorDot(color: dot.color, size: 10),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (_submitError != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _submitError!,
                  style: AppTypography.meta(c).copyWith(
                    color: c.semanticDanger,
                  ),
                ),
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
                              if (deleted && mounted) {
                                _closeDialog();
                              }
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
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c.selectedSurface : c.controlSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: selected ? c.accentPrimary : c.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (colorToken != null) ...<Widget>[
              ColorDot(token: colorToken, size: 6),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: AppTypography.meta(c).copyWith(
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows a confirmation dialog before deleting an Area, Project, or Section.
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
        final route = ModalRoute.of(ctx);
        if (route != null && route.isActive && route.isCurrent) {
          final nav = Navigator.of(ctx);
          if (nav.canPop()) {
            nav.pop(value);
          }
        }
      }

      return Dialog(
        insetPadding: isMobile
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
            : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        backgroundColor: c.bgSurface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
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
              Text(message, style: AppTypography.bodyDesktop(c)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AppButton(
                    label: 'Отмена',
                    variant: AppButtonVariant.ghost,
                    onPressed: () => finish(false),
                  ),
                  const SizedBox(width: 8),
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
