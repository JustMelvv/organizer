import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../tasks/presentation/tasks_providers.dart';
import '../../../tasks/presentation/views/task_view_shared.dart';
import '../../../tasks/presentation/widgets/project_area_dialogs.dart';
import '../../domain/habit_engine.dart';
import '../../domain/habit_models.dart';
import '../habits_providers.dart';

/// Opens a clean dark modal dialog for creating or editing a habit.
Future<void> showHabitEditorDialog(
  BuildContext context, {
  Habit? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => HabitEditorDialog(existing: existing),
  );
}

class HabitEditorDialog extends ConsumerStatefulWidget {
  final Habit? existing;

  const HabitEditorDialog({super.key, this.existing});

  @override
  ConsumerState<HabitEditorDialog> createState() => _HabitEditorDialogState();
}

enum _HabitReminderCadence {
  bySchedule('По расписанию'),
  weekdays('Дни недели'),
  specificDate('Конкретная дата');

  final String label;
  const _HabitReminderCadence(this.label);
}

class _HabitEditorDialogState extends ConsumerState<HabitEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetValueController;
  late final TextEditingController _stepValueController;
  late final TextEditingController _unitController;
  late final TextEditingController _courseDurationController;
  late final TextEditingController _descriptionController;

  late HabitType _habitType;
  late HabitScheduleType _scheduleType;
  late HabitTimeOfDay _timeOfDay;
  String? _areaId;
  int _targetPerWeek = 3;
  int _antiAllowedPerWeek = 0;
  int _weekdaysMask = 0x15; // Mon, Wed, Fri (bits 0, 2, 4)
  int _intervalDays = 2;
  late LocalDate _courseStartDate;
  late bool _courseIndefinite;
  String? _reminderTime;
  late int _medicationDoseCount;
  late List<String> _medicationTimes;
  _HabitReminderCadence _reminderCadence = _HabitReminderCadence.bySchedule;
  int _reminderWeekdaysMask = 0x1F; // Mon..Fri
  LocalDate? _reminderDate;
  String? _nameError;
  String? _submitError;
  bool _saving = false;
  bool _closing = false;

  bool get _hasUnsavedChanges {
    final existing = widget.existing;
    if (existing == null) {
      return _nameController.text.trim().isNotEmpty ||
          _descriptionController.text.trim().isNotEmpty;
    }
    return _nameController.text.trim() != existing.name.trim() ||
        _descriptionController.text.trim() !=
            (existing.description?.trim() ?? '') ||
        _habitType != HabitType.fromValue(existing.habitType) ||
        _scheduleType != HabitScheduleType.fromValue(existing.scheduleType) ||
        _timeOfDay != HabitTimeOfDay.fromValue(existing.timeOfDay) ||
        _areaId != existing.areaId;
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
      message: 'Изменения привычки не сохранятся.',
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
    final h = widget.existing;
    _nameController = TextEditingController(text: h?.name ?? '');
    _targetValueController = TextEditingController(
      text: h?.targetValue != null ? _fmtNum(h!.targetValue!) : '2000',
    );
    _stepValueController = TextEditingController(
      text: h?.stepValue != null ? _fmtNum(h!.stepValue!) : '250',
    );
    _unitController = TextEditingController(text: h?.unit ?? 'мл');
    _courseDurationController = TextEditingController(
      text: (h?.courseDurationDays != null && h!.courseDurationDays! > 0)
          ? '${h.courseDurationDays}'
          : '7',
    );
    _descriptionController = TextEditingController(text: h?.description ?? '');

    _habitType = HabitType.fromValue(h?.habitType);
    _scheduleType = HabitScheduleType.fromValue(h?.scheduleType);
    _timeOfDay = HabitTimeOfDay.fromValue(h?.timeOfDay);
    _areaId = h?.areaId;
    _targetPerWeek = (h?.targetPerWeek ?? 3).clamp(1, 6);
    _antiAllowedPerWeek =
        _habitType == HabitType.anti ? (h?.targetPerWeek ?? 0).clamp(0, 6) : 0;
    _weekdaysMask = h?.weekdaysMask ?? 0x15;
    _intervalDays = (h?.intervalDays ?? 2).clamp(2, 30);
    _courseStartDate = LocalDate.tryParse(h?.courseStartDate) ??
        LocalDate.tryParse(h?.anchorDate) ??
        LocalDate.today();
    _courseIndefinite = h != null && h.courseDurationDays == null;

    final parsedTimes = HabitEngine.parseReminderTimes(h?.reminderTime);
    _medicationTimes = List<String>.from(parsedTimes);
    _medicationDoseCount =
        h != null && HabitType.fromValue(h.habitType) == HabitType.medication
            ? HabitEngine.medicationDoseCount(h)
            : 1;
    _reminderTime = parsedTimes.isNotEmpty ? parsedTimes.first : null;
    final parsedDate = LocalDate.tryParse(h?.reminderDate);
    if (parsedDate != null) {
      _reminderCadence = _HabitReminderCadence.specificDate;
      _reminderDate = parsedDate;
    } else if (h?.reminderWeekdaysMask != null &&
        h!.reminderWeekdaysMask! != 0) {
      _reminderCadence = _HabitReminderCadence.weekdays;
      _reminderWeekdaysMask = h.reminderWeekdaysMask!;
    } else {
      _reminderCadence = _HabitReminderCadence.bySchedule;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetValueController.dispose();
    _stepValueController.dispose();
    _unitController.dispose();
    _courseDurationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (_saving) return;
    if (name.isEmpty) {
      setState(() => _nameError = 'Введите название привычки');
      return;
    }

    final isQuant = _habitType == HabitType.quantitative;
    final isMed = _habitType == HabitType.medication;
    double? targetVal;
    double? stepVal;
    if (isQuant) {
      targetVal = double.tryParse(
          _targetValueController.text.replaceAll(',', '.').trim());
      stepVal = double.tryParse(
          _stepValueController.text.replaceAll(',', '.').trim());
      if (targetVal == null || targetVal <= 0) {
        setState(() => _submitError = 'Целевое значение должно быть больше 0');
        return;
      }
      if (stepVal == null || stepVal <= 0) {
        setState(() => _submitError = 'Шаг должен быть больше 0');
        return;
      }
    } else if (isMed) {
      targetVal = _medicationDoseCount.toDouble();
    }
    int? effectiveDurationDays;
    if (isMed && !_courseIndefinite) {
      final parsedDays = int.tryParse(_courseDurationController.text.trim());
      if (parsedDays == null || parsedDays < 1) {
        setState(
            () => _submitError = 'Длительность курса должна быть от 1 дня');
        return;
      }
      effectiveDurationDays = parsedDays.clamp(1, 3650);
    }

    setState(() {
      _nameError = null;
      _submitError = null;
      _saving = true;
    });

    try {
      final repo = ref.read(habitRepositoryProvider);
      final areas = ref.read(areasProvider).asData?.value ?? const <Area>[];
      final areaColor = _areaId != null
          ? (areas.where((a) => a.id == _areaId).firstOrNull?.colorToken ?? '')
          : '';

      final unit = isQuant ? _unitController.text.trim() : null;
      final reminder = isMed
          ? HabitEngine.formatReminderTimes(_medicationTimes)
          : _reminderTime;
      final int? effectiveReminderMask = !isMed &&
              reminder != null &&
              _reminderCadence == _HabitReminderCadence.weekdays
          ? _reminderWeekdaysMask
          : null;
      final String? effectiveReminderDate = !isMed &&
              reminder != null &&
              _reminderCadence == _HabitReminderCadence.specificDate
          ? (_reminderDate ?? LocalDate.today()).toIsoString()
          : null;

      final effectiveSchedule = _habitType == HabitType.anti
          ? HabitScheduleType.daily
          : _scheduleType;
      final int? effectiveTargetPerWeek = _habitType == HabitType.anti
          ? (_antiAllowedPerWeek > 0 ? _antiAllowedPerWeek : null)
          : (effectiveSchedule == HabitScheduleType.timesPerWeek
              ? _targetPerWeek
              : null);

      final String? effectiveCourseStart =
          isMed ? _courseStartDate.toIsoString() : null;
      final String? effectiveDescription =
          _descriptionController.text.trim().isNotEmpty
              ? _descriptionController.text.trim()
              : null;

      if (widget.existing == null) {
        await repo.createHabit(
          name: name,
          colorToken: areaColor,
          areaId: _areaId,
          habitType: _habitType,
          scheduleType: effectiveSchedule,
          targetPerWeek: effectiveTargetPerWeek,
          weekdaysMask: effectiveSchedule == HabitScheduleType.specificWeekdays
              ? _weekdaysMask
              : null,
          intervalDays: effectiveSchedule == HabitScheduleType.everyNDays
              ? _intervalDays
              : null,
          anchorDate: isMed ? _courseStartDate : null,
          timeOfDay: _timeOfDay,
          targetValue: targetVal,
          stepValue: stepVal,
          unit: unit,
          reminderTime: reminder,
          reminderWeekdaysMask: effectiveReminderMask,
          reminderDate: effectiveReminderDate,
          courseStartDate: effectiveCourseStart,
          courseDurationDays: effectiveDurationDays,
          description: effectiveDescription,
        );
      } else {
        await repo.updateHabit(widget.existing!.id, <String, Object?>{
          'name': name,
          'colorToken': areaColor,
          'areaId': _areaId,
          'habitType': _habitType.value,
          'scheduleType': effectiveSchedule.value,
          'targetPerWeek': effectiveTargetPerWeek,
          'weekdaysMask':
              effectiveSchedule == HabitScheduleType.specificWeekdays
                  ? _weekdaysMask
                  : null,
          'intervalDays': effectiveSchedule == HabitScheduleType.everyNDays
              ? _intervalDays
              : null,
          if (isMed) 'anchorDate': effectiveCourseStart,
          'timeOfDay': _timeOfDay.value,
          'targetValue': targetVal,
          'stepValue': stepVal,
          'unit': unit,
          'reminderTime': reminder,
          'reminderWeekdaysMask': effectiveReminderMask,
          'reminderDate': effectiveReminderDate,
          'courseStartDate': effectiveCourseStart,
          'courseDurationDays': effectiveDurationDays,
          'description': effectiveDescription,
        });
      }

      if (mounted) {
        _closeDialog();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = 'Не удалось сохранить привычку. Попробуйте ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final isEdit = widget.existing != null;
    final screenSize = MediaQuery.sizeOf(context);
    final isMobile = screenSize.width < AppSpacing.desktopBreakpoint;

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
          constraints: BoxConstraints(
            maxWidth: isMobile ? double.infinity : 560,
            maxHeight: isMobile ? screenSize.height * 0.9 : 720,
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
                      child: Text(
                        isEdit ? 'Редактировать привычку' : 'Новая привычка',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (isEdit)
                      Tooltip(
                        message: 'Удалить привычку',
                        child: IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: c.semanticDanger,
                          ),
                          onPressed: () async {
                            final confirmed = await showConfirmDeleteDialog(
                              context,
                              title:
                                  'Удалить привычку «${widget.existing!.name}»?',
                              message:
                                  'Привычка и вся её история отметок будут удалены безвозвратно.',
                            );
                            if (!confirmed || !context.mounted) return;
                            final id = widget.existing!.id;
                            await ref
                                .read(habitRepositoryProvider)
                                .deleteHabit(id);
                            if (ref.read(selectedHabitIdProvider) == id) {
                              ref
                                  .read(selectedHabitIdProvider.notifier)
                                  .select(null);
                            }
                            if (context.mounted) {
                              _closeDialog();
                            }
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        AppInput(
                          controller: _nameController,
                          autofocus: true,
                          labelText: 'Название',
                          hintText: 'Например: Зарядка, Вода, Без сладкого',
                          errorText: _nameError,
                          onChanged: (_) {
                            if (_nameError != null) {
                              setState(() => _nameError = null);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        AppInput(
                          controller: _descriptionController,
                          labelText: 'Описание',
                          hintText: _habitType == HabitType.medication
                              ? 'Например: до еды, во время еды, 1 таблетка'
                              : 'Короткая заметка или контекст',
                        ),
                        const SizedBox(height: 14),
                        Text('Тип привычки', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        BalancedCardGrid(
                          columns: isMobile ? 2 : 4,
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final t in HabitType.values)
                              AppChoiceChip(
                                label: t.label,
                                selected: _habitType == t,
                                centered: true,
                                activeBorderColor: c.accentPrimary,
                                onTap: () => setState(() => _habitType = t),
                              ),
                          ],
                        ),
                        if (_habitType == HabitType.quantitative) ...<Widget>[
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: AppInput(
                                  controller: _targetValueController,
                                  labelText: 'Цель дня',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: AppInput(
                                  controller: _stepValueController,
                                  labelText: 'Шаг (+tap)',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: AppInput(
                                  controller: _unitController,
                                  labelText: 'Ед. изм.',
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_habitType == HabitType.anti) ...<Widget>[
                          const SizedBox(height: 14),
                          Text(
                            'Лимит в неделю (сколько раз можно)',
                            style: AppTypography.meta(c),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              _ChoiceChip(
                                label: 'Нельзя (0)',
                                selected: _antiAllowedPerWeek == 0,
                                onTap: () =>
                                    setState(() => _antiAllowedPerWeek = 0),
                              ),
                              for (var n = 1; n <= 6; n++)
                                _ChoiceChip(
                                  label: '$n / нед',
                                  selected: _antiAllowedPerWeek == n,
                                  onTap: () =>
                                      setState(() => _antiAllowedPerWeek = n),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Случаи (удержание/ПКМ по дню) в пределах лимита не сбрасывают недельную серию.',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.textMuted,
                            ),
                          ),
                        ],
                        if (_habitType == HabitType.medication) ...<Widget>[
                          const SizedBox(height: 14),
                          Text(
                            'Курс приёма лекарства',
                            style: AppTypography.meta(c),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              _ChoiceChip(
                                label:
                                    'Старт: ${_courseStartDate.formatRelativeRussian()}',
                                selected: true,
                                onTap: () async {
                                  final picked =
                                      await TaskViewHelpers.pickLocalDate(
                                    context,
                                    initialDate: _courseStartDate,
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _courseStartDate = picked);
                                  }
                                },
                              ),
                              _ChoiceChip(
                                label: 'Сегодня',
                                selected: _courseStartDate == LocalDate.today(),
                                onTap: () => setState(
                                  () => _courseStartDate = LocalDate.today(),
                                ),
                              ),
                              _ChoiceChip(
                                label: 'Завтра',
                                selected: _courseStartDate ==
                                    LocalDate.today().addDays(1),
                                onTap: () => setState(
                                  () => _courseStartDate =
                                      LocalDate.today().addDays(1),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text('Срок курса', style: AppTypography.meta(c)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              _ChoiceChip(
                                label: 'Без срока',
                                selected: _courseIndefinite,
                                onTap: () =>
                                    setState(() => _courseIndefinite = true),
                              ),
                              for (final d in const <int>[5, 7, 10, 14, 30])
                                _ChoiceChip(
                                  label: '$d дн.',
                                  selected: !_courseIndefinite &&
                                      _courseDurationController.text.trim() ==
                                          '$d',
                                  onTap: () => setState(() {
                                    _courseIndefinite = false;
                                    _courseDurationController.text = '$d';
                                  }),
                                ),
                            ],
                          ),
                          if (!_courseIndefinite) ...<Widget>[
                            const SizedBox(height: 8),
                            AppInput(
                              controller: _courseDurationController,
                              labelText: 'Длительность (дней)',
                              hintText: 'Например: 7',
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Builder(
                            builder: (_) {
                              final parsed = int.tryParse(
                                _courseDurationController.text.trim(),
                              );
                              final days = (parsed != null && parsed >= 1)
                                  ? parsed.clamp(1, 3650)
                                  : 7;
                              final endDate =
                                  _courseStartDate.addDays(days - 1);
                              return _courseIndefinite
                                  ? const SizedBox.shrink()
                                  : Text(
                                      'Курс: ${_courseStartDate.formatShortRussian()} – ${endDate.formatShortRussian()} ($days дн.). После окончания автоматически перейдёт в архив.',
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 11,
                                        color: c.textMuted,
                                      ),
                                    );
                            },
                          ),
                        ],
                        if (_habitType != HabitType.anti) ...<Widget>[
                          const SizedBox(height: 14),
                          Text('Расписание', style: AppTypography.meta(c)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final s in HabitScheduleType.values)
                                _ChoiceChip(
                                  label: s.label,
                                  selected: _scheduleType == s,
                                  onTap: () =>
                                      setState(() => _scheduleType = s),
                                ),
                            ],
                          ),
                          if (_scheduleType ==
                              HabitScheduleType.timesPerWeek) ...<Widget>[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              children: <Widget>[
                                for (var n = 1; n <= 6; n++)
                                  _ChoiceChip(
                                    label: '$n / нед',
                                    selected: _targetPerWeek == n,
                                    onTap: () =>
                                        setState(() => _targetPerWeek = n),
                                  ),
                              ],
                            ),
                          ],
                          if (_scheduleType ==
                              HabitScheduleType.specificWeekdays) ...<Widget>[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              children: <Widget>[
                                for (var d = 0; d < 7; d++)
                                  _ChoiceChip(
                                    label: LocalDate.shortWeekdayNames[d],
                                    selected: (_weekdaysMask & (1 << d)) != 0,
                                    onTap: () {
                                      setState(() {
                                        final next = _weekdaysMask ^ (1 << d);
                                        if (next != 0) _weekdaysMask = next;
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ],
                          if (_scheduleType ==
                              HabitScheduleType.everyNDays) ...<Widget>[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              children: <Widget>[
                                for (final n in <int>[2, 3, 4, 5, 7])
                                  _ChoiceChip(
                                    label: 'Раз в $n дн.',
                                    selected: _intervalDays == n,
                                    onTap: () =>
                                        setState(() => _intervalDays = n),
                                  ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: 14),
                        Text('Время суток', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        BalancedCardGrid(
                          columns: isMobile ? 2 : 4,
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final tod in HabitTimeOfDay.values)
                              AppChoiceChip(
                                label: tod.label,
                                selected: _timeOfDay == tod,
                                centered: true,
                                activeBorderColor: c.accentPrimary,
                                onTap: () => setState(() => _timeOfDay = tod),
                              ),
                          ],
                        ),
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
                                    tooltip: 'Выбрать сферу',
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
                                    onSelected: (id) =>
                                        setState(() => _areaId = id),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        if (_habitType == HabitType.medication) ...<Widget>[
                          Text(
                            'Количество приёмов в день',
                            style: AppTypography.meta(c),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (var n = 1; n <= 6; n++)
                                _ChoiceChip(
                                  label: '$n',
                                  selected: _medicationDoseCount == n,
                                  onTap: () => setState(() {
                                    _medicationDoseCount = n;
                                    if (_medicationTimes.length > n) {
                                      _medicationTimes =
                                          _medicationTimes.take(n).toList();
                                    }
                                  }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          _habitType == HabitType.medication
                              ? 'Напоминания по времени (необязательно)'
                              : 'Напоминание',
                          style: AppTypography.meta(c),
                        ),
                        const SizedBox(height: 6),
                        if (_habitType == HabitType.medication) ...<Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              for (final timeStr in _medicationTimes)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(
                                    () => _medicationTimes.remove(timeStr),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.selectedSurface,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusControl,
                                      ),
                                      border:
                                          Border.all(color: c.accentPrimary),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          timeStr,
                                          style: AppTypography.tabular(
                                            AppTypography.meta(c).copyWith(
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.close_rounded,
                                          size: 13,
                                          color: c.textMuted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              _ChoiceChip(
                                label: '+ Добавить время',
                                selected: false,
                                onTap: () async {
                                  final picked =
                                      await TaskViewHelpers.pickTimeString(
                                    context,
                                    initialTime: _medicationTimes.isEmpty
                                        ? '08:00'
                                        : '14:00',
                                  );
                                  if (picked != null && mounted) {
                                    setState(() {
                                      _medicationTimes =
                                          HabitEngine.parseReminderTimes(
                                        <String>[..._medicationTimes, picked]
                                            .join(','),
                                      );
                                      if (_medicationTimes.length >
                                          _medicationDoseCount) {
                                        _medicationDoseCount =
                                            _medicationTimes.length.clamp(1, 8);
                                      }
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final preset in const <String>[
                                '08:00',
                                '14:00',
                                '21:00',
                              ])
                                _ChoiceChip(
                                  label: preset,
                                  selected: _medicationTimes.contains(preset),
                                  onTap: () => setState(() {
                                    final next = List<String>.from(
                                      _medicationTimes,
                                    );
                                    if (next.contains(preset)) {
                                      next.remove(preset);
                                    } else {
                                      next.add(preset);
                                    }
                                    _medicationTimes =
                                        HabitEngine.parseReminderTimes(
                                      next.join(','),
                                    );
                                    if (_medicationTimes.length >
                                        _medicationDoseCount) {
                                      _medicationDoseCount =
                                          _medicationTimes.length.clamp(1, 8);
                                    }
                                  }),
                                ),
                            ],
                          ),
                          if (_medicationDoseCount > 1) ...<Widget>[
                            const SizedBox(height: 6),
                            Text(
                              _medicationTimes.length >= _medicationDoseCount
                                  ? 'Приёмов в день: $_medicationDoseCount — каждый можно отметить отдельно.'
                                  : 'Приёмов в день: $_medicationDoseCount (${_medicationDoseCount - _medicationTimes.length} без времени) — каждый можно отметить отдельно.',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 11,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ] else ...<Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              _ChoiceChip(
                                label: _reminderTime ?? 'Выбрать время...',
                                selected: _reminderTime != null,
                                onTap: () async {
                                  final picked =
                                      await TaskViewHelpers.pickTimeString(
                                    context,
                                    initialTime: _reminderTime ?? '20:00',
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _reminderTime = picked);
                                  }
                                },
                              ),
                              for (final preset in const <String>[
                                '08:00',
                                '13:00',
                                '20:00',
                              ])
                                _ChoiceChip(
                                  label: preset,
                                  selected: _reminderTime == preset,
                                  onTap: () => setState(
                                    () => _reminderTime =
                                        _reminderTime == preset ? null : preset,
                                  ),
                                ),
                              if (_reminderTime != null)
                                _ChoiceChip(
                                  label: 'Выкл',
                                  selected: false,
                                  onTap: () =>
                                      setState(() => _reminderTime = null),
                                ),
                            ],
                          ),
                          if (_reminderTime != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                                for (final cad in _HabitReminderCadence.values)
                                  _ChoiceChip(
                                    label: cad.label,
                                    selected: _reminderCadence == cad,
                                    onTap: () => setState(() {
                                      _reminderCadence = cad;
                                      if (cad ==
                                              _HabitReminderCadence
                                                  .specificDate &&
                                          _reminderDate == null) {
                                        _reminderDate = LocalDate.today();
                                      }
                                    }),
                                  ),
                              ],
                            ),
                            if (_reminderCadence ==
                                _HabitReminderCadence.weekdays) ...<Widget>[
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  for (var d = 0; d < 7; d++) ...<Widget>[
                                    if (d > 0) const SizedBox(width: 4),
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(() {
                                            final next = _reminderWeekdaysMask ^
                                                (1 << d);
                                            if (next != 0) {
                                              _reminderWeekdaysMask = next;
                                            }
                                          });
                                        },
                                        child: Container(
                                          height: 32,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: (_reminderWeekdaysMask &
                                                        (1 << d)) !=
                                                    0
                                                ? c.selectedSurface
                                                : c.controlSurface,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: (_reminderWeekdaysMask &
                                                          (1 << d)) !=
                                                      0
                                                  ? c.accentPrimary
                                                  : c.borderSubtle,
                                            ),
                                          ),
                                          child: Text(
                                            LocalDate.shortWeekdayNames[d],
                                            style:
                                                AppTypography.meta(c).copyWith(
                                              fontSize: 11.5,
                                              color: (_reminderWeekdaysMask &
                                                          (1 << d)) !=
                                                      0
                                                  ? c.textPrimary
                                                  : c.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                            if (_reminderCadence ==
                                _HabitReminderCadence.specificDate) ...<Widget>[
                              const SizedBox(height: 8),
                              _ChoiceChip(
                                label:
                                    'Дата: ${(_reminderDate ?? LocalDate.today()).formatFullRussian()}',
                                selected: true,
                                onTap: () async {
                                  final picked =
                                      await TaskViewHelpers.pickLocalDate(
                                    context,
                                    initialDate:
                                        _reminderDate ?? LocalDate.today(),
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _reminderDate = picked);
                                  }
                                },
                              ),
                            ],
                          ],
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
                const SizedBox(height: 18),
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
                      label: isEdit ? 'Сохранить' : 'Создать',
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

class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceChip({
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
