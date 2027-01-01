import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/state/ui_prefs_provider.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../platform/platform_info.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../widgets/task_editor_dialog.dart';
import '../widgets/task_row.dart';
import 'task_view_shared.dart';

enum _CalendarSpan { month, week, day }

/// Monday-first Calendar view (`Месяц` / `Неделя` / `День`) showing active
/// tasks only, with Month grid, Week dot strip + day list, and full-width Day timeline.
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
  final bool showCompleted;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<String>? onOpenTaskFullScreen;
  final void Function(LocalDate date)? onQuickCreateForDate;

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
    this.showCompleted = false,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
    this.onQuickCreateForDate,
  });

  @override
  ConsumerState<TaskCalendarView> createState() => _TaskCalendarViewState();
}

class _TaskCalendarViewState extends ConsumerState<TaskCalendarView>
    with WidgetsBindingObserver {
  late _CalendarSpan _span;
  late LocalDate _anchorDate;
  late LocalDate _selectedDate;
  late bool _showUnscheduledPanel;
  bool _mobileUnscheduledExpanded = false;
  double _dayZoom = 1.0;
  double _swipeDragDx = 0.0;
  int _lastStepDirection = 0;
  Timer? _boundaryRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final prefs = ref.read(uiPrefsProvider);
    _span = switch (prefs.calendarSpan) {
      'week' => _CalendarSpan.week,
      'day' => _CalendarSpan.day,
      _ => _CalendarSpan.month,
    };
    _showUnscheduledPanel = prefs.calendarShowUnscheduled;
    _anchorDate = widget.today;
    _selectedDate = widget.today;
    _scheduleBoundaryRefresh();
  }

  @override
  void dispose() {
    _boundaryRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      _scheduleBoundaryRefresh();
    }
  }

  void _scheduleBoundaryRefresh() {
    _boundaryRefreshTimer?.cancel();
    final now = DateTime.now();
    // Refresh at next minute boundary so intraday overdue and now-line stay accurate.
    final secondsToNextMinute = 60 - now.second;
    _boundaryRefreshTimer = Timer(
      Duration(seconds: secondsToNextMinute.clamp(1, 60)),
      () {
        if (!mounted) return;
        setState(() {});
        _scheduleBoundaryRefresh();
      },
    );
  }

  Future<void> _openCreateTaskForDate(LocalDate date) async {
    final quickCreate = widget.onQuickCreateForDate;
    if (quickCreate != null) {
      quickCreate(date);
      return;
    }
    await showTaskEditorDialog(context, initialScheduledDate: date);
  }

  void _stepPeriod(int delta) {
    if (delta == 0) return;
    if (PlatformInfo.isMobile) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _lastStepDirection = delta > 0 ? 1 : -1;
      switch (_span) {
        case _CalendarSpan.month:
          _anchorDate = LocalDate(
            _anchorDate.year,
            _anchorDate.month,
            1,
          ).addMonths(delta);
          if (_anchorDate.year == widget.today.year &&
              _anchorDate.month == widget.today.month) {
            _selectedDate = widget.today;
          } else {
            _selectedDate = LocalDate(_anchorDate.year, _anchorDate.month, 1);
          }
        case _CalendarSpan.week:
          _anchorDate = _anchorDate.addWeeks(delta);
          _selectedDate = _selectedDate.addWeeks(delta);
        case _CalendarSpan.day:
          _anchorDate = _anchorDate.addDays(delta);
          _selectedDate = _anchorDate;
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
    final periodId = switch (_span) {
      _CalendarSpan.month => 'm-${_anchorDate.year}-${_anchorDate.month}',
      _CalendarSpan.week =>
        'w-${visibleDates.first.year}-${visibleDates.first.month}-${visibleDates.first.day}',
      _CalendarSpan.day =>
        'd-${_anchorDate.year}-${_anchorDate.month}-${_anchorDate.day}',
    };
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
            duration: AppSpacing.anim(
              context,
              const Duration(milliseconds: 210),
            ),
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
            child: KeyedSubtree(key: periodKey, child: child),
          ),
        ),
      ),
    );
  }

  List<LocalDate> _visibleDates() {
    switch (_span) {
      case _CalendarSpan.day:
        return <LocalDate>[_anchorDate];
      case _CalendarSpan.week:
        return _anchorDate.weekDays;
      case _CalendarSpan.month:
        final firstOfMonth = _anchorDate.startOfMonth;
        final gridStart = firstOfMonth.startOfWeek;
        final lastOfMonth = _anchorDate.endOfMonth;
        final gridEnd = lastOfMonth.endOfWeek;
        final totalDays = gridEnd.differenceInDays(gridStart) + 1;
        return List<LocalDate>.generate(
          totalDays,
          gridStart.addDays,
          growable: false,
        );
    }
  }

  Future<void> _scheduleTask(Task task, LocalDate? date) {
    return ref.read(taskRepositoryProvider).patchTask(
      task.id,
      <String, Object?>{'scheduledDate': date?.toIsoString()},
    );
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
    final activeTasks = widget.tasks
        .where(
          (t) =>
              t.deletedAt == null &&
              (widget.showCompleted ||
                  !TaskStatus.fromValue(t.status).isClosed),
        )
        .toList(growable: false);

    final dates = _visibleDates();
    final scheduledByDate = <LocalDate, List<Task>>{};
    final deadlinesByDate = <LocalDate, List<Task>>{};
    final unscheduledTasks = <Task>[];

    for (final t in activeTasks) {
      final sched = LocalDate.tryParse(t.scheduledDate);
      final dead = LocalDate.tryParse(t.deadline);
      if (sched != null) {
        scheduledByDate.putIfAbsent(sched, () => <Task>[]).add(t);
      } else if (dead == null) {
        unscheduledTasks.add(t);
      }
      if (dead != null) {
        deadlinesByDate.putIfAbsent(dead, () => <Task>[]).add(t);
      }
    }

    final headerLabel = switch (_span) {
      _CalendarSpan.month => _anchorDate.formatMonthYearRussian(),
      _CalendarSpan.week =>
        '${dates.first.formatShortRussian()} – ${dates.last.formatShortRussian()}',
      _CalendarSpan.day => _anchorDate.formatFullRussian(),
    };

    final isOffToday = switch (_span) {
      _CalendarSpan.day => _anchorDate != widget.today,
      _CalendarSpan.week =>
        !dates.contains(widget.today) || _selectedDate != widget.today,
      _CalendarSpan.month =>
        _anchorDate.year != widget.today.year ||
            _anchorDate.month != widget.today.month ||
            _selectedDate != widget.today,
    };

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
                selectedIndex: _span.index,
                labels: const <String>['Месяц', 'Неделя', 'День'],
                height: widget.isDesktop ? 26.0 : 34.0,
                onSelected: (idx) {
                  final nextSpan = _CalendarSpan.values[idx];
                  setState(() {
                    _lastStepDirection = 0;
                    _span = nextSpan;
                    if (nextSpan == _CalendarSpan.day ||
                        nextSpan == _CalendarSpan.week) {
                      _anchorDate = _selectedDate;
                    }
                  });
                  ref
                      .read(uiPrefsProvider.notifier)
                      .setCalendarPrefs(
                        span: switch (nextSpan) {
                          _CalendarSpan.month => 'month',
                          _CalendarSpan.week => 'week',
                          _CalendarSpan.day => 'day',
                        },
                      );
                },
              ),
              _CompactDateStepper(
                height: widget.isDesktop ? 26.0 : 34.0,
                showTodayButton: isOffToday,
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
              if (_span == _CalendarSpan.day) ...<Widget>[
                AppIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Новая задача на ${_anchorDate.formatDayMonthRussian()}',
                  size: widget.isDesktop ? 28.0 : AppSpacing.touchTargetMobile,
                  iconSize: widget.isDesktop ? 16.0 : 20.0,
                  onPressed: () => _openCreateTaskForDate(_anchorDate),
                ),
                _DayZoomControls(
                  zoom: _dayZoom,
                  height: widget.isDesktop ? 26.0 : 34.0,
                  onZoomOut: _dayZoom > 1.0
                      ? () => setState(
                          () => _dayZoom = (_dayZoom - 0.25).clamp(1.0, 3.0),
                        )
                      : null,
                  onReset: () => setState(() => _dayZoom = 1.0),
                  onZoomIn: _dayZoom < 3.0
                      ? () => setState(
                          () => _dayZoom = (_dayZoom + 0.25).clamp(1.0, 3.0),
                        )
                      : null,
                ),
              ] else if (widget.isDesktop)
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
                        color: _showUnscheduledPanel
                            ? (c.isLight ? c.activeFill : c.bgSurface3)
                            : (c.isLight ? c.bgCanvas : c.bgSurface1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _showUnscheduledPanel
                              ? (c.isLight
                                    ? c.accentPrimary.withValues(alpha: 0.38)
                                    : c.borderStrong)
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
          child: switch (_span) {
            _CalendarSpan.day => _buildDayTimelineView(
              c: c,
              activeTasks: activeTasks,
            ),
            _CalendarSpan.week =>
              widget.isDesktop
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: _buildWeekStripAndList(
                            c: c,
                            weekDays: dates,
                            scheduledByDate: scheduledByDate,
                            deadlinesByDate: deadlinesByDate,
                            unscheduledTasks: const <Task>[],
                          ),
                        ),
                        if (_showUnscheduledPanel)
                          _UnscheduledDesktopSidebar(
                            tasks: unscheduledTasks,
                            projectById: widget.projectById,
                            areaById: widget.areaById,
                            onOpenTask: widget.onOpenTask,
                            onOpenTaskFullScreen: widget.onOpenTaskFullScreen,
                            onClearDateAccept: (t) => _scheduleTask(t, null),
                          ),
                      ],
                    )
                  : _buildWeekStripAndList(
                      c: c,
                      weekDays: dates,
                      scheduledByDate: scheduledByDate,
                      deadlinesByDate: deadlinesByDate,
                      unscheduledTasks: unscheduledTasks,
                    ),
            _CalendarSpan.month =>
              widget.isDesktop
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: _buildDesktopMonthGrid(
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
                            onOpenTaskFullScreen: widget.onOpenTaskFullScreen,
                            onClearDateAccept: (t) => _scheduleTask(t, null),
                          ),
                      ],
                    )
                  : _buildMobileMonthCalendar(
                      c: c,
                      dates: dates,
                      scheduledByDate: scheduledByDate,
                      deadlinesByDate: deadlinesByDate,
                      unscheduledTasks: unscheduledTasks,
                    ),
          },
        ),
      ],
    );
  }

  /// Day-by-day clean full-width timeline with urgency separated from bar geometry,
  /// spanning-range deadline boundary logic, keyboard focus, and tabular ticks.
  Widget _buildDayTimelineView({
    required AppColors c,
    required List<Task> activeTasks,
  }) {
    final day = _anchorDate;
    final now = DateTime.now();
    final items = <_DayTimelineItem>[];

    for (final t in activeTasks) {
      final sched = LocalDate.tryParse(t.scheduledDate);
      final dead = LocalDate.tryParse(t.deadline);
      final isClosed = !t.isEvent && TaskStatus.fromValue(t.status).isClosed;
      final isSpanningRange =
          !t.isEvent && sched != null && dead != null && sched < dead;

      bool matchesDay = false;
      if (sched == day || dead == day) {
        matchesDay = true;
      } else if (isSpanningRange) {
        matchesDay = sched <= day && day <= dead;
      } else if (sched == null && dead != null && widget.today <= dead) {
        matchesDay = widget.today <= day && day <= dead;
      }
      if (!matchesDay) continue;

      final bool isDeadlineStyle;
      if (t.isEvent || sched == day) {
        isDeadlineStyle = false;
      } else {
        isDeadlineStyle = true;
      }

      // Compute urgency against ACTUAL local today (widget.today) + now,
      // independent of which day is currently displayed on the timeline.
      var isUrgentBar = false;
      String? urgencyReason;
      if (!t.isEvent && !isClosed) {
        final effectiveUrgent = TaskUrgencyHelper.isEffectiveUrgent(
          t,
          widget.today,
          thresholdDays: widget.autoUrgentDays,
        );
        if (isSpanningRange) {
          // Spanning task exception: plan is the start of the bar, deadline is due boundary.
          // Do not reuse start-day time as an end time.
          if (dead < widget.today) {
            isUrgentBar = true;
            urgencyReason = 'Просрочено';
          } else if (dead == widget.today && effectiveUrgent) {
            isUrgentBar = true;
            urgencyReason = 'Срок сегодня';
          } else if (effectiveUrgent) {
            isUrgentBar = true;
            final daysLeft = dead.differenceInDays(widget.today);
            urgencyReason =
                (daysLeft > 0 &&
                        daysLeft <= widget.autoUrgentDays &&
                        !t.suppressAutoUrgent)
                    ? _formatDaysUntilDeadline(daysLeft)
                    : 'Срочно';
          }
        } else {
          // Single-date work: use canonical intraday-aware predicate.
          final overdue = TaskViewPredicates.isOverdue(
            t,
            widget.today,
            now: now,
          );
          if (overdue) {
            isUrgentBar = true;
            urgencyReason = 'Просрочено';
          } else if (effectiveUrgent) {
            isUrgentBar = true;
            if (dead != null) {
              final daysLeft = dead.differenceInDays(widget.today);
              if (daysLeft == 0) {
                urgencyReason = 'Срок сегодня';
              } else if (daysLeft > 0 &&
                  daysLeft <= widget.autoUrgentDays &&
                  !t.suppressAutoUrgent) {
                urgencyReason = _formatDaysUntilDeadline(daysLeft);
              } else {
                urgencyReason = 'Срочно';
              }
            } else {
              urgencyReason = 'Срочно';
            }
          }
        }
      }

      // Never reuse start-day time on the deadline day of a spanning range.
      final startMinutes = (sched == day || t.isEvent)
          ? _parseTimeMinutes(t.scheduledTime)
          : null;

      items.add(
        _DayTimelineItem(
          task: t,
          startMinutes: startMinutes,
          isDeadlineStyle: isDeadlineStyle,
          hasDeadlineToday: dead == day && !t.isEvent,
          isUrgentBar: isUrgentBar,
          urgencyReason: urgencyReason,
          isClosed: isClosed,
          isSpanningRange: isSpanningRange,
          scheduledDate: sched,
          deadlineDate: dead,
        ),
      );
    }

    items.sort((a, b) {
      if (a.startMinutes != null && b.startMinutes != null) {
        final tCmp = a.startMinutes!.compareTo(b.startMinutes!);
        if (tCmp != 0) return tCmp;
      } else if (a.startMinutes != null) {
        return -1;
      } else if (b.startMinutes != null) {
        return 1;
      }
      if (a.isDeadlineStyle != b.isDeadlineStyle) {
        return a.isDeadlineStyle ? 1 : -1;
      }
      return a.task.sortOrder.compareTo(b.task.sortOrder);
    });

    final isToday = day == widget.today;
    final nowFraction = isToday
        ? ((now.hour * 60 + now.minute) / 1440.0).clamp(0.0, 1.0)
        : null;
    final nowLabel = isToday
        ? '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}'
        : null;
    final nowBadgeFg = c.semanticDanger.computeLuminance() > 0.25
        ? c.bgCanvas
        : c.bgSurface2;

    final canSwipeDay = _span != _CalendarSpan.day || _dayZoom <= 1.01;
    final dayContent = LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final hPad = AppSpacing.pagePadding(widget.isDesktop);
        final availWidth = math.max(200.0, constraints.maxWidth - hPad * 2);
        final canvasWidth = availWidth * _dayZoom;
        final hourStep = _dayZoom >= 2.0 ? 1 : (widget.isDesktop ? 2 : 4);
        final innerHeight = math.max(120.0, constraints.maxHeight - 24);
        final tickStyle = AppTypography.tabular(
          AppTypography.meta(c).copyWith(fontSize: 10.5, color: c.textMuted),
        );
        final titleStyle = (widget.isDesktop
                ? AppTypography.bodyDesktop(c)
                : AppTypography.bodyMobile(c))
            .copyWith(
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            );
        final timeStyle = AppTypography.tabular(
          AppTypography.meta(c).copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        );

        // Compute non-colliding hour labels
        final visibleTicks = <({int hour, double x})>[];
        var lastTickRight = -100.0;
        for (var h = 0; h < 24; h += hourStep) {
          final label = '${h.toString().padLeft(2, '0')}:00';
          final x = (h / 24.0) * canvasWidth;
          final tp = TextPainter(
            text: TextSpan(text: label, style: tickStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout();
          if (x >= lastTickRight + 8.0) {
            visibleTicks.add((hour: h, x: x));
            lastTickRight = x + tp.width;
          }
        }

        final scrollableTimeline = HorizontalWheelScrollView(
          physics: _dayZoom > 1.01
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: canvasWidth,
            height: innerHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 24h horizontal ruler
                SizedBox(
                  height: 24,
                  width: canvasWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      for (final tick in visibleTicks)
                        Positioned(
                          left: tick.x,
                          top: 2,
                          child: Text(
                            '${tick.hour.toString().padLeft(2, '0')}:00',
                            style: tickStyle,
                          ),
                        ),
                      if (nowFraction != null && nowLabel != null)
                        Positioned(
                          left: (nowFraction * canvasWidth - 18).clamp(
                            0.0,
                            math.max(0.0, canvasWidth - 36),
                          ),
                          top: 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: c.semanticDanger,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              nowLabel,
                              style: AppTypography.tabular(
                                AppTypography.meta(c).copyWith(
                                  fontSize: 10,
                                  color: nowBadgeFg,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(color: c.borderSubtle, height: 1),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      // Background vertical hour grid lines
                      Positioned.fill(
                        child: Stack(
                          children: <Widget>[
                            for (var h = 0; h < 24; h += hourStep)
                              Positioned(
                                left: (h / 24.0) * canvasWidth,
                                top: 0,
                                bottom: 0,
                                child: Container(
                                  width: 1,
                                  color: c.borderSubtle.withValues(alpha: 0.45),
                                ),
                              ),
                            if (nowFraction != null)
                              Positioned(
                                left: nowFraction * canvasWidth,
                                top: 0,
                                bottom: 0,
                                child: Container(
                                  width: 1.5,
                                  color: c.semanticDanger.withValues(
                                    alpha: 0.75,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (items.isEmpty)
                        SizedBox(
                          width: availWidth,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'На этот день нет активных задач',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 10),
                                AppButton(
                                  label: '+ Добавить задачу',
                                  size: AppButtonSize.sm,
                                  variant: AppButtonVariant.secondary,
                                  onPressed: () => _openCreateTaskForDate(day),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (ctx, index) {
                            final item = items[index];
                            final task = item.task;
                            final isTimed = item.startMinutes != null;
                            final double left;
                            final double? fixedWidth;
                            final double maxAvailWidth;

                            if (isTimed) {
                              final rawLeft =
                                  (item.startMinutes! / 1440.0) * canvasWidth;
                              const minTimedW = 86.0;
                              left = rawLeft.clamp(
                                0.0,
                                math.max(0.0, canvasWidth - minTimedW),
                              );
                              final remaining = math.max(
                                minTimedW,
                                canvasWidth - left,
                              );
                              maxAvailWidth = math.min(canvasWidth, remaining);
                              if (task.isEvent) {
                                fixedWidth = null;
                              } else {
                                final preferred = math.max(
                                  (60.0 / 1440.0) * canvasWidth,
                                  widget.isDesktop ? 220.0 : 165.0,
                                );
                                fixedWidth = math.min(maxAvailWidth, preferred);
                              }
                            } else {
                              left = 0.0;
                              maxAvailWidth = canvasWidth;
                              fixedWidth = task.isEvent ? null : canvasWidth;
                            }

                            final timeText = isTimed
                                ? task.scheduledTime
                                : null;
                            final intervalSuffix = item.isSpanningRange &&
                                    item.deadlineDate != null
                                ? 'до ${item.deadlineDate!.formatDayMonthRussian()}'
                                : null;
                            final reasonText = item.isClosed
                                ? (TaskStatus.fromValue(task.status) ==
                                        TaskStatus.cancelled
                                    ? 'Отменено'
                                    : 'Выполнено')
                                : item.urgencyReason;
                            final metaLine = <String>[
                              ?reasonText,
                              if (intervalSuffix != null &&
                                  reasonText != 'Срок сегодня' &&
                                  reasonText != 'Просрочено')
                                intervalSuffix,
                            ].join(' · ');

                            // Measure icon + time + title (+ meta) using text scaler.
                            var stackTitleBelow = false;
                            if (timeText != null && fixedWidth != null) {
                              final textBudget = math.max(
                                40.0,
                                fixedWidth - 24 - 22,
                              );
                              final inlineSample = metaLine.isNotEmpty
                                  ? '$timeText  ${task.title}  · $metaLine'
                                  : '$timeText  ${task.title}';
                              final painter = TextPainter(
                                text: TextSpan(
                                  text: inlineSample,
                                  style: titleStyle,
                                ),
                                textDirection: Directionality.of(ctx),
                                textScaler: textScaler,
                                maxLines: 1,
                              )..layout();
                              if (painter.width > textBudget) {
                                stackTitleBelow = true;
                              }
                            }

                            final barCard = _DayTimelineBar(
                              item: item,
                              isDesktop: widget.isDesktop,
                              timeText: timeText,
                              metaLine: metaLine,
                              stackTitleBelow: stackTitleBelow,
                              titleStyle: titleStyle,
                              timeStyle: timeStyle,
                              onTap: () => widget.onOpenTask(task.id),
                              onDoubleTap: widget.onOpenTaskFullScreen != null
                                  ? () => widget.onOpenTaskFullScreen!(task.id)
                                  : null,
                            );

                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: EdgeInsets.only(left: left),
                                child: fixedWidth != null
                                    ? SizedBox(
                                        width: fixedWidth,
                                        child: barCard,
                                      )
                                    : ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: maxAvailWidth,
                                        ),
                                        child: barCard,
                                      ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 14),
          child: scrollableTimeline,
        );
      },
    );

    if (!canSwipeDay) {
      return dayContent;
    }
    return _wrapSwipeSurface(
      visibleDates: <LocalDate>[day],
      expand: true,
      child: dayContent,
    );
  }

  static String _formatDaysUntilDeadline(int days) {
    final mod100 = days % 100;
    final mod10 = days % 10;
    final word = (mod100 >= 11 && mod100 <= 14)
        ? 'дней'
        : (mod10 == 1
            ? 'день'
            : (mod10 >= 2 && mod10 <= 4 ? 'дня' : 'дней'));
    return 'Срок через $days $word';
  }

  /// Week mode on both PC and Mobile: horizontal 7-day strip with task dots
  /// underneath each day, and a scrollable list of the selected day's tasks.
  Widget _buildWeekStripAndList({
    required AppColors c,
    required List<LocalDate> weekDays,
    required Map<LocalDate, List<Task>> scheduledByDate,
    required Map<LocalDate, List<Task>> deadlinesByDate,
    required List<Task> unscheduledTasks,
  }) {
    final dayScheduled = scheduledByDate[_selectedDate] ?? const <Task>[];
    final dayDeadlines = (deadlinesByDate[_selectedDate] ?? const <Task>[])
        .where((t) => LocalDate.tryParse(t.scheduledDate) != _selectedDate)
        .toList();
    final repo = ref.read(taskRepositoryProvider);

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding(widget.isDesktop),
        vertical: 14,
      ),
      children: <Widget>[
        _wrapSwipeSurface(
          visibleDates: weekDays,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var i = 0; i < weekDays.length; i++)
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final d = weekDays[i];
                      final schedList = scheduledByDate[d] ?? const <Task>[];
                      final deadOnlyList =
                          (deadlinesByDate[d] ?? const <Task>[])
                              .where(
                                (t) => LocalDate.tryParse(t.scheduledDate) != d,
                              )
                              .toList();
                      final dotColors = <Color>[
                        for (final t in schedList)
                          LocalDate.tryParse(t.deadline) == d && !t.isEvent
                              ? c.semanticDanger
                              : c.accentPrimary,
                        for (final _ in deadOnlyList) c.semanticDanger,
                      ];
                      return _WeekStripDayTile(
                        date: d,
                        weekdayLabel: LocalDate.shortWeekdayNames[i],
                        today: widget.today,
                        selected: d == _selectedDate,
                        dotColors: dotColors,
                        onTap: () => setState(() {
                          _selectedDate = d;
                          _anchorDate = d;
                        }),
                      );
                    },
                  ),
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
                style: AppTypography.sectionTitle(c)
                    .copyWith(color: c.textPrimary),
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
              onPressed: () => _openCreateTaskForDate(_selectedDate),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (dayScheduled.isEmpty && dayDeadlines.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'На выбранный день нет запланированных задач и дедлайнов.',
              style: AppTypography.meta(c),
            ),
          ),
        for (final t in dayScheduled) ...<Widget>[
          _buildSelectedDayTaskRow(t, repo),
          const SizedBox(height: 4),
        ],
        if (dayDeadlines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'ДЕДЛАЙНЫ В ЭТОТ ДЕНЬ',
            style: AppTypography.meta(c)
                .copyWith(fontSize: 11, color: c.semanticDanger),
          ),
          const SizedBox(height: 6),
          for (final t in dayDeadlines) ...<Widget>[
            _buildSelectedDayTaskRow(t, repo),
            const SizedBox(height: 4),
          ],
        ],
        if (!widget.isDesktop && unscheduledTasks.isNotEmpty)
          _buildMobileUnscheduledSection(c, unscheduledTasks),
      ],
    );
  }

  Widget _buildDesktopMonthGrid({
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
                                    dates[w * 7 + d].month == _anchorDate.month,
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
                                  _openCreateTaskForDate(clicked);
                                },
                                onOpenTask: widget.onOpenTask,
                                onOpenTaskFullScreen:
                                    widget.onOpenTaskFullScreen,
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

  Widget _buildMobileMonthCalendar({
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
                          inMonth: dates[w * 7 + d].month == _anchorDate.month,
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
                              _openCreateTaskForDate(clicked);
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
                style: AppTypography.sectionTitle(c)
                    .copyWith(color: c.textPrimary),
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
              onPressed: () => _openCreateTaskForDate(_selectedDate),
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
          _buildSelectedDayTaskRow(t, repo),
          const SizedBox(height: 4),
        ],
        if (dayDeadlines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'ДЕДЛАЙНЫ В ЭТОТ ДЕНЬ',
            style: AppTypography.meta(c)
                .copyWith(fontSize: 11, color: c.semanticDanger),
          ),
          const SizedBox(height: 6),
          for (final t in dayDeadlines) ...<Widget>[
            _buildSelectedDayTaskRow(t, repo),
            const SizedBox(height: 4),
          ],
        ],
        if (unscheduledTasks.isNotEmpty)
          _buildMobileUnscheduledSection(c, unscheduledTasks),
      ],
    );
  }

  Widget _buildMobileUnscheduledSection(
    AppColors c,
    List<Task> unscheduledTasks,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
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
                style: AppTypography.meta(c)
                    .copyWith(fontSize: 11, color: c.textMuted),
              ),
            ],
          ),
        ),
        if (_mobileUnscheduledExpanded) ...<Widget>[
          const SizedBox(height: 8),
          for (final t in unscheduledTasks)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.bgSurface1,
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                border: Border.all(color: c.borderSubtle, width: 1),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: InstantDoubleTapDetector(
                      onTap: () => widget.onOpenTask(t.id),
                      onDoubleTap: widget.onOpenTaskFullScreen != null
                          ? () => widget.onOpenTaskFullScreen!(t.id)
                          : null,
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
    );
  }

  Widget _buildSelectedDayTaskRow(Task t, dynamic repo) {
    final c = context.colors;
    final subs = widget.subtasksByTask[t.id] ?? const <Subtask>[];
    final row = TaskRow(
      task: t,
      project: t.projectId != null ? widget.projectById[t.projectId] : null,
      area: t.areaId != null ? widget.areaById[t.areaId] : null,
      tags: widget.tagsByTask[t.id] ?? const <Tag>[],
      subtaskDone: subs.where((s) => s.isDone).length,
      subtaskTotal: subs.length,
      autoUrgentDays: widget.autoUrgentDays,
      today: widget.today,
      onToggleComplete: () => repo.toggleTaskCompletion(t, today: widget.today),
      onTap: () => widget.onOpenTask(t.id),
      onDoubleTap: widget.onOpenTaskFullScreen != null
          ? () => widget.onOpenTaskFullScreen!(t.id)
          : null,
    );
    if (widget.isDesktop) return row;

    return Row(
      children: <Widget>[
        Expanded(child: row),
        AppPopupMenuButton<String>(
          color: c.bgSurface2,
          tooltip: 'Перенести',
          onSelected: (choice) async {
            if (choice == 'today') {
              await _scheduleTask(t, widget.today);
            } else if (choice == 'tomorrow') {
              await _scheduleTask(t, widget.today.addDays(1));
            } else if (choice == 'pick') {
              final picked = await TaskViewHelpers.pickLocalDate(
                context,
                initialDate:
                    LocalDate.tryParse(t.scheduledDate) ?? _selectedDate,
              );
              if (picked != null) {
                await _scheduleTask(t, picked);
              }
            }
          },
          itemBuilder: (_) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'today',
              child: Text('На сегодня', style: AppTypography.bodyDesktop(c)),
            ),
            PopupMenuItem<String>(
              value: 'tomorrow',
              child: Text('На завтра', style: AppTypography.bodyDesktop(c)),
            ),
            PopupMenuItem<String>(
              value: 'pick',
              child: Text('Выбрать дату…', style: AppTypography.bodyDesktop(c)),
            ),
          ],
          child: Semantics(
            button: true,
            label: 'Перенести задачу «${t.title}»',
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.more_horiz_rounded,
                size: 18,
                color: c.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static int? _parseTimeMinutes(String? raw) {
    if (raw == null || raw.isEmpty || !raw.contains(':')) return null;
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }
}

class _DayTimelineItem {
  final Task task;
  final int? startMinutes;
  final bool isDeadlineStyle;
  final bool hasDeadlineToday;
  final bool isUrgentBar;
  final String? urgencyReason;
  final bool isClosed;
  final bool isSpanningRange;
  final LocalDate? scheduledDate;
  final LocalDate? deadlineDate;

  const _DayTimelineItem({
    required this.task,
    required this.startMinutes,
    required this.isDeadlineStyle,
    required this.hasDeadlineToday,
    required this.isUrgentBar,
    this.urgencyReason,
    this.isClosed = false,
    this.isSpanningRange = false,
    this.scheduledDate,
    this.deadlineDate,
  });
}

class _DayTimelineBar extends StatefulWidget {
  final _DayTimelineItem item;
  final bool isDesktop;
  final String? timeText;
  final String metaLine;
  final bool stackTitleBelow;
  final TextStyle titleStyle;
  final TextStyle timeStyle;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;

  const _DayTimelineBar({
    required this.item,
    required this.isDesktop,
    required this.timeText,
    required this.metaLine,
    required this.stackTitleBelow,
    required this.titleStyle,
    required this.timeStyle,
    required this.onTap,
    this.onDoubleTap,
  });

  @override
  State<_DayTimelineBar> createState() => _DayTimelineBarState();
}

class _DayTimelineBarState extends State<_DayTimelineBar> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = widget.item;
    final task = item.task;
    final isEvent = task.isEvent;
    final isClosed = item.isClosed;
    final isUrgent = item.isUrgentBar && !isClosed && !isEvent;

    final Color baseFill;
    final Color baseBorder;
    final Color hoverBorder;
    final IconData iconData;
    final Color iconColor;
    final Color textColor;

    if (isClosed) {
      baseFill = c.bgSurface2;
      baseBorder = c.borderSubtle;
      hoverBorder = c.borderStrong;
      iconData = TaskStatus.fromValue(task.status) == TaskStatus.cancelled
          ? Icons.cancel_rounded
          : Icons.check_circle_rounded;
      iconColor = c.textSecondary;
      textColor = c.textSecondary;
    } else if (isEvent) {
      baseFill = c.accentPrimary.withValues(alpha: 0.12);
      baseBorder = c.accentPrimary.withValues(alpha: 0.45);
      hoverBorder = c.accentPrimary;
      iconData = Icons.event_rounded;
      iconColor = c.accentPrimary;
      textColor = c.textPrimary;
    } else if (isUrgent) {
      baseFill = c.semanticDanger.withValues(alpha: 0.14);
      baseBorder = c.semanticDanger.withValues(alpha: 0.55);
      hoverBorder = c.semanticDanger;
      iconData = Icons.flag_rounded;
      iconColor = c.semanticDanger;
      // Contrast guard: keep primary ink on tinted danger wash.
      textColor = c.textPrimary;
    } else {
      baseFill = c.accentPrimary.withValues(alpha: 0.12);
      baseBorder = c.accentPrimary.withValues(alpha: 0.45);
      hoverBorder = c.accentPrimary;
      iconData = Icons.radio_button_unchecked_rounded;
      iconColor = c.accentPrimary;
      textColor = c.textPrimary;
    }

    final fill = _pressed
        ? Color.alphaBlend(c.pressedFill.withValues(alpha: 0.45), baseFill)
        : baseFill;
    final borderColor = _hovered ? hoverBorder : baseBorder;
    final effectiveTitleStyle = widget.titleStyle.copyWith(color: textColor);
    final effectiveTimeStyle = widget.timeStyle.copyWith(color: textColor);
    final metaStyle = AppTypography.tabular(
      AppTypography.meta(c).copyWith(
        fontSize: 11.5,
        color: isClosed ? c.textMuted : c.textSecondary,
      ),
    );

    final leadingIcon = Icon(iconData, size: 14, color: iconColor);

    final Widget innerContent;
    if (widget.stackTitleBelow && widget.timeText != null) {
      innerContent = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              leadingIcon,
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.timeText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: effectiveTimeStyle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            task.title,
            softWrap: true,
            style: effectiveTitleStyle,
          ),
          if (widget.metaLine.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              widget.metaLine,
              softWrap: true,
              style: metaStyle,
            ),
          ],
        ],
      );
    } else {
      innerContent = Row(
        mainAxisSize: isEvent ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: leadingIcon,
          ),
          const SizedBox(width: 7),
          Flexible(
            fit: isEvent ? FlexFit.loose : FlexFit.tight,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  if (widget.timeText != null) ...<InlineSpan>[
                    TextSpan(
                      text: '${widget.timeText}  ',
                      style: effectiveTimeStyle,
                    ),
                  ],
                  TextSpan(
                    text: task.title,
                    style: effectiveTitleStyle,
                  ),
                  if (widget.metaLine.isNotEmpty)
                    TextSpan(
                      text: ' · ${widget.metaLine}',
                      style: metaStyle,
                    ),
                ],
              ),
              softWrap: true,
            ),
          ),
        ],
      );
    }

    final tooltipParts = <String>[
      task.title,
      if (widget.timeText != null) 'Время: ${widget.timeText}',
      if (item.isSpanningRange &&
          item.scheduledDate != null &&
          item.deadlineDate != null)
        'Период: ${item.scheduledDate!.formatDayMonthRussian()} – ${item.deadlineDate!.formatDayMonthRussian()}'
      else if (item.deadlineDate != null && !isEvent)
        'Срок: ${item.deadlineDate!.formatDayMonthRussian()}',
      if (item.urgencyReason != null && !isClosed) item.urgencyReason!,
      if (isClosed)
        (TaskStatus.fromValue(task.status) == TaskStatus.cancelled
            ? 'Отменено'
            : 'Выполнено'),
      if (isEvent) 'Событие',
    ];
    final tooltipText = tooltipParts.join('\n');
    final semanticsLabel = tooltipParts.join(', ');

    final minHeight = widget.isDesktop
        ? AppSpacing.controlHeightMd
        : AppSpacing.touchTargetMobile;

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Tooltip(
        message: tooltipText,
        waitDuration: const Duration(milliseconds: 300),
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (v) {
            if (_hovered != v) setState(() => _hovered = v);
          },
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
                widget.onTap();
                return null;
              },
            ),
          },
          child: Listener(
            onPointerDown: (_) {
              if (!_pressed) setState(() => _pressed = true);
            },
            onPointerUp: (_) {
              if (_pressed) setState(() => _pressed = false);
            },
            onPointerCancel: (_) {
              if (_pressed) setState(() => _pressed = false);
            },
            child: InstantDoubleTapDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              onDoubleTap: widget.onDoubleTap,
              child: AnimatedContainer(
                duration: AppSpacing.anim(context),
                curve: AppSpacing.animCurve,
                constraints: BoxConstraints(minHeight: minHeight),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(color: borderColor, width: 1),
                ),
                foregroundDecoration: _focused
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                        border: Border.all(
                          color: isUrgent ? c.textPrimary : c.accentPrimary,
                          width: isUrgent ? 2.0 : 1.5,
                        ),
                      )
                    : null,
                child: innerContent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekStripDayTile extends StatelessWidget {
  final LocalDate date;
  final String weekdayLabel;
  final LocalDate today;
  final bool selected;
  final List<Color> dotColors;
  final VoidCallback onTap;

  const _WeekStripDayTile({
    required this.date,
    required this.weekdayLabel,
    required this.today,
    required this.selected,
    required this.dotColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isToday = date == today;
    const maxVisibleDots = 10;
    final visibleDots = dotColors.take(maxVisibleDots).toList();
    final overflowCount = dotColors.length - visibleDots.length;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppSpacing.anim(context),
        curve: AppSpacing.animCurve,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        constraints: const BoxConstraints(minHeight: 68),
        decoration: BoxDecoration(
          color: selected ? c.selectedSurface : c.controlSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: selected
                ? c.accentPrimary
                : (isToday ? c.borderStrong : c.borderSubtle),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              weekdayLabel,
              style: AppTypography.meta(c).copyWith(
                fontSize: 11,
                color: selected ? c.textPrimary : c.textMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${date.day}',
              style: AppTypography.tabular(
                AppTypography.sectionTitle(c).copyWith(
                  fontSize: 14.5,
                  color: isToday
                      ? c.accentPrimary
                      : (selected ? c.textPrimary : c.textSecondary),
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (visibleDots.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 3,
                runSpacing: 3,
                children: <Widget>[
                  for (final col in visibleDots)
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: col,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (overflowCount > 0)
                    Text(
                      '+$overflowCount',
                      style: AppTypography.meta(c)
                          .copyWith(fontSize: 9, color: c.textMuted),
                    ),
                ],
              )
            else
              const SizedBox(height: 5),
          ],
        ),
      ),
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
  final ValueChanged<String>? onOpenTaskFullScreen;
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
    this.onOpenTaskFullScreen,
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
                  ? c.selectedSurface
                  : (inFocusedMonth
                        ? c.cardSurface
                        : (c.isLight ? c.bgSurface2 : c.bgSurface1)),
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
                          onDoubleTap: onOpenTaskFullScreen != null
                              ? () => onOpenTaskFullScreen!(t.id)
                              : null,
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
                          onDoubleTap: onOpenTaskFullScreen != null
                              ? () => onOpenTaskFullScreen!(t.id)
                              : null,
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
  final VoidCallback? onDoubleTap;

  const _CalendarTaskChip({
    required this.task,
    required this.project,
    required this.isDeadlineOnly,
    required this.hasDeadlineToday,
    required this.onTap,
    this.onDoubleTap,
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
    } else {
      bgColor = c.subtleBadgeSurface;
      borderColor = c.borderSubtle;
    }

    final chip = InstantDoubleTapDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          children: <Widget>[
            if (task.isEvent) ...<Widget>[
              Icon(Icons.event_rounded, size: 10, color: c.accentPrimary),
              const SizedBox(width: 5),
            ] else if (isDeadlineOnly) ...<Widget>[
              Icon(Icons.flag_rounded, size: 10, color: c.semanticDanger),
              const SizedBox(width: 5),
            ],
            Expanded(
              child: Text(
                '$timePrefix${task.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11,
                  color: closed ? c.textMuted : c.textPrimary,
                  decoration: closed ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (hasDeadlineToday && !isDeadlineOnly && !task.isEvent) ...<Widget>[
              const SizedBox(width: 4),
              Icon(Icons.flag_rounded, size: 10, color: c.semanticDanger),
            ],
          ],
        ),
      ),
    );

    final deadlineLabel = LocalDate.tryParse(task.deadline)?.formatShortRussian();
    final tooltipLines = <String>[
      '$timePrefix${task.title}',
      if (project != null) project!.name,
      if (deadlineLabel != null) 'Дедлайн: $deadlineLabel',
    ];
    final tooltipChip = Tooltip(
      message: tooltipLines.join('\n'),
      waitDuration: const Duration(milliseconds: 350),
      child: chip,
    );

    if (isDeadlineOnly) return tooltipChip;
    return TaskDraggableWrapper(
      task: task,
      feedbackWidth: 180,
      child: tooltipChip,
    );
  }
}

class _UnscheduledDesktopSidebar extends StatelessWidget {
  final List<Task> tasks;
  final Map<String, Project> projectById;
  final Map<String, Area> areaById;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<String>? onOpenTaskFullScreen;
  final ValueChanged<Task> onClearDateAccept;

  const _UnscheduledDesktopSidebar({
    required this.tasks,
    required this.projectById,
    required this.areaById,
    required this.onOpenTask,
    this.onOpenTaskFullScreen,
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
          width: 248,
          decoration: BoxDecoration(
            color: targeted
                ? c.accentPrimary.withValues(alpha: 0.08)
                : c.bgSurface1,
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
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  children: <Widget>[
                    Text(
                      'Без даты',
                      style: AppTypography.sectionTitle(c)
                          .copyWith(color: c.textPrimary),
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
                            'Перетащите задачу на день календаря, чтобы назначить дату.',
                            textAlign: TextAlign.center,
                            style: AppTypography.meta(c),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(10),
                        itemCount: tasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, index) {
                          final t = tasks[index];
                          final proj = t.projectId != null
                              ? projectById[t.projectId]
                              : null;
                          final area = t.areaId != null
                              ? areaById[t.areaId]
                              : null;
                          return TaskDraggableWrapper(
                            task: t,
                            feedbackWidth: 210,
                            child: InstantDoubleTapDetector(
                              onTap: () => onOpenTask(t.id),
                              onDoubleTap: onOpenTaskFullScreen != null
                                  ? () => onOpenTaskFullScreen!(t.id)
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: c.cardSurface,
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
          color: selected ? c.selectedSurface : c.controlSurface,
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
        color: c.isLight ? c.bgSurface2 : c.bgSurface1,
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
                  color: i == selectedIndex
                      ? (c.isLight ? c.bgCanvas : c.bgSurface3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: i == selectedIndex && c.isLight
                      ? Border.all(color: c.borderSubtle, width: 1)
                      : null,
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
  final bool showTodayButton;
  final VoidCallback onPrev;
  final VoidCallback onToday;
  final VoidCallback onNext;

  const _CompactDateStepper({
    this.height = 26.0,
    this.showTodayButton = true,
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
          if (showTodayButton) ...<Widget>[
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
          ],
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

class _DayZoomControls extends StatelessWidget {
  final double zoom;
  final double height;
  final VoidCallback? onZoomOut;
  final VoidCallback onReset;
  final VoidCallback? onZoomIn;

  const _DayZoomControls({
    required this.zoom,
    required this.height,
    required this.onZoomOut,
    required this.onReset,
    required this.onZoomIn,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final innerHeight = height - 2;
    final horizontalPad = height > 30 ? 8.0 : 6.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.isLight ? c.bgCanvas : c.bgSurface1,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Tooltip(
            message: 'Уменьшить масштаб',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onZoomOut,
              child: Container(
                height: innerHeight,
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                alignment: Alignment.center,
                child: Icon(
                  Icons.remove_rounded,
                  size: height > 30 ? 16 : 14,
                  color: onZoomOut != null ? c.textSecondary : c.textMuted,
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: innerHeight * 0.58,
            color: c.borderSubtle,
          ),
          Tooltip(
            message: 'Сбросить масштаб (100%)',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onReset,
              child: Container(
                height: innerHeight,
                padding: EdgeInsets.symmetric(horizontal: height > 30 ? 9 : 7),
                alignment: Alignment.center,
                child: Text(
                  '${(zoom * 100).round()}%',
                  style: AppTypography.tabular(
                    AppTypography.meta(c).copyWith(
                      fontSize: height > 30 ? 12 : 11.5,
                      color: zoom > 1.0 ? c.accentPrimary : c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: innerHeight * 0.58,
            color: c.borderSubtle,
          ),
          Tooltip(
            message: 'Увеличить масштаб',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onZoomIn,
              child: Container(
                height: innerHeight,
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                alignment: Alignment.center,
                child: Icon(
                  Icons.add_rounded,
                  size: height > 30 ? 16 : 14,
                  color: onZoomIn != null ? c.textSecondary : c.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
