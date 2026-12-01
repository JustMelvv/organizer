import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/parser/russian_quick_capture_parser.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../platform/platform_info.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../widgets/task_row.dart';
import 'task_view_shared.dart';

enum _CalendarSpan { month, week }

/// Monday-first Calendar view (Month / Week) with deadline markers,
/// desktop drag-and-drop scheduling, and an unscheduled tasks panel ("Без даты").
class TaskCalendarView extends ConsumerStatefulWidget {
  final List<Task> tasks;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final Map<String, List<Subtask>> subtasksByTask;
  final Map<String, List<Tag>> tagsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final String? selectedTaskId;
  final bool isDesktop;
  final ValueChanged<String> onOpenTask;

  const TaskCalendarView({
    super.key,
    required this.tasks,
    required this.areaById,
    required this.projectById,
    required this.subtasksByTask,
    required this.tagsByTask,
    required this.today,
    required this.autoUrgentDays,
    required this.selectedTaskId,
    required this.isDesktop,
    required this.onOpenTask,
  });

  @override
  ConsumerState<TaskCalendarView> createState() => _TaskCalendarViewState();
}

class _TaskCalendarViewState extends ConsumerState<TaskCalendarView> {
  late _CalendarSpan _span;
  late LocalDate _anchorDate;
  late LocalDate _selectedDate;
  late bool _showUnscheduledPanel;
  bool _mobileUnscheduledExpanded = false;
  double _swipeDragDx = 0.0;
  int _lastStepDirection = 0;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(uiPrefsProvider);
    _span = prefs.calendarSpan == 'week'
        ? _CalendarSpan.week
        : _CalendarSpan.month;
    _showUnscheduledPanel = prefs.calendarShowUnscheduled;
    _anchorDate = widget.today;
    _selectedDate = widget.today;
  }

  Future<void> _showCalendarDayCreateDialog(LocalDate date) async {
    final titleController = TextEditingController();
    bool isEvent = false;
    bool isImportant = false;
    bool isUrgent = false;
    String? scheduledTime;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final c = ctx.colors;
          Future<void> submit() async {
            final raw = titleController.text.trim();
            if (raw.isEmpty || saving) return;
            setModalState(() => saving = true);
            final parsed =
                RussianQuickCaptureParser.parse(raw, relativeTo: date);
            final effectiveTitle =
                parsed.cleanTitle.isEmpty ? raw : parsed.cleanTitle;
            final effectiveEvent = isEvent || parsed.isEvent;
            final effectiveTime = scheduledTime ?? parsed.scheduledTime;
            await ref.read(taskRepositoryProvider).createTask(
                  title: effectiveTitle,
                  deadline: effectiveEvent ? null : date,
                  scheduledDate: effectiveEvent ? date : parsed.scheduledDate,
                  scheduledTime: effectiveTime,
                  isEvent: effectiveEvent,
                  isImportant: isImportant || parsed.isImportant,
                  isUrgent: isUrgent || parsed.isUrgent,
                );
            if (ctx.mounted) {
              Navigator.of(ctx).pop();
            }
          }

          return Dialog(
            backgroundColor: c.bgSurface2,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              side: BorderSide(color: c.borderStrong, width: 1),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            date.formatFullRussian(),
                            style: AppTypography.sectionTitle(c).copyWith(
                              color: c.textPrimary,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: c.textMuted,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              ViewTogglePill(
                                label: 'Задача (дедлайн)',
                                selected: !isEvent,
                                compact: true,
                                onTap: () =>
                                    setModalState(() => isEvent = false),
                              ),
                              const SizedBox(width: 6),
                              ViewTogglePill(
                                label: 'Событие',
                                selected: isEvent,
                                compact: true,
                                onTap: () =>
                                    setModalState(() => isEvent = true),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AppInput(
                            controller: titleController,
                            autofocus: true,
                            hintText: isEvent
                                ? 'Название события (напр. Созвон в 15)...'
                                : 'Название задачи (дедлайн на этот день)...',
                            onSubmitted: (_) => submit(),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              ViewTogglePill(
                                label: scheduledTime ?? 'Время...',
                                selected: scheduledTime != null,
                                compact: true,
                                onTap: () async {
                                  final picked =
                                      await TaskViewHelpers.pickTimeString(
                                    ctx,
                                    initialTime: scheduledTime,
                                  );
                                  if (picked != null) {
                                    setModalState(() => scheduledTime = picked);
                                  }
                                },
                              ),
                              for (final preset in const <String>[
                                '09:00',
                                '12:00',
                                '15:00',
                                '18:00',
                              ])
                                ViewTogglePill(
                                  label: preset,
                                  selected: scheduledTime == preset,
                                  compact: true,
                                  onTap: () => setModalState(
                                    () => scheduledTime =
                                        scheduledTime == preset ? null : preset,
                                  ),
                                ),
                              if (scheduledTime != null)
                                ViewTogglePill(
                                  label: 'Сброс',
                                  selected: false,
                                  compact: true,
                                  onTap: () =>
                                      setModalState(() => scheduledTime = null),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              ViewTogglePill(
                                label: 'Важно',
                                selected: isImportant,
                                compact: true,
                                onTap: () => setModalState(
                                  () => isImportant = !isImportant,
                                ),
                              ),
                              const SizedBox(width: 6),
                              ViewTogglePill(
                                label: 'Срочно',
                                selected: isUrgent,
                                compact: true,
                                onTap: () =>
                                    setModalState(() => isUrgent = !isUrgent),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(color: c.borderSubtle, height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        AppButton(
                          label: 'Отмена',
                          variant: AppButtonVariant.ghost,
                          size: AppButtonSize.sm,
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          label: saving
                              ? 'Сохранение...'
                              : (isEvent
                                  ? 'Создать событие'
                                  : 'Создать задачу'),
                          variant: AppButtonVariant.primary,
                          size: AppButtonSize.sm,
                          onPressed: submit,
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
    );
    titleController.dispose();
  }

  void _stepPeriod(int delta) {
    if (delta == 0) return;
    if (PlatformInfo.isMobile) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _lastStepDirection = delta > 0 ? 1 : -1;
      if (_span == _CalendarSpan.month) {
        _anchorDate = LocalDate(_anchorDate.year, _anchorDate.month, 1)
            .addMonths(delta);
        if (_anchorDate.year == widget.today.year &&
            _anchorDate.month == widget.today.month) {
          _selectedDate = widget.today;
        } else {
          _selectedDate = LocalDate(_anchorDate.year, _anchorDate.month, 1);
        }
      } else {
        _anchorDate = _anchorDate.addWeeks(delta);
        _selectedDate = _selectedDate.addWeeks(delta);
      }
    });
  }

  void _handleHorizontalDragStart(DragStartDetails _) {
    if (_swipeDragDx != 0.0) {
      setState(() => _swipeDragDx = 0.0);
    }
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _swipeDragDx = (_swipeDragDx + details.delta.dx).clamp(-140.0, 140.0);
    });
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final dx = _swipeDragDx;
    setState(() => _swipeDragDx = 0.0);
    if (dx <= -48.0 || velocity <= -260.0) {
      _stepPeriod(1);
    } else if (dx >= 48.0 || velocity >= 260.0) {
      _stepPeriod(-1);
    }
  }

  void _handleHorizontalDragCancel() {
    if (_swipeDragDx != 0.0) {
      setState(() => _swipeDragDx = 0.0);
    }
  }

  Widget _wrapSwipeSurface({
    required Widget child,
    required List<LocalDate> visibleDates,
    bool expand = false,
  }) {
    final periodId = _span == _CalendarSpan.month
        ? 'm-${_anchorDate.year}-${_anchorDate.month}'
        : 'w-${visibleDates.first.year}-${visibleDates.first.month}-${visibleDates.first.day}';
    final periodKey = ValueKey<String>(periodId);

    return GestureDetector(
      key: const ValueKey<String>('calendar_swipe_surface'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _handleHorizontalDragStart,
      onHorizontalDragUpdate: _handleHorizontalDragUpdate,
      onHorizontalDragEnd: _handleHorizontalDragEnd,
      onHorizontalDragCancel: _handleHorizontalDragCancel,
      child: ClipRect(
        child: Transform.translate(
          offset: Offset((_swipeDragDx * 0.25).clamp(-36.0, 36.0), 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 210),
            switchInCurve: AppSpacing.animCurve,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) {
              return Stack(
                fit: expand ? StackFit.expand : StackFit.loose,
                alignment: Alignment.topCenter,
                children: <Widget>[
                  ...previousChildren,
                  ?currentChild,
                ],
              );
            },
            transitionBuilder: (child, animation) {
              final dir = _lastStepDirection;
              final fade = FadeTransition(opacity: animation, child: child);
              if (dir == 0) return fade;
              final isIncoming = child.key == periodKey;
              final offsetTween = isIncoming
                  ? Tween<Offset>(
                      begin: Offset(0.14 * dir, 0),
                      end: Offset.zero,
                    )
                  : Tween<Offset>(
                      begin: Offset(-0.14 * dir, 0),
                      end: Offset.zero,
                    );
              return SlideTransition(
                position: offsetTween.animate(animation),
                child: fade,
              );
            },
            child: KeyedSubtree(
              key: periodKey,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  List<LocalDate> _visibleDates() {
    if (_span == _CalendarSpan.week) {
      return _anchorDate.weekDays;
    }
    final firstOfMonth = _anchorDate.startOfMonth;
    final gridStart = firstOfMonth.startOfWeek;
    final lastOfMonth = _anchorDate.endOfMonth;
    final gridEnd = lastOfMonth.endOfWeek;
    final totalDays = gridEnd.differenceInDays(gridStart) + 1;
    return List<LocalDate>.generate(totalDays, gridStart.addDays, growable: false);
  }

  Future<void> _scheduleTask(Task task, LocalDate? date) {
    return ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      'scheduledDate': date?.toIsoString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(tasksDateResetTickProvider, (prev, next) {
      if (prev != next && mounted) {
        setState(() {
          _lastStepDirection = 0;
          _anchorDate = widget.today;
          _selectedDate = widget.today;
        });
      }
    });
    final c = context.colors;
    final dates = _visibleDates();
    final scheduledByDate = <LocalDate, List<Task>>{};
    final deadlinesByDate = <LocalDate, List<Task>>{};
    final unscheduledTasks = <Task>[];

    for (final t in widget.tasks) {
      final sched = LocalDate.tryParse(t.scheduledDate);
      final dead = LocalDate.tryParse(t.deadline);
      if (sched != null) {
        scheduledByDate.putIfAbsent(sched, () => <Task>[]).add(t);
      } else if (dead == null && !TaskStatus.fromValue(t.status).isClosed) {
        unscheduledTasks.add(t);
      }
      if (dead != null) {
        deadlinesByDate.putIfAbsent(dead, () => <Task>[]).add(t);
      }
    }

    final headerLabel = _span == _CalendarSpan.month
        ? _anchorDate.formatMonthYearRussian()
        : '${dates.first.formatShortRussian()} – ${dates.last.formatShortRussian()}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.isDesktop ? 28 : 14,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: c.bgCanvas,
            border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _CompactSegmentedTabs(
                selectedIndex: _span == _CalendarSpan.month ? 0 : 1,
                labels: const <String>['Месяц', 'Неделя'],
                height: widget.isDesktop ? 26.0 : 34.0,
                onSelected: (idx) {
                  final nextSpan =
                      idx == 0 ? _CalendarSpan.month : _CalendarSpan.week;
                  setState(() {
                    _lastStepDirection = 0;
                    _span = nextSpan;
                  });
                  ref.read(uiPrefsProvider.notifier).setCalendarPrefs(
                        span: idx == 0 ? 'month' : 'week',
                      );
                },
              ),
              _CompactDateStepper(
                height: widget.isDesktop ? 26.0 : 34.0,
                onPrev: () => _stepPeriod(-1),
                onToday: () => setState(() {
                  _lastStepDirection = 0;
                  _anchorDate = widget.today;
                  _selectedDate = widget.today;
                }),
                onNext: () => _stepPeriod(1),
              ),
              Text(
                headerLabel,
                style: AppTypography.sectionTitle(c).copyWith(
                  fontSize: widget.isDesktop ? 12.5 : 13.5,
                  color: c.textPrimary,
                ),
              ),
              if (widget.isDesktop)
                Tooltip(
                  message: _showUnscheduledPanel
                      ? 'Скрыть панель «Без даты» (${unscheduledTasks.length})'
                      : 'Показать панель «Без даты» (${unscheduledTasks.length})',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      final next = !_showUnscheduledPanel;
                      setState(() => _showUnscheduledPanel = next);
                      ref
                          .read(uiPrefsProvider.notifier)
                          .setCalendarPrefs(showUnscheduled: next);
                    },
                    child: Container(
                      width: 28,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            _showUnscheduledPanel ? c.bgSurface3 : c.bgSurface1,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _showUnscheduledPanel
                              ? c.borderStrong
                              : c.borderSubtle,
                        ),
                      ),
                      child: Icon(
                        Icons.inbox_outlined,
                        size: 14,
                        color: _showUnscheduledPanel
                            ? c.accentPrimary
                            : c.textMuted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: widget.isDesktop
              ? Row(
                  children: <Widget>[
                    Expanded(
                      child: _buildDesktopGrid(
                        c: c,
                        dates: dates,
                        scheduledByDate: scheduledByDate,
                        deadlinesByDate: deadlinesByDate,
                      ),
                    ),
                    if (_showUnscheduledPanel)
                      _UnscheduledDesktopSidebar(
                        tasks: unscheduledTasks,
                        projectById: widget.projectById,
                        areaById: widget.areaById,
                        onOpenTask: widget.onOpenTask,
                        onClearDateAccept: (t) => _scheduleTask(t, null),
                      ),
                  ],
                )
              : _buildMobileCalendar(
                  c: c,
                  dates: dates,
                  scheduledByDate: scheduledByDate,
                  deadlinesByDate: deadlinesByDate,
                  unscheduledTasks: unscheduledTasks,
                ),
        ),
      ],
    );
  }

  Widget _buildDesktopGrid({
    required AppColors c,
    required List<LocalDate> dates,
    required Map<LocalDate, List<Task>> scheduledByDate,
    required Map<LocalDate, List<Task>> deadlinesByDate,
  }) {
    final weeksCount = dates.length ~/ 7;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: _wrapSwipeSurface(
        visibleDates: dates,
        expand: true,
        child: Column(
          children: <Widget>[
            _WeekdayHeaderRow(),
            const SizedBox(height: 6),
            Expanded(
              child: Column(
                children: <Widget>[
                  for (var w = 0; w < weeksCount; w++)
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (var d = 0; d < 7; d++)
                            Expanded(
                              child: _DesktopDayCell(
                                date: dates[w * 7 + d],
                                today: widget.today,
                                inFocusedMonth:
                                    _span == _CalendarSpan.week ||
                                        dates[w * 7 + d].month ==
                                            _anchorDate.month,
                                selected: dates[w * 7 + d] == _selectedDate,
                                scheduledTasks:
                                    scheduledByDate[dates[w * 7 + d]] ??
                                        const <Task>[],
                                deadlineTasks:
                                    deadlinesByDate[dates[w * 7 + d]] ??
                                        const <Task>[],
                                projectById: widget.projectById,
                                onSelectDay: () {
                                  final clicked = dates[w * 7 + d];
                                  setState(() => _selectedDate = clicked);
                                  _showCalendarDayCreateDialog(clicked);
                                },
                                onOpenTask: widget.onOpenTask,
                                onDropTask: (t) =>
                                    _scheduleTask(t, dates[w * 7 + d]),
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
  }

  Widget _buildMobileCalendar({
    required AppColors c,
    required List<LocalDate> dates,
    required Map<LocalDate, List<Task>> scheduledByDate,
    required Map<LocalDate, List<Task>> deadlinesByDate,
    required List<Task> unscheduledTasks,
  }) {
    final dayScheduled = scheduledByDate[_selectedDate] ?? const <Task>[];
    final dayDeadlines = (deadlinesByDate[_selectedDate] ?? const <Task>[])
        .where((t) => LocalDate.tryParse(t.scheduledDate) != _selectedDate)
        .toList();
    final weeksCount = dates.length ~/ 7;
    final repo = ref.read(taskRepositoryProvider);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        _wrapSwipeSurface(
          visibleDates: dates,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _WeekdayHeaderRow(),
              const SizedBox(height: 6),
              for (var w = 0; w < weeksCount; w++)
                Row(
                  children: <Widget>[
                    for (var d = 0; d < 7; d++)
                      Expanded(
                        child: _MobileDayTile(
                          date: dates[w * 7 + d],
                          today: widget.today,
                          selected: dates[w * 7 + d] == _selectedDate,
                          inMonth: _span == _CalendarSpan.week ||
                              dates[w * 7 + d].month == _anchorDate.month,
                          scheduledCount:
                              (scheduledByDate[dates[w * 7 + d]] ??
                                      const <Task>[])
                                  .length,
                          deadlineCount:
                              (deadlinesByDate[dates[w * 7 + d]] ??
                                      const <Task>[])
                                  .length,
                          onTap: () {
                            final clicked = dates[w * 7 + d];
                            if (_selectedDate == clicked) {
                              _showCalendarDayCreateDialog(clicked);
                            } else {
                              setState(() => _selectedDate = clicked);
                            }
                          },
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _selectedDate.formatFullRussian(),
                style: AppTypography.sectionTitle(c).copyWith(
                  color: c.textPrimary,
                ),
              ),
            ),
            Text(
              dayDeadlines.isNotEmpty
                  ? 'План: ${dayScheduled.length} · Дедлайн: ${dayDeadlines.length}'
                  : 'План: ${dayScheduled.length}',
              style: AppTypography.meta(c),
            ),
            const SizedBox(width: 8),
            AppButton(
              label: '+ Добавить',
              size: AppButtonSize.sm,
              onPressed: () => _showCalendarDayCreateDialog(_selectedDate),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (dayScheduled.isEmpty && dayDeadlines.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'На выбранный день нет запланированных задач и дедлайнов.',
              style: AppTypography.meta(c),
            ),
          ),
        for (final t in dayScheduled) ...<Widget>[
          _buildMobileTaskRow(t, repo),
          const SizedBox(height: 4),
        ],
        if (dayDeadlines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'ДЕДЛАЙНЫ В ЭТОТ ДЕНЬ',
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              color: c.semanticDanger,
            ),
          ),
          const SizedBox(height: 6),
          for (final t in dayDeadlines) ...<Widget>[
            _buildMobileTaskRow(t, repo),
            const SizedBox(height: 4),
          ],
        ],
        if (unscheduledTasks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(
              () => _mobileUnscheduledExpanded = !_mobileUnscheduledExpanded,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  _mobileUnscheduledExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 16,
                  color: c.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  'БЕЗ ДАТЫ (${unscheduledTasks.length})',
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11,
                    color: c.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (_mobileUnscheduledExpanded) ...<Widget>[
            const SizedBox(height: 8),
            for (final t in unscheduledTasks)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: c.bgSurface1,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(color: c.borderSubtle, width: 1),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => widget.onOpenTask(t.id),
                        child: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: 'На ${_selectedDate.formatShortRussian()}',
                      size: AppButtonSize.sm,
                      onPressed: () => _scheduleTask(t, _selectedDate),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _buildMobileTaskRow(Task t, dynamic repo) {
    final c = context.colors;
    final subs = widget.subtasksByTask[t.id] ?? const <Subtask>[];
    return Column(
      children: <Widget>[
        TaskRow(
          task: t,
          project: t.projectId != null ? widget.projectById[t.projectId] : null,
          area: t.areaId != null ? widget.areaById[t.areaId] : null,
          tags: widget.tagsByTask[t.id] ?? const <Tag>[],
          subtaskDone: subs.where((s) => s.isDone).length,
          subtaskTotal: subs.length,
          autoUrgentDays: widget.autoUrgentDays,
          today: widget.today,
          onToggleComplete: () =>
              repo.toggleTaskCompletion(t, today: widget.today),
          onTap: () => widget.onOpenTask(t.id),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 34, bottom: 4),
          child: Row(
            children: <Widget>[
              Text(
                'Перенести:',
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11,
                  color: c.textMuted,
                ),
              ),
              const SizedBox(width: 6),
              ViewTogglePill(
                label: 'Сегодня',
                selected: false,
                onTap: () => _scheduleTask(t, widget.today),
              ),
              const SizedBox(width: 4),
              ViewTogglePill(
                label: 'Завтра',
                selected: false,
                onTap: () => _scheduleTask(t, widget.today.addDays(1)),
              ),
              const SizedBox(width: 4),
              ViewTogglePill(
                label: 'Дата...',
                selected: false,
                onTap: () async {
                  final picked = await TaskViewHelpers.pickLocalDate(
                    context,
                    initialDate: LocalDate.tryParse(t.scheduledDate) ??
                        _selectedDate,
                  );
                  if (picked != null) {
                    await _scheduleTask(t, picked);
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeekdayHeaderRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: <Widget>[
        for (final wd in LocalDate.shortWeekdayNames)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                wd,
                textAlign: TextAlign.center,
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            ),
          ),
      ],
    );
  }
}

class _DesktopDayCell extends StatelessWidget {
  final LocalDate date;
  final LocalDate today;
  final bool inFocusedMonth;
  final bool selected;
  final List<Task> scheduledTasks;
  final List<Task> deadlineTasks;
  final Map<String, Project> projectById;
  final VoidCallback onSelectDay;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<Task> onDropTask;

  const _DesktopDayCell({
    required this.date,
    required this.today,
    required this.inFocusedMonth,
    required this.selected,
    required this.scheduledTasks,
    required this.deadlineTasks,
    required this.projectById,
    required this.onSelectDay,
    required this.onOpenTask,
    required this.onDropTask,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isToday = date == today;
    final separateDeadlines = deadlineTasks
        .where((t) => LocalDate.tryParse(t.scheduledDate) != date)
        .toList();

    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onDropTask(details.data),
      builder: (context, candidateData, rejectedData) {
        final targeted = candidateData.isNotEmpty;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onSelectDay,
          child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: targeted
                  ? c.accentPrimary.withValues(alpha: 0.12)
                  : (inFocusedMonth ? c.bgSurface2 : c.bgSurface1),
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              border: Border.all(
                color: targeted
                    ? c.accentPrimary
                    : (isToday
                        ? c.accentPrimary.withValues(alpha: 0.75)
                        : (selected ? c.borderStrong : c.borderSubtle)),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${date.day}',
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 11.5,
                        color: isToday
                            ? c.accentPrimary
                            : (inFocusedMonth ? c.textPrimary : c.textMuted),
                      ),
                    ),
                    const Spacer(),
                    if (deadlineTasks.isNotEmpty)
                      Tooltip(
                        message:
                            'Дедлайн (${deadlineTasks.length}): ${deadlineTasks.map((e) => e.title).join(', ')}',
                        child: Icon(
                          Icons.flag_rounded,
                          size: 11,
                          color: c.semanticDanger,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: <Widget>[
                      for (final t in scheduledTasks)
                        _CalendarTaskChip(
                          task: t,
                          project: t.projectId != null
                              ? projectById[t.projectId]
                              : null,
                          isDeadlineOnly: false,
                          hasDeadlineToday:
                              LocalDate.tryParse(t.deadline) == date,
                          onTap: () => onOpenTask(t.id),
                        ),
                      for (final t in separateDeadlines)
                        _CalendarTaskChip(
                          task: t,
                          project: t.projectId != null
                              ? projectById[t.projectId]
                              : null,
                          isDeadlineOnly: true,
                          hasDeadlineToday: true,
                          onTap: () => onOpenTask(t.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CalendarTaskChip extends StatelessWidget {
  final Task task;
  final Project? project;
  final bool isDeadlineOnly;
  final bool hasDeadlineToday;
  final VoidCallback onTap;

  const _CalendarTaskChip({
    required this.task,
    required this.project,
    required this.isDeadlineOnly,
    required this.hasDeadlineToday,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closed = !task.isEvent && TaskStatus.fromValue(task.status).isClosed;
    final timePrefix =
        task.scheduledTime != null && task.scheduledTime!.isNotEmpty
            ? '${task.scheduledTime} '
            : '';

    final Color bgColor;
    final Color borderColor;
    if (task.isEvent) {
      bgColor = c.accentPrimary.withValues(alpha: 0.14);
      borderColor = c.accentPrimary.withValues(alpha: 0.55);
    } else if (isDeadlineOnly) {
      bgColor = c.semanticDanger.withValues(alpha: 0.10);
      borderColor = c.semanticDanger.withValues(alpha: 0.45);
    } else {
      bgColor = c.bgSurface3;
      borderColor = c.borderSubtle;
    }

    final chip = GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: borderColor,
            width: 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            if (task.isEvent)
              Icon(Icons.event_rounded, size: 10, color: c.accentPrimary)
            else if (isDeadlineOnly)
              Icon(Icons.flag_rounded, size: 10, color: c.semanticDanger)
            else
              ColorDot(token: project?.colorToken ?? 'slate', size: 5),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                isDeadlineOnly && !task.isEvent
                    ? 'до: $timePrefix${task.title}'
                    : '$timePrefix${task.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11,
                  color: closed ? c.textMuted : c.textPrimary,
                  decoration: closed ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (hasDeadlineToday && !isDeadlineOnly && !task.isEvent)
              Icon(Icons.flag_rounded, size: 10, color: c.semanticDanger),
          ],
        ),
      ),
    );

    if (isDeadlineOnly) return chip;
    return TaskDraggableWrapper(
      task: task,
      feedbackWidth: 180,
      child: chip,
    );
  }
}

class _UnscheduledDesktopSidebar extends StatelessWidget {
  final List<Task> tasks;
  final Map<String, Project> projectById;
  final Map<String, Area> areaById;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<Task> onClearDateAccept;

  const _UnscheduledDesktopSidebar({
    required this.tasks,
    required this.projectById,
    required this.areaById,
    required this.onOpenTask,
    required this.onClearDateAccept,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onClearDateAccept(details.data),
      builder: (context, candidateData, rejectedData) {
        final targeted = candidateData.isNotEmpty;
        return Container(
          width: 244,
          decoration: BoxDecoration(
            color: c.bgSurface1,
            border: Border(
              left: BorderSide(
                color: targeted ? c.accentPrimary : c.borderSubtle,
                width: 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Row(
                  children: <Widget>[
                    Text(
                      'Без даты',
                      style: AppTypography.sectionTitle(c).copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${tasks.length}',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    ),
                  ],
                ),
              ),
              Divider(color: c.borderSubtle, height: 1),
              Expanded(
                child: tasks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Перетащите задачу сюда, чтобы снять дату, или на день сетки — чтобы запланировать.',
                            textAlign: TextAlign.center,
                            style: AppTypography.meta(c),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(10),
                        itemCount: tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (ctx, index) {
                          final t = tasks[index];
                          final proj = t.projectId != null
                              ? projectById[t.projectId]
                              : null;
                          final area =
                              t.areaId != null ? areaById[t.areaId] : null;
                          return TaskDraggableWrapper(
                            task: t,
                            feedbackWidth: 210,
                            child: GestureDetector(
                              onTap: () => onOpenTask(t.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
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
                                    ColorDot(
                                      token:
                                          proj?.colorToken ?? area?.colorToken,
                                      size: 6,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        t.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodyDesktop(c)
                                            .copyWith(fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileDayTile extends StatelessWidget {
  final LocalDate date;
  final LocalDate today;
  final bool selected;
  final bool inMonth;
  final int scheduledCount;
  final int deadlineCount;
  final VoidCallback onTap;

  const _MobileDayTile({
    required this.date,
    required this.today,
    required this.selected,
    required this.inMonth,
    required this.scheduledCount,
    required this.deadlineCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isToday = date == today;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: selected ? c.bgSurface3 : c.bgSurface2,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: selected
                ? c.accentPrimary
                : (isToday ? c.borderStrong : c.borderSubtle),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              '${date.day}',
              style: AppTypography.meta(c).copyWith(
                color: isToday
                    ? c.accentPrimary
                    : (inMonth ? c.textPrimary : c.textMuted),
              ),
            ),
            if (scheduledCount > 0 || deadlineCount > 0) ...<Widget>[
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (scheduledCount > 0)
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: c.accentPrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (scheduledCount > 0 && deadlineCount > 0)
                    const SizedBox(width: 3),
                  if (deadlineCount > 0)
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: c.semanticDanger,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompactSegmentedTabs extends StatelessWidget {
  final int selectedIndex;
  final List<String> labels;
  final double height;
  final ValueChanged<int> onSelected;

  const _CompactSegmentedTabs({
    required this.selectedIndex,
    required this.labels,
    this.height = 26.0,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.bgSurface1,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(i),
              child: Container(
                height: height - 6,
                padding: EdgeInsets.symmetric(horizontal: height > 30 ? 10 : 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == selectedIndex ? c.bgSurface3 : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  softWrap: false,
                  style: AppTypography.meta(c).copyWith(
                    fontSize: height > 30 ? 12 : 11.5,
                    color: i == selectedIndex ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompactDateStepper extends StatelessWidget {
  final double height;
  final VoidCallback onPrev;
  final VoidCallback onToday;
  final VoidCallback onNext;

  const _CompactDateStepper({
    this.height = 26.0,
    required this.onPrev,
    required this.onToday,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final innerHeight = height - 2;
    final horizontalPad = height > 30 ? 9.0 : 7.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPrev,
            child: Container(
              height: innerHeight,
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              alignment: Alignment.center,
              child: Icon(
                Icons.chevron_left_rounded,
                size: height > 30 ? 17 : 15,
                color: c.textSecondary,
              ),
            ),
          ),
          Container(
            width: 1,
            height: innerHeight * 0.58,
            color: c.borderSubtle,
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToday,
            child: Container(
              height: innerHeight,
              padding: EdgeInsets.symmetric(horizontal: height > 30 ? 10 : 8),
              alignment: Alignment.center,
              child: Text(
                'Сегодня',
                style: AppTypography.meta(c).copyWith(
                  fontSize: height > 30 ? 12 : 11.5,
                  color: c.textPrimary,
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: innerHeight * 0.58,
            color: c.borderSubtle,
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onNext,
            child: Container(
              height: innerHeight,
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              alignment: Alignment.center,
              child: Icon(
                Icons.chevron_right_rounded,
                size: height > 30 ? 17 : 15,
                color: c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
