import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../tasks/presentation/tasks_providers.dart';
import '../../domain/goal_models.dart';
import '../goals_providers.dart';

/// Opens a dark Pure-Black/Graphite dialog for creating or editing a [Goal].
Future<void> showGoalEditorDialog(
  BuildContext context, {
  Goal? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => GoalEditorDialog(existing: existing),
  );
}

class GoalEditorDialog extends ConsumerStatefulWidget {
  final Goal? existing;

  const GoalEditorDialog({super.key, this.existing});

  @override
  ConsumerState<GoalEditorDialog> createState() => _GoalEditorDialogState();
}

class _GoalEditorDialogState extends ConsumerState<GoalEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _targetValueController;
  late final TextEditingController _currentValueController;
  late final TextEditingController _unitController;

  late GoalHorizon _horizon;
  late GoalProgressMode _progressMode;
  String? _areaId;
  late LocalDate _startDate;
  LocalDate? _targetDate;
  String? _titleError;
  String? _submitError;
  bool _saving = false;

  bool get _hasUnsavedChanges {
    final existing = widget.existing;
    if (existing == null) {
      return _titleController.text.trim().isNotEmpty ||
          _descController.text.trim().isNotEmpty;
    }
    return _titleController.text.trim() != existing.title.trim() ||
        _descController.text.trim() != (existing.descriptionMd ?? '').trim() ||
        _areaId != existing.areaId;
  }

  Future<void> _confirmDiscard() async {
    if (_saving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.bgSurface2,
        title: Text(
          'Закрыть без сохранения?',
          style: AppTypography.sectionTitle(ctx.colors).copyWith(fontSize: 16),
        ),
        content: Text(
          'Изменения цели не сохранятся.',
          style: AppTypography.bodyDesktop(ctx.colors),
        ),
        actions: <Widget>[
          AppButton(
            label: 'Отмена',
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: 'Закрыть',
            variant: AppButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void initState() {
    super.initState();
    final g = widget.existing;
    _titleController = TextEditingController(text: g?.title ?? '');
    _descController = TextEditingController(text: g?.descriptionMd ?? '');

    if (g != null) {
      _horizon = GoalHorizon.fromValue(g.horizon);
      final bounds = GoalPeriodHelper.resolveGoalBounds(
        startDate: g.startDate,
        targetDate: g.targetDate,
        horizon: g.horizon,
        periodKey: g.periodKey,
        createdAt: g.createdAt,
      );
      _startDate = bounds.start;
      _targetDate = bounds.end;
      if (_targetDate == null && _horizon != GoalHorizon.indefinite) {
        _horizon = GoalHorizon.indefinite;
      }
    } else {
      _horizon = GoalHorizon.quarter;
      _startDate = LocalDate.today();
      _targetDate = GoalPeriodHelper.presetDates(_horizon, _startDate).end;
    }

    _progressMode = GoalProgressMode.fromValue(g?.progressMode);
    _targetValueController = TextEditingController(
      text: g != null ? _fmtNum(g.targetValue) : '100',
    );
    _currentValueController = TextEditingController(
      text: g != null ? _fmtNum(g.currentValue) : '0',
    );
    _unitController = TextEditingController(text: g?.unit ?? '%');
    _areaId = g?.areaId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _targetValueController.dispose();
    _currentValueController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _applyHorizonPreset(GoalHorizon next) {
    setState(() {
      _horizon = next;
      switch (next) {
        case GoalHorizon.month:
        case GoalHorizon.quarter:
        case GoalHorizon.year:
          _targetDate = GoalPeriodHelper.presetDates(next, _startDate).end;
        case GoalHorizon.custom:
          _targetDate ??= _startDate.addMonths(1);
        case GoalHorizon.indefinite:
          _targetDate = null;
      }
    });
  }

  Future<void> _pickStartDate() async {
    final now = LocalDate.today();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_startDate.year, _startDate.month, _startDate.day),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && mounted) {
      final newStart = LocalDate.fromDateTime(picked);
      setState(() {
        _startDate = newStart;
        if (_horizon == GoalHorizon.month ||
            _horizon == GoalHorizon.quarter ||
            _horizon == GoalHorizon.year) {
          _targetDate = GoalPeriodHelper.presetDates(_horizon, newStart).end;
        } else if (_targetDate != null && _targetDate! < newStart) {
          _targetDate = newStart;
        }
      });
    }
  }

  Future<void> _pickTargetDate() async {
    final now = LocalDate.today();
    final initial = _targetDate ?? _startDate.addMonths(1);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && mounted) {
      final newEnd = LocalDate.fromDateTime(picked);
      setState(() {
        if (newEnd < _startDate) {
          _startDate = newEnd;
        }
        _targetDate = newEnd;
        if (_horizon == GoalHorizon.indefinite) {
          _horizon = GoalHorizon.custom;
        } else if (_horizon != GoalHorizon.custom) {
          final expectedPresetEnd =
              GoalPeriodHelper.presetDates(_horizon, _startDate).end;
          if (expectedPresetEnd != newEnd) {
            _horizon = GoalHorizon.custom;
          }
        }
      });
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (_saving) return;
    if (title.isEmpty) {
      setState(() => _titleError = 'Введите название цели');
      return;
    }

    final parsedTarget =
        double.tryParse(_targetValueController.text.replaceAll(',', '.').trim());
    final parsedCurrent = double.tryParse(
        _currentValueController.text.replaceAll(',', '.').trim());
    if (_progressMode == GoalProgressMode.manual) {
      if (parsedTarget == null || parsedTarget <= 0) {
        setState(() => _submitError = 'Целевое значение должно быть больше 0');
        return;
      }
      if (parsedCurrent == null || parsedCurrent < 0) {
        setState(() => _submitError = 'Текущее значение не может быть отрицательным');
        return;
      }
    }

    setState(() {
      _titleError = null;
      _submitError = null;
      _saving = true;
    });

    try {
      final repo = ref.read(goalRepositoryProvider);
      final areas = ref.read(areasProvider).asData?.value ?? const <Area>[];
      final areaColor = _areaId != null
          ? (areas.where((a) => a.id == _areaId).firstOrNull?.colorToken ?? '')
          : '';
      final targetVal = parsedTarget ?? 100.0;
      final currentVal = parsedCurrent ?? 0.0;

      final resolvedTargetDate =
          _horizon == GoalHorizon.indefinite ? null : _targetDate;
      final resolvedHorizon =
          resolvedTargetDate == null ? GoalHorizon.indefinite : _horizon;
      final period = GoalPeriodHelper.derivePeriodKey(
        horizon: resolvedHorizon,
        start: _startDate,
        end: resolvedTargetDate,
      );

      if (widget.existing == null) {
        await repo.createGoal(
          title: title,
          descriptionMd: _descController.text.trim().isEmpty
              ? null
              : _descController.text.trim(),
          areaId: _areaId,
          horizon: resolvedHorizon,
          periodKey: period,
          startDate: _startDate,
          targetDate: resolvedTargetDate,
          progressMode: _progressMode,
          targetValue: targetVal <= 0 ? 100.0 : targetVal,
          currentValue: currentVal < 0 ? 0.0 : currentVal,
          unit: _unitController.text.trim(),
          colorToken: areaColor,
        );
      } else {
        await repo.updateGoal(widget.existing!.id, <String, Object?>{
          'title': title,
          'descriptionMd': _descController.text.trim().isEmpty
              ? null
              : _descController.text.trim(),
          'areaId': _areaId,
          'horizon': resolvedHorizon.value,
          'periodKey': period,
          'startDate': _startDate.toIsoString(),
          'targetDate': resolvedTargetDate?.toIsoString(),
          'progressMode': _progressMode.value,
          'targetValue': targetVal <= 0 ? 100.0 : targetVal,
          'currentValue': currentVal < 0 ? 0.0 : currentVal,
          'unit': _unitController.text.trim().isEmpty
              ? null
              : _unitController.text.trim(),
          'colorToken': areaColor,
        });
      }

      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = 'Не удалось сохранить цель. Попробуйте ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final screenSize = MediaQuery.sizeOf(context);
    final isMobile = screenSize.width < AppSpacing.desktopBreakpoint;
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final inputHeight = isMobile
        ? AppSpacing.inputHeightMdMobile
        : AppSpacing.controlHeightMd;

    final isIndefinite = _horizon == GoalHorizon.indefinite;
    final durationDays =
        _targetDate != null ? _targetDate!.differenceInDays(_startDate) + 1 : null;

    return PopScope(
      canPop: !_hasUnsavedChanges || _saving,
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
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 580,
          maxHeight: isMobile ? screenSize.height * 0.9 : 720,
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? AppSpacing.lg : AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.existing == null ? 'Новая цель' : 'Редактировать цель',
                style: AppTypography.screenTitle(c).copyWith(fontSize: 18),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      AppInput(
                        controller: _titleController,
                        labelText: 'Название цели',
                        hintText: 'Например: Выйти на стабильный режим тренировок',
                        errorText: _titleError,
                        onChanged: (_) {
                          if (_titleError != null) {
                            setState(() => _titleError = null);
                          }
                        },
                        autofocus: true,
                      ),
              const SizedBox(height: 12),
              AppInput(
                controller: _descController,
                labelText: 'Критерий успеха / Описание',
                hintText: 'По какому результату пойму, что цель закрыта',
                maxLines: 3,
              ),
              const SizedBox(height: 14),
              Text('Срок цели', style: AppTypography.meta(c)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final h in GoalHorizon.values)
                    _OptionChip(
                      label: h.label,
                      selected: _horizon == h,
                      onTap: () => _applyHorizonPreset(h),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: _DatePickerField(
                      label: 'Дата старта',
                      valueText: _startDate.year != LocalDate.today().year
                          ? '${_startDate.formatShortRussian()} ${_startDate.year}'
                          : _startDate.formatShortRussian(),
                      hasValue: true,
                      height: inputHeight,
                      onTap: _pickStartDate,
                    ),
                  ),
                  if (!isIndefinite) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DatePickerField(
                        label: 'Дата окончания',
                        valueText: _targetDate != null
                            ? (_targetDate!.year != LocalDate.today().year
                                ? '${_targetDate!.formatShortRussian()} ${_targetDate!.year}'
                                : _targetDate!.formatShortRussian())
                            : 'Выбрать дату',
                        hasValue: _targetDate != null,
                        height: inputHeight,
                        onTap: _pickTargetDate,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isIndefinite || durationDays == null
                    ? 'Бессрочная цель: без дедлайна. Для привычек прогресс копится до целевого числа.'
                    : 'Длительность: $durationDays дн — прогресс привычек считается накопительно за весь срок.',
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11.5,
                  color: c.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Text('Режим прогресса', style: AppTypography.meta(c)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final m in GoalProgressMode.values)
                    _OptionChip(
                      label: m.label,
                      selected: _progressMode == m,
                      onTap: () => setState(() => _progressMode = m),
                    ),
                ],
              ),
              if (_progressMode == GoalProgressMode.manual) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppInput(
                        controller: _currentValueController,
                        labelText: 'Текущее',
                        hintText: '0',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppInput(
                        controller: _targetValueController,
                        labelText: 'Цель',
                        hintText: '100',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppInput(
                        controller: _unitController,
                        labelText: 'Единица',
                        hintText: '%, км, книг',
                      ),
                    ),
                  ],
                ),
              ] else if (isIndefinite) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppInput(
                        controller: _targetValueController,
                        labelText: 'Целевое число',
                        hintText: '100',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppInput(
                        controller: _unitController,
                        labelText: 'Единица',
                        hintText: 'вып., км, раз',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'Ориентир для привычек без срока (например: 100 тренировок или 500 км).',
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11,
                    color: c.textMuted,
                  ),
                ),
              ],
              if (areas.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Text('Сфера жизни', style: AppTypography.meta(c)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: AppFilterMenuButton<String?>(
                          label: _areaId == null
                              ? 'Без сферы'
                              : (areas
                                      .where((a) => a.id == _areaId)
                                      .firstOrNull
                                      ?.name ??
                                  'Без сферы'),
                          dotColor: _areaId != null
                              ? c.dotColor(areas
                                  .where((a) => a.id == _areaId)
                                  .firstOrNull
                                  ?.colorToken)
                              : null,
                          active: _areaId != null,
                          tooltip: 'Сфера жизни',
                          items: <({
                            String? value,
                            String label,
                            Color? dotColor,
                            bool selected
                          })>[
                            (
                              value: null,
                              label: 'Без сферы',
                              dotColor: null,
                              selected: _areaId == null,
                            ),
                            for (final a in areas)
                              (
                                value: a.id,
                                label: a.name,
                                dotColor: c.dotColor(a.colorToken),
                                selected: _areaId == a.id,
                              ),
                          ],
                          onSelected: (id) => setState(() => _areaId = id),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AppButton(
                    label: 'Отмена',
                    variant: AppButtonVariant.ghost,
                    onPressed: _saving ? null : _confirmDiscard,
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    label: widget.existing == null ? 'Создать' : 'Сохранить',
                    variant: AppButtonVariant.primary,
                    onPressed: _saving ? null : _save,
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

class _DatePickerField extends StatelessWidget {
  final String label;
  final String valueText;
  final bool hasValue;
  final double height;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.valueText,
    required this.hasValue,
    required this.height,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: AppTypography.meta(c)),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: c.bgSurface2,
              borderRadius: BorderRadius.circular(
                AppSpacing.radiusControl,
              ),
              border: Border.all(
                color: c.borderSubtle,
                width: 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.event_outlined,
                  size: 15,
                  color: c.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    valueText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      color: hasValue ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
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
        child: Text(
          label,
          style: AppTypography.meta(c).copyWith(
            color: selected ? c.textPrimary : c.textSecondary,
          ),
        ),
      ),
    );
  }
}
