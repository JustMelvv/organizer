import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../views/task_view_shared.dart';
import 'project_area_dialogs.dart';

/// Opens a full modal dialog for creating a task or event with all fields.
/// Returns the created task's ID if saved, or `null` if cancelled.
Future<String?> showTaskEditorDialog(
  BuildContext context, {
  LocalDate? initialScheduledDate,
  LocalDate? initialDeadline,
  String? initialScheduledTime,
  String? initialAreaId,
  String? initialProjectId,
  String? initialSectionId,
  TaskStatus initialStatus = TaskStatus.todo,
  bool initialIsEvent = false,
}) {
  return showDialog<String?>(
    context: context,
    builder: (ctx) => TaskEditorDialog(
      initialScheduledDate: initialScheduledDate,
      initialDeadline: initialDeadline,
      initialScheduledTime: initialScheduledTime,
      initialAreaId: initialAreaId,
      initialProjectId: initialProjectId,
      initialSectionId: initialSectionId,
      initialStatus: initialStatus,
      initialIsEvent: initialIsEvent,
    ),
  );
}

enum _RecurrencePreset {
  none('Без повтора'),
  daily('Каждый день'),
  weekdays('По будням'),
  weekly('Каждую неделю'),
  monthly('Каждый месяц');

  final String label;
  const _RecurrencePreset(this.label);

  RecurrenceRule? toRule(LocalDate anchorDate) => switch (this) {
        _RecurrencePreset.none => null,
        _RecurrencePreset.daily => const RecurrenceRule(
            mode: RecurrenceMode.calendar,
            unit: RecurrenceUnit.daily,
            interval: 1,
          ),
        _RecurrencePreset.weekdays => const RecurrenceRule(
            mode: RecurrenceMode.calendar,
            unit: RecurrenceUnit.weekly,
            interval: 1,
            weekdays: <int>[1, 2, 3, 4, 5],
          ),
        _RecurrencePreset.weekly => RecurrenceRule(
            mode: RecurrenceMode.calendar,
            unit: RecurrenceUnit.weekly,
            interval: 1,
            weekdays: <int>[anchorDate.weekday],
          ),
        _RecurrencePreset.monthly => RecurrenceRule(
            mode: RecurrenceMode.calendar,
            unit: RecurrenceUnit.monthly,
            interval: 1,
            dayOfMonth: anchorDate.day,
          ),
      };
}

class TaskEditorDialog extends ConsumerStatefulWidget {
  final LocalDate? initialScheduledDate;
  final LocalDate? initialDeadline;
  final String? initialScheduledTime;
  final String? initialAreaId;
  final String? initialProjectId;
  final String? initialSectionId;
  final TaskStatus initialStatus;
  final bool initialIsEvent;

  const TaskEditorDialog({
    super.key,
    this.initialScheduledDate,
    this.initialDeadline,
    this.initialScheduledTime,
    this.initialAreaId,
    this.initialProjectId,
    this.initialSectionId,
    this.initialStatus = TaskStatus.todo,
    this.initialIsEvent = false,
  });

  @override
  ConsumerState<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends ConsumerState<TaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  late bool _isEvent;
  late TaskStatus _status;
  LocalDate? _scheduledDate;
  String? _scheduledTime;
  LocalDate? _deadline;
  bool _isImportant = false;
  bool _isUrgent = false;
  String? _areaId;
  String? _projectId;
  String? _sectionId;
  final Set<String> _selectedTagIds = <String>{};
  _RecurrencePreset _recurrence = _RecurrencePreset.none;
  String? _titleError;
  String? _submitError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _notesController = TextEditingController();
    _isEvent = widget.initialIsEvent;
    _status = widget.initialStatus;
    _scheduledDate = widget.initialScheduledDate;
    _scheduledTime = widget.initialScheduledTime;
    _deadline = widget.initialIsEvent ? null : widget.initialDeadline;
    _areaId = widget.initialAreaId;
    _projectId = widget.initialProjectId;
    _sectionId = widget.initialSectionId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _titleController.text.trim().isNotEmpty ||
      _notesController.text.trim().isNotEmpty ||
      _selectedTagIds.isNotEmpty ||
      _scheduledDate != widget.initialScheduledDate ||
      _deadline != null ||
      _scheduledTime != null;

  Future<void> _confirmDiscard() async {
    if (_saving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await showConfirmDeleteDialog(
      context,
      title: 'Закрыть без сохранения?',
      message: 'Введённые данные задачи будут потеряны.',
      confirmLabel: 'Закрыть',
    );
    if (discard && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (_saving) return;
    if (title.isEmpty) {
      setState(() => _titleError = 'Введите название задачи');
      return;
    }
    setState(() {
      _titleError = null;
      _submitError = null;
      _saving = true;
    });

    try {
      final repo = ref.read(taskRepositoryProvider);
      final anchor = _scheduledDate ?? _deadline ?? LocalDate.today();
      final desc = _notesController.text.trim();
      final id = await repo.createTask(
        title: title,
        descriptionMd: desc.isEmpty ? null : desc,
        areaId: _areaId,
        projectId: _projectId,
        sectionId: _sectionId,
        status: _isEvent ? TaskStatus.todo : _status,
        isImportant: _isImportant,
        isUrgent: _isUrgent,
        isEvent: _isEvent,
        scheduledDate: _scheduledDate,
        scheduledTime: _scheduledDate != null ? _scheduledTime : null,
        deadline: _isEvent ? null : _deadline,
        recurrence: _recurrence.toRule(anchor),
      );
      for (final tagId in _selectedTagIds) {
        await repo.setTaskTag(taskId: id, tagId: tagId, attached: true);
      }

      if (mounted) Navigator.of(context).pop(id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = 'Не удалось создать задачу. Попробуйте ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = LocalDate.today();
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;

    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final allSections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];

    final projectSections = _projectId == null
        ? const <Section>[]
        : allSections.where((s) => s.projectId == _projectId).toList();

    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};

    return PopScope(
      canPop: !_hasUnsavedChanges || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmDiscard();
        }
      },
      child: Dialog(
      insetPadding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 540,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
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
                      _isEvent ? 'Новое событие' : 'Новая задача',
                      style: AppTypography.screenTitle(c).copyWith(
                        fontSize: 17,
                      ),
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Закрыть',
                    onPressed: _confirmDiscard,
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
                        controller: _titleController,
                        autofocus: true,
                        errorText: _titleError,
                        hintText: _isEvent
                            ? 'Название события...'
                            : 'Название задачи...',
                        onChanged: (_) {
                          if (_titleError != null) {
                            setState(() => _titleError = null);
                          }
                        },
                        onSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          _TaskDialogPill(
                            label: 'Задача',
                            selected: !_isEvent,
                            onTap: () => setState(() => _isEvent = false),
                          ),
                          const SizedBox(width: 6),
                          _TaskDialogPill(
                            label: 'Событие',
                            selected: _isEvent,
                            onTap: () => setState(() {
                              _isEvent = true;
                              _deadline = null;
                            }),
                          ),
                        ],
                      ),
                      if (!_isEvent) ...<Widget>[
                        const SizedBox(height: 12),
                        Text('Статус', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final st in const <TaskStatus>[
                              TaskStatus.todo,
                              TaskStatus.inProgress,
                              TaskStatus.done,
                            ])
                              _TaskDialogPill(
                                label: st.label,
                                selected: _status == st,
                                onTap: () => setState(() => _status = st),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text('Дата и время', style: AppTypography.meta(c)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _TaskDialogPill(
                            label: 'Сегодня',
                            selected: _scheduledDate == today,
                            onTap: () => setState(
                              () => _scheduledDate =
                                  _scheduledDate == today ? null : today,
                            ),
                          ),
                          _TaskDialogPill(
                            label: 'Завтра',
                            selected: _scheduledDate == today.addDays(1),
                            onTap: () {
                              final tmr = today.addDays(1);
                              setState(
                                () => _scheduledDate =
                                    _scheduledDate == tmr ? null : tmr,
                              );
                            },
                          ),
                          _TaskDialogPill(
                            label: _scheduledDate != null &&
                                    _scheduledDate != today &&
                                    _scheduledDate != today.addDays(1)
                                ? _scheduledDate!.formatShortRussian()
                                : 'Выбрать дату...',
                            selected: _scheduledDate != null &&
                                _scheduledDate != today &&
                                _scheduledDate != today.addDays(1),
                            onTap: () async {
                              final picked =
                                  await TaskViewHelpers.pickLocalDate(
                                context,
                                initialDate: _scheduledDate ?? today,
                              );
                              if (picked != null && mounted) {
                                setState(() => _scheduledDate = picked);
                              }
                            },
                          ),
                          if (_scheduledDate != null)
                            _TaskDialogPill(
                              label: _scheduledTime ?? 'Время...',
                              selected: _scheduledTime != null,
                              onTap: () async {
                                final picked =
                                    await TaskViewHelpers.pickTimeString(
                                  context,
                                  initialTime: _scheduledTime ?? '10:00',
                                );
                                if (picked != null && mounted) {
                                  setState(() => _scheduledTime = picked);
                                }
                              },
                            ),
                          if (_scheduledTime != null)
                            _TaskDialogPill(
                              label: 'Без времени',
                              selected: false,
                              onTap: () =>
                                  setState(() => _scheduledTime = null),
                            ),
                        ],
                      ),
                      if (!_isEvent) ...<Widget>[
                        const SizedBox(height: 14),
                        Text('Дедлайн', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            _TaskDialogPill(
                              label: 'Сегодня',
                              icon: Icons.flag_rounded,
                              accentColor: c.semanticDanger,
                              selected: _deadline == today,
                              onTap: () => setState(
                                () => _deadline =
                                    _deadline == today ? null : today,
                              ),
                            ),
                            _TaskDialogPill(
                              label: 'Завтра',
                              icon: Icons.flag_rounded,
                              accentColor: c.semanticDanger,
                              selected: _deadline == today.addDays(1),
                              onTap: () {
                                final tmr = today.addDays(1);
                                setState(
                                  () => _deadline =
                                      _deadline == tmr ? null : tmr,
                                );
                              },
                            ),
                            _TaskDialogPill(
                              label: _deadline != null &&
                                      _deadline != today &&
                                      _deadline != today.addDays(1)
                                  ? _deadline!.formatShortRussian()
                                  : 'Выбрать дату...',
                              icon: Icons.flag_rounded,
                              accentColor: c.semanticDanger,
                              selected: _deadline != null &&
                                  _deadline != today &&
                                  _deadline != today.addDays(1),
                              onTap: () async {
                                final picked =
                                    await TaskViewHelpers.pickLocalDate(
                                  context,
                                  initialDate:
                                      _deadline ?? _scheduledDate ?? today,
                                );
                                if (picked != null && mounted) {
                                  setState(() => _deadline = picked);
                                }
                              },
                            ),
                            if (_deadline != null)
                              _TaskDialogPill(
                                label: 'Сброс',
                                selected: false,
                                onTap: () => setState(() => _deadline = null),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text('Приоритет', style: AppTypography.meta(c)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _TaskDialogPill(
                            label: 'Важно',
                            icon: Icons.flag_rounded,
                            accentColor: c.semanticImportant,
                            selected: _isImportant,
                            onTap: () =>
                                setState(() => _isImportant = !_isImportant),
                          ),
                          _TaskDialogPill(
                            label: 'Срочно',
                            icon: Icons.bolt_rounded,
                            accentColor: c.semanticDanger,
                            selected: _isUrgent,
                            onTap: () => setState(() => _isUrgent = !_isUrgent),
                          ),
                        ],
                      ),
                      if (areas.isNotEmpty || projects.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        Text('Организация', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            if (areas.isNotEmpty)
                              AppFilterMenuButton<String?>(
                                label: _areaId == null
                                    ? 'Без сферы'
                                    : (areaById[_areaId]?.name ?? 'Сфера'),
                                dotColor: _areaId != null
                                    ? c.dotColor(areaById[_areaId]?.colorToken)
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
                                onSelected: (id) =>
                                    setState(() => _areaId = id),
                              ),
                            if (projects.isNotEmpty)
                              AppFilterMenuButton<String?>(
                                label: _projectId == null
                                    ? 'Без проекта'
                                    : (projectById[_projectId]?.name ??
                                        'Проект'),
                                dotColor: _projectId != null
                                    ? c.dotColor(
                                        projectById[_projectId]?.colorToken,
                                      )
                                    : null,
                                active: _projectId != null,
                                tooltip: 'Проект',
                                items: <({
                                  String? value,
                                  String label,
                                  Color? dotColor,
                                  bool selected
                                })>[
                                  (
                                    value: null,
                                    label: 'Без проекта',
                                    dotColor: null,
                                    selected: _projectId == null,
                                  ),
                                  for (final p in projects)
                                    (
                                      value: p.id,
                                      label: p.name,
                                      dotColor: c.dotColor(p.colorToken),
                                      selected: _projectId == p.id,
                                    ),
                                ],
                                onSelected: (id) => setState(() {
                                  _projectId = id;
                                  _sectionId = null;
                                  if (id != null) {
                                    final prArea = projectById[id]?.areaId;
                                    if (prArea != null) _areaId = prArea;
                                  }
                                }),
                              ),
                            if (projectSections.isNotEmpty)
                              AppFilterMenuButton<String?>(
                                label: _sectionId == null
                                    ? 'Без секции'
                                    : (projectSections
                                            .where((s) => s.id == _sectionId)
                                            .firstOrNull
                                            ?.name ??
                                        'Секция'),
                                active: _sectionId != null,
                                tooltip: 'Секция',
                                items: <({
                                  String? value,
                                  String label,
                                  Color? dotColor,
                                  bool selected
                                })>[
                                  (
                                    value: null,
                                    label: 'Без секции',
                                    dotColor: null,
                                    selected: _sectionId == null,
                                  ),
                                  for (final s in projectSections)
                                    (
                                      value: s.id,
                                      label: s.name,
                                      dotColor: null,
                                      selected: _sectionId == s.id,
                                    ),
                                ],
                                onSelected: (id) =>
                                    setState(() => _sectionId = id),
                              ),
                          ],
                        ),
                      ],
                      if (tags.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        Text('Теги', style: AppTypography.meta(c)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final tag in tags)
                              _TaskDialogPill(
                                label: '#${tag.name}',
                                accentColor: c.dotTextColor(tag.colorToken),
                                selected: _selectedTagIds.contains(tag.id),
                                onTap: () => setState(() {
                                  if (_selectedTagIds.contains(tag.id)) {
                                    _selectedTagIds.remove(tag.id);
                                  } else {
                                    _selectedTagIds.add(tag.id);
                                  }
                                }),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text('Повтор', style: AppTypography.meta(c)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final preset in _RecurrencePreset.values)
                            _TaskDialogPill(
                              label: preset.label,
                              selected: _recurrence == preset,
                              onTap: () =>
                                  setState(() => _recurrence = preset),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Описание', style: AppTypography.meta(c)),
                      const SizedBox(height: 6),
                      AppInput(
                        controller: _notesController,
                        maxLines: 4,
                        hintText: 'Заметки, ссылки, детали...',
                      ),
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
                    label: 'Создать',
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

class _TaskDialogPill extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final Color? accentColor;
  final VoidCallback onTap;

  const _TaskDialogPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = accentColor ?? c.accentPrimary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c.selectedSurface : c.controlSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: selected ? tint : c.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 13, color: selected ? tint : c.textSecondary),
              const SizedBox(width: 5),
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
