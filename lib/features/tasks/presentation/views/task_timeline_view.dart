import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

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
import 'task_view_shared.dart';

enum _TimelineScale {
  day24h('24h', '24 часа', 1, 64.0),
  threeDays('3d', '3 дня', 3, 120.0),
  twoWeeks('2w', '2 недели', 14, 36.0),
  month('month', 'Месяц', 30, 28.0),
  quarter('quarter', 'Квартал', 90, 18.0);

  final String key;
  final String label;
  final int days;
  final double dayWidth;

  const _TimelineScale(this.key, this.label, this.days, this.dayWidth);

  bool get isHourly => this == _TimelineScale.day24h;

  static _TimelineScale fromKey(String? raw) {
    for (final s in values) {
      if (s.key == raw) return s;
    }
    return _TimelineScale.twoWeeks;
  }
}

enum _TimelineGroupBy {
  none('none', 'Список'),
  project('project', 'По проектам'),
  status('status', 'По статусам');

  final String key;
  final String label;

  const _TimelineGroupBy(this.key, this.label);

  static _TimelineGroupBy fromKey(String? raw) {
    for (final g in values) {
      if (g.key == raw) return g;
    }
    return _TimelineGroupBy.none;
  }
}

sealed class _TimelineRowItem {
  const _TimelineRowItem();
}

class _TimelineGroupHeaderItem extends _TimelineRowItem {
  final String title;
  final int count;
  final String? colorToken;

  const _TimelineGroupHeaderItem({
    required this.title,
    required this.count,
    this.colorToken,
  });
}

class _TimelineTaskItem extends _TimelineRowItem {
  final Task task;
  final LocalDate? scheduled;
  final LocalDate? deadline;
  final int? startMinute;
  final int? endMinute;
  final bool isAllDay;

  const _TimelineTaskItem({
    required this.task,
    required this.scheduled,
    required this.deadline,
    this.startMinute,
    this.endMinute,
    this.isAllDay = true,
  });
}

/// Interactive Gantt / Timeline view with 24h hourly, 3-day, 2-week, month,
/// and quarter scales plus a 10-minute-step current time indicator.
class TaskTimelineView extends ConsumerStatefulWidget {
  final TaskListScope scope;
  final List<Task> tasks;
  final Map<String, Area> areaById;
  final Map<String, Project> projectById;
  final LocalDate today;
  final int autoUrgentDays;
  final String? selectedTaskId;
  final bool isDesktop;
  final ValueChanged<String> onOpenTask;
  final DateTime? now;

  const TaskTimelineView({
    super.key,
    required this.scope,
    required this.tasks,
    required this.areaById,
    required this.projectById,
    required this.today,
    required this.autoUrgentDays,
    required this.selectedTaskId,
    required this.isDesktop,
    required this.onOpenTask,
    this.now,
  });

  /// Snaps [time] down to the nearest 10-minute step in minutes since midnight (`0..1430`).
  static int snapMinutesTo10(DateTime time) {
    final total = time.hour * 60 + time.minute;
    return (total ~/ 10) * 10;
  }

  /// Normalized `[0.0, 1.0)` fraction of the 24-hour day snapped to 10-minute increments.
  static double currentTimeDayFraction(DateTime time) {
    return snapMinutesTo10(time) / 1440.0;
  }

  /// Formats [minutes] since midnight (`0..1439`) as `'HH:mm'`.
  static String formatMinutesHHmm(int minutes) {
    final clamped = minutes.clamp(0, 1439);
    final hh = (clamped ~/ 60).toString().padLeft(2, '0');
    final mm = (clamped % 60).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Earliest non-null date among [scheduledDate] and [deadline] for nearest-date sorting.
  static LocalDate? nearestDateOf(Task task) {
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    if (sched != null && dead != null) {
      return sched <= dead ? sched : dead;
    }
    return sched ?? dead;
  }

  /// Sorts tasks by nearest date (earliest first), then deadline, time, and sortOrder.
  static int compareByNearestDate(Task a, Task b) {
    final da = nearestDateOf(a);
    final db = nearestDateOf(b);
    if (da != null && db != null) {
      final cmp = da.compareTo(db);
      if (cmp != 0) return cmp;
    } else if (da != null || db != null) {
      return da != null ? -1 : 1;
    }
    final deadA = LocalDate.tryParse(a.deadline);
    final deadB = LocalDate.tryParse(b.deadline);
    if (deadA != null && deadB != null) {
      final cmp = deadA.compareTo(deadB);
      if (cmp != 0) return cmp;
    } else if (deadA != null || deadB != null) {
      return deadA != null ? -1 : 1;
    }
    final ta = a.scheduledTime ?? '99:99';
    final tb = b.scheduledTime ?? '99:99';
    final tCmp = ta.compareTo(tb);
    if (tCmp != 0) return tCmp;
    return a.sortOrder.compareTo(b.sortOrder);
  }

  /// Whether [task] belongs to the "На сегодня" section on the timeline
  /// (scheduled today, deadline today, or open overdue), as opposed to future/far deadlines.
  static bool isTimelineTodayTask(Task task, LocalDate today) {
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    if (sched == today || dead == today) return true;
    final isClosed = !task.isEvent && TaskStatus.fromValue(task.status).isClosed;
    if (!isClosed &&
        ((sched != null && sched < today) || (dead != null && dead < today))) {
      return true;
    }
    return false;
  }

  /// Whether [task] directly belongs to [day] (or is open overdue when [day] == [today]),
  /// rather than merely having a future far deadline spanning across [day].
  static bool isTimelinePrimaryForDay(
    Task task,
    LocalDate day,
    LocalDate today,
  ) {
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    if (sched == day || dead == day) return true;
    if (day == today && isTimelineTodayTask(task, today)) return true;
    return false;
  }

  /// Resolves the horizontal [start, end] date span of a timeline bar.
  ///
  /// When a task has only a [deadline] (and no [scheduled] date), open upcoming
  /// tasks stretch from [today] to [deadline], overdue open tasks stretch from
  /// [deadline] to [today], and closed tasks stay pinned on [deadline].
  static ({LocalDate start, LocalDate end}) resolveBarRange({
    required LocalDate? scheduled,
    required LocalDate? deadline,
    required LocalDate today,
    required bool isClosed,
  }) {
    if (scheduled != null && deadline != null) {
      return scheduled <= deadline
          ? (start: scheduled, end: deadline)
          : (start: deadline, end: scheduled);
    }
    if (scheduled == null && deadline != null) {
      if (deadline >= today) {
        return (start: today, end: deadline);
      }
      if (!isClosed) {
        return (start: deadline, end: today);
      }
      return (start: deadline, end: deadline);
    }
    final fallback = scheduled ?? today;
    return (start: fallback, end: fallback);
  }

  /// Resolves a task's span within a single [day] for the 24-hour hourly view.
  /// Returns `null` when [task] does not cover [day].
  static ({int startMinute, int endMinute, bool isAllDay})? resolveHourlyBarSpan({
    required Task task,
    required LocalDate day,
    required LocalDate today,
  }) {
    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    if (scheduled == null && deadline == null) return null;

    final isClosed = !task.isEvent && TaskStatus.fromValue(task.status).isClosed;
    final range = resolveBarRange(
      scheduled: scheduled,
      deadline: deadline,
      today: today,
      isClosed: isClosed,
    );
    if (day < range.start || day > range.end) return null;

    final parsedTime = TaskViewPredicates.parseTime(task.scheduledTime);
    if (parsedTime != null &&
        (scheduled == day || (scheduled == null && deadline == day))) {
      final startMinute = parsedTime.hour * 60 + parsedTime.minute;
      final endMinute = math.min(1440, startMinute + 60);
      return (startMinute: startMinute, endMinute: endMinute, isAllDay: false);
    }
    return (startMinute: 0, endMinute: 1440, isAllDay: true);
  }

  @override
  ConsumerState<TaskTimelineView> createState() => _TaskTimelineViewState();
}

class _TaskTimelineViewState extends ConsumerState<TaskTimelineView> {
  static const List<double> _zoomStops = <double>[
    0.4,
    0.55,
    0.7,
    0.85,
    1.0,
    1.25,
    1.5,
    2.0,
    2.5,
  ];

  late _TimelineScale _scale;
  late _TimelineGroupBy _groupBy;
  late double _zoom;
  late LocalDate _windowStart;
  bool _showUndatedPanel = false;
  Timer? _clockTimer;

  final ScrollController _horizontalController = ScrollController();
  final ScrollController _leftVerticalController = ScrollController();
  final ScrollController _rightVerticalController = ScrollController();
  bool _syncingVertical = false;

  static const double _rowHeight = 40.0;
  static const double _groupHeaderHeight = 32.0;
  static const double _headerHeight = 48.0;

  DateTime get _currentTime => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(uiPrefsProvider);
    _scale = _TimelineScale.fromKey(prefs.timelineScale);
    _groupBy = _TimelineGroupBy.fromKey(prefs.timelineGroupBy);
    _zoom = prefs.timelineZoom.clamp(_zoomStops.first, _zoomStops.last);
    _windowStart = _defaultStartFor(widget.today, _scale);

    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (widget.now == null && !isTest) {
      _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }

    _leftVerticalController.addListener(() {
      if (_syncingVertical || !_rightVerticalController.hasClients) return;
      _syncingVertical = true;
      _rightVerticalController.jumpTo(
        _leftVerticalController.offset.clamp(
          _rightVerticalController.position.minScrollExtent,
          _rightVerticalController.position.maxScrollExtent,
        ),
      );
      _syncingVertical = false;
    });
    _rightVerticalController.addListener(() {
      if (_syncingVertical || !_leftVerticalController.hasClients) return;
      _syncingVertical = true;
      _leftVerticalController.jumpTo(
        _rightVerticalController.offset.clamp(
          _leftVerticalController.position.minScrollExtent,
          _leftVerticalController.position.maxScrollExtent,
        ),
      );
      _syncingVertical = false;
    });

    if (_scale.isHourly) {
      _scheduleScrollToRelevantHour(hourWidth: 64.0 * _zoom);
    } else {
      _scheduleScrollToTodayDay();
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _horizontalController.dispose();
    _leftVerticalController.dispose();
    _rightVerticalController.dispose();
    super.dispose();
  }

  static LocalDate _defaultStartFor(LocalDate today, _TimelineScale scale) {
    return switch (scale) {
      _TimelineScale.day24h => today,
      _TimelineScale.threeDays => today,
      _TimelineScale.twoWeeks => today.startOfWeek,
      _TimelineScale.month => today.subtractDays(3),
      _TimelineScale.quarter => today.startOfWeek.addWeeks(-1),
    };
  }

  void _stepWindow(int direction) {
    final step = switch (_scale) {
      _TimelineScale.day24h => 1,
      _TimelineScale.threeDays => 3,
      _TimelineScale.twoWeeks => 7,
      _TimelineScale.month => 14,
      _TimelineScale.quarter => 30,
    };
    if (PlatformInfo.isMobile) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _windowStart = _windowStart.addDays(step * direction);
    });
  }

  void _scheduleScrollToRelevantHour({required double hourWidth}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_horizontalController.hasClients) return;
      final targetHour = _windowStart == widget.today
          ? (_currentTime.hour - 2).clamp(0, 20).toDouble()
          : 7.5;
      final targetOffset = (targetHour * hourWidth).clamp(
        0.0,
        _horizontalController.position.maxScrollExtent,
      );
      _horizontalController.jumpTo(targetOffset);
    });
  }

  void _scheduleScrollToTodayDay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_horizontalController.hasClients) return;
      final dayOffset = math.max(0, widget.today.differenceInDays(_windowStart) - 1);
      final targetOffset = (dayOffset * _scale.dayWidth * _zoom).clamp(
        0.0,
        _horizontalController.position.maxScrollExtent,
      );
      _horizontalController.jumpTo(targetOffset);
    });
  }

  bool get _canZoomOut => _zoom > _zoomStops.first + 0.001;
  bool get _canZoomIn => _zoom < _zoomStops.last - 0.001;

  void _setZoom(double next) {
    final clamped = next.clamp(_zoomStops.first, _zoomStops.last);
    if ((clamped - _zoom).abs() < 0.001) return;
    setState(() => _zoom = clamped);
    ref.read(uiPrefsProvider.notifier).setTimelinePrefs(zoom: clamped);
  }

  void _zoomOut() {
    for (var i = _zoomStops.length - 1; i >= 0; i--) {
      if (_zoomStops[i] < _zoom - 0.001) {
        _setZoom(_zoomStops[i]);
        return;
      }
    }
  }

  void _zoomIn() {
    for (var i = 0; i < _zoomStops.length; i++) {
      if (_zoomStops[i] > _zoom + 0.001) {
        _setZoom(_zoomStops[i]);
        return;
      }
    }
  }

  void _resetZoom() => _setZoom(1.0);

  Future<void> _shiftTaskDates(Task task, int deltaDays) async {
    if (deltaDays == 0) return;
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    final patch = <String, Object?>{};
    if (sched != null) {
      patch['scheduledDate'] = sched.addDays(deltaDays).toIsoString();
    }
    if (dead != null) {
      patch['deadline'] = dead.addDays(deltaDays).toIsoString();
      patch['suppressAutoUrgent'] = false;
    }
    if (patch.isEmpty) {
      patch['scheduledDate'] = widget.today.addDays(deltaDays).toIsoString();
    }
    await ref.read(taskRepositoryProvider).patchTask(task.id, patch);
  }

  Future<void> _shiftTaskMinutes(Task task, int newTotalMinutes) async {
    final clamped = newTotalMinutes.clamp(0, 1430);
    final snapped = ((clamped / 10).round() * 10).clamp(0, 1430);
    final timeStr = TaskTimelineView.formatMinutesHHmm(snapped);
    if (timeStr == task.scheduledTime) return;
    await ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      'scheduledTime': timeStr,
    });
  }

  Future<void> _scheduleUndatedTo(Task task, LocalDate date) async {
    await ref.read(taskRepositoryProvider).patchTask(task.id, <String, Object?>{
      'scheduledDate': date.toIsoString(),
    });
  }

  List<_TimelineRowItem> _buildHourlyRows(List<Task> datedTasks) {
    final day = _windowStart;
    final items = <_TimelineTaskItem>[];
    for (final t in datedTasks) {
      final span = TaskTimelineView.resolveHourlyBarSpan(
        task: t,
        day: day,
        today: widget.today,
      );
      if (span == null) continue;
      items.add(
        _TimelineTaskItem(
          task: t,
          scheduled: LocalDate.tryParse(t.scheduledDate),
          deadline: LocalDate.tryParse(t.deadline),
          startMinute: span.startMinute,
          endMinute: span.endMinute,
          isAllDay: span.isAllDay,
        ),
      );
    }

    int compareHourly(_TimelineTaskItem a, _TimelineTaskItem b) {
      final aPrimary =
          TaskTimelineView.isTimelinePrimaryForDay(a.task, day, widget.today);
      final bPrimary =
          TaskTimelineView.isTimelinePrimaryForDay(b.task, day, widget.today);
      if (aPrimary != bPrimary) return aPrimary ? -1 : 1;
      if (aPrimary) {
        if (a.isAllDay != b.isAllDay) return a.isAllDay ? 1 : -1;
        final minCmp = (a.startMinute ?? 0).compareTo(b.startMinute ?? 0);
        if (minCmp != 0) return minCmp;
        return TaskTimelineView.compareByNearestDate(a.task, b.task);
      }
      final dateCmp = TaskTimelineView.compareByNearestDate(a.task, b.task);
      if (dateCmp != 0) return dateCmp;
      return (a.startMinute ?? 0).compareTo(b.startMinute ?? 0);
    }

    items.sort(compareHourly);

    if (_groupBy == _TimelineGroupBy.none) {
      final primaryTimed = <_TimelineTaskItem>[];
      final primaryAllDay = <_TimelineTaskItem>[];
      final laterItems = <_TimelineTaskItem>[];
      for (final item in items) {
        if (TaskTimelineView.isTimelinePrimaryForDay(
          item.task,
          day,
          widget.today,
        )) {
          if (item.isAllDay) {
            primaryAllDay.add(item);
          } else {
            primaryTimed.add(item);
          }
        } else {
          laterItems.add(item);
        }
      }
      final rows = <_TimelineRowItem>[];
      if (primaryTimed.isNotEmpty && primaryAllDay.isNotEmpty) {
        rows
          ..add(
            _TimelineGroupHeaderItem(
              title: 'По часам',
              count: primaryTimed.length,
            ),
          )
          ..addAll(primaryTimed)
          ..add(
            _TimelineGroupHeaderItem(
              title: 'Весь день',
              count: primaryAllDay.length,
            ),
          )
          ..addAll(primaryAllDay);
      } else {
        rows
          ..addAll(primaryTimed)
          ..addAll(primaryAllDay);
      }
      if (laterItems.isNotEmpty) {
        rows
          ..add(
            _TimelineGroupHeaderItem(
              title: 'Позже',
              count: laterItems.length,
            ),
          )
          ..addAll(laterItems);
      }
      return rows;
    }

    if (_groupBy == _TimelineGroupBy.project) {
      final grouped = <String?, List<_TimelineTaskItem>>{};
      for (final item in items) {
        grouped
            .putIfAbsent(item.task.projectId, () => <_TimelineTaskItem>[])
            .add(item);
      }
      final keys = grouped.keys.toList()
        ..sort((a, b) {
          if (a == null && b == null) return 0;
          if (a == null) return 1;
          if (b == null) return -1;
          final na = widget.projectById[a]?.name ?? '';
          final nb = widget.projectById[b]?.name ?? '';
          return na.compareTo(nb);
        });
      final rows = <_TimelineRowItem>[];
      for (final projId in keys) {
        final list = grouped[projId]!..sort(compareHourly);
        final proj = projId != null ? widget.projectById[projId] : null;
        rows.add(
          _TimelineGroupHeaderItem(
            title: proj?.name ?? 'Без проекта',
            count: list.length,
            colorToken: proj?.colorToken,
          ),
        );
        rows.addAll(list);
      }
      return rows;
    }

    // Group by status
    final rows = <_TimelineRowItem>[];
    for (final st in TaskStatus.values) {
      final list = items
          .where((i) => TaskStatus.fromValue(i.task.status) == st)
          .toList()
        ..sort(compareHourly);
      if (list.isEmpty) continue;
      rows.add(_TimelineGroupHeaderItem(title: st.label, count: list.length));
      rows.addAll(list);
    }
    return rows;
  }

  List<_TimelineRowItem> _buildRows(List<Task> datedTasks) {
    datedTasks.sort(TaskTimelineView.compareByNearestDate);

    if (_groupBy == _TimelineGroupBy.none) {
      final todayTasks = <Task>[];
      final laterTasks = <Task>[];
      for (final t in datedTasks) {
        if (TaskTimelineView.isTimelineTodayTask(t, widget.today)) {
          todayTasks.add(t);
        } else {
          laterTasks.add(t);
        }
      }
      final rows = <_TimelineRowItem>[];
      for (final t in todayTasks) {
        rows.add(
          _TimelineTaskItem(
            task: t,
            scheduled: LocalDate.tryParse(t.scheduledDate),
            deadline: LocalDate.tryParse(t.deadline),
          ),
        );
      }
      if (laterTasks.isNotEmpty) {
        rows.add(
          _TimelineGroupHeaderItem(
            title: 'Позже',
            count: laterTasks.length,
          ),
        );
        for (final t in laterTasks) {
          rows.add(
            _TimelineTaskItem(
              task: t,
              scheduled: LocalDate.tryParse(t.scheduledDate),
              deadline: LocalDate.tryParse(t.deadline),
            ),
          );
        }
      }
      return rows;
    }

    int compareInGroup(Task a, Task b) {
      final aToday = TaskTimelineView.isTimelineTodayTask(a, widget.today);
      final bToday = TaskTimelineView.isTimelineTodayTask(b, widget.today);
      if (aToday != bToday) return aToday ? -1 : 1;
      return TaskTimelineView.compareByNearestDate(a, b);
    }

    final rows = <_TimelineRowItem>[];
    if (_groupBy == _TimelineGroupBy.project) {
      final grouped = <String?, List<Task>>{};
      for (final t in datedTasks) {
        grouped.putIfAbsent(t.projectId, () => <Task>[]).add(t);
      }
      final keys = grouped.keys.toList()
        ..sort((a, b) {
          if (a == null && b == null) return 0;
          if (a == null) return 1;
          if (b == null) return -1;
          final na = widget.projectById[a]?.name ?? '';
          final nb = widget.projectById[b]?.name ?? '';
          return na.compareTo(nb);
        });
      for (final projId in keys) {
        final list = grouped[projId]!..sort(compareInGroup);
        final proj = projId != null ? widget.projectById[projId] : null;
        rows.add(
          _TimelineGroupHeaderItem(
            title: proj?.name ?? 'Без проекта',
            count: list.length,
            colorToken: proj?.colorToken,
          ),
        );
        for (final t in list) {
          rows.add(
            _TimelineTaskItem(
              task: t,
              scheduled: LocalDate.tryParse(t.scheduledDate),
              deadline: LocalDate.tryParse(t.deadline),
            ),
          );
        }
      }
      return rows;
    }

    // Group by status
    for (final st in TaskStatus.values) {
      final list = datedTasks
          .where((t) => TaskStatus.fromValue(t.status) == st)
          .toList()
        ..sort(compareInGroup);
      if (list.isEmpty) continue;
      rows.add(
        _TimelineGroupHeaderItem(
          title: st.label,
          count: list.length,
        ),
      );
      for (final t in list) {
        rows.add(
          _TimelineTaskItem(
            task: t,
            scheduled: LocalDate.tryParse(t.scheduledDate),
            deadline: LocalDate.tryParse(t.deadline),
          ),
        );
      }
    }
    return rows;
  }

  Widget _buildUndatedToggleButton(AppColors c, int undatedCount, double h) {
    return Tooltip(
      message: _showUndatedPanel
          ? 'Скрыть панель «Без дат» ($undatedCount)'
          : 'Показать панель «Без дат» ($undatedCount)',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showUndatedPanel = !_showUndatedPanel),
        child: Container(
          width: widget.isDesktop ? 28 : 34,
          height: h,
          decoration: BoxDecoration(
            color: _showUndatedPanel ? c.bgSurface3 : c.bgSurface1,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _showUndatedPanel ? c.borderStrong : c.borderSubtle,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Icon(
                Icons.inbox_outlined,
                size: 14,
                color: _showUndatedPanel ? c.accentPrimary : c.textMuted,
              ),
              if (undatedCount > 0 && !_showUndatedPanel)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: c.accentPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(tasksDateResetTickProvider, (prev, next) {
      if (prev != next && mounted) {
        setState(() {
          _windowStart = _defaultStartFor(widget.today, _scale);
        });
        if (_scale.isHourly) {
          final baseH = widget.isDesktop ? 64.0 : 54.0;
          _scheduleScrollToRelevantHour(
            hourWidth: (baseH * _zoom).clamp(32.0, 180.0),
          );
        } else {
          _scheduleScrollToTodayDay();
        }
      }
    });
    final c = context.colors;
    final repo = ref.read(taskRepositoryProvider);

    final datedTasks = <Task>[];
    final undatedTasks = <Task>[];
    for (final t in widget.tasks) {
      final hasDate =
          LocalDate.tryParse(t.scheduledDate) != null ||
          LocalDate.tryParse(t.deadline) != null;
      if (hasDate) {
        datedTasks.add(t);
      } else if (!TaskStatus.fromValue(t.status).isClosed) {
        undatedTasks.add(t);
      }
    }

    final isHourly = _scale.isHourly;
    final rows =
        isHourly ? _buildHourlyRows(datedTasks) : _buildRows(datedTasks);
    final taskRowCount = rows.whereType<_TimelineTaskItem>().length;
    final now = _currentTime;
    final snappedMinutes = TaskTimelineView.snapMinutesTo10(now);
    final nowLabel = TaskTimelineView.formatMinutesHHmm(snappedMinutes);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final leftColWidth = widget.isDesktop
            ? (totalWidth * 0.21).clamp(184.0, 256.0)
            : (totalWidth * 0.34).clamp(116.0, 152.0);
        final undatedPanelWidth =
            (_showUndatedPanel && widget.isDesktop) ? 244.0 : 0.0;
        final gridViewportWidth = math.max(
          160.0,
          totalWidth - leftColWidth - undatedPanelWidth,
        );

        final double hourWidth;
        final double dayWidth;
        final int effectiveDaysCount;
        final double gridWidth;
        final double? nowLineX;
        final String rangeLabel;

        if (isHourly) {
          final baseHourWidth = widget.isDesktop ? 64.0 : 54.0;
          hourWidth = math.max(
            gridViewportWidth / 24.0,
            (baseHourWidth * _zoom).clamp(32.0, 180.0),
          );
          dayWidth = hourWidth * 24.0;
          effectiveDaysCount = 1;
          gridWidth = dayWidth;
          nowLineX = _windowStart == widget.today
              ? (snappedMinutes / 60.0) * hourWidth
              : null;
          final weekdayShort =
              LocalDate.shortWeekdayNames[_windowStart.weekday - 1];
          rangeLabel = _windowStart == widget.today
              ? 'Сегодня · ${_windowStart.formatShortRussian()}'
              : '$weekdayShort, ${_windowStart.formatShortRussian()}';
        } else {
          final baseDayWidth = math.max(
            _scale.dayWidth,
            gridViewportWidth / _scale.days,
          );
          dayWidth = (baseDayWidth * _zoom).clamp(14.0, 360.0);
          hourWidth = dayWidth / 24.0;
          effectiveDaysCount = math.max(
            _scale.days,
            (gridViewportWidth / dayWidth).ceil(),
          );
          gridWidth = math.max(
            gridViewportWidth,
            effectiveDaysCount * dayWidth,
          );
          final windowEnd = _windowStart.addDays(effectiveDaysCount - 1);
          rangeLabel =
              '${_windowStart.formatShortRussian()} – ${windowEnd.formatShortRussian()}';
          final todayIdx = widget.today.differenceInDays(_windowStart);
          if (todayIdx >= 0 && todayIdx < effectiveDaysCount) {
            nowLineX = (todayIdx + TaskTimelineView.currentTimeDayFraction(now)) *
                dayWidth;
          } else {
            nowLineX = null;
          }
        }

        final controlHeight = widget.isDesktop ? 26.0 : 34.0;

        void onScaleSelected(int idx) {
          final next = _TimelineScale.values[idx];
          setState(() {
            _scale = next;
            _windowStart = _defaultStartFor(widget.today, next);
          });
          ref.read(uiPrefsProvider.notifier).setTimelinePrefs(scale: next.key);
          if (next.isHourly) {
            final baseH = widget.isDesktop ? 64.0 : 54.0;
            final nextHourW = math.max(
              gridViewportWidth / 24.0,
              (baseH * _zoom).clamp(32.0, 180.0),
            );
            _scheduleScrollToRelevantHour(hourWidth: nextHourW);
          }
        }

        void onTodayPressed() {
          setState(() {
            _windowStart = _defaultStartFor(widget.today, _scale);
          });
          if (_scale.isHourly) {
            _scheduleScrollToRelevantHour(hourWidth: hourWidth);
          }
        }

        final scaleSwitch = _SegmentedSwitch(
          labels: <_TimelineScale>[..._TimelineScale.values]
              .map((e) => e.label)
              .toList(),
          selectedIndex: _TimelineScale.values.indexOf(_scale),
          height: controlHeight,
          onSelected: onScaleSelected,
        );
        final dateStepper = _DateStepper(
          height: controlHeight,
          onPrev: () => _stepWindow(-1),
          onToday: onTodayPressed,
          onNext: () => _stepWindow(1),
        );
        final zoomStepper = _ZoomStepper(
          zoom: _zoom,
          height: controlHeight,
          canZoomOut: _canZoomOut,
          canZoomIn: _canZoomIn,
          onZoomOut: _zoomOut,
          onReset: _resetZoom,
          onZoomIn: _zoomIn,
        );
        final groupSwitch = _SegmentedSwitch(
          labels: <_TimelineGroupBy>[..._TimelineGroupBy.values]
              .map((e) => e.label)
              .toList(),
          selectedIndex: _TimelineGroupBy.values.indexOf(_groupBy),
          height: controlHeight,
          onSelected: (idx) {
            final next = _TimelineGroupBy.values[idx];
            setState(() => _groupBy = next);
            ref
                .read(uiPrefsProvider.notifier)
                .setTimelinePrefs(groupBy: next.key);
          },
        );

        final showEmptyFullScreen = !isHourly && rows.isEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Toolbar
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.isDesktop ? 28 : 14,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: c.bgCanvas,
                border: Border(
                  bottom: BorderSide(color: c.borderSubtle, width: 1),
                ),
              ),
              child: widget.isDesktop
                  ? Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        scaleSwitch,
                        dateStepper,
                        zoomStepper,
                        Text(
                          rangeLabel,
                          style:
                              AppTypography.meta(c).copyWith(color: c.textPrimary),
                        ),
                        groupSwitch,
                        _buildUndatedToggleButton(
                          c,
                          undatedTasks.length,
                          controlHeight,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        HorizontalWheelScrollView(child: scaleSwitch),
                        const SizedBox(height: 6),
                        HorizontalWheelScrollView(
                          child: Row(
                            children: <Widget>[
                              dateStepper,
                              const SizedBox(width: 8),
                              Text(
                                rangeLabel,
                                style: AppTypography.meta(c).copyWith(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 8),
                              zoomStepper,
                              const SizedBox(width: 6),
                              groupSwitch,
                              const SizedBox(width: 6),
                              _buildUndatedToggleButton(
                                c,
                                undatedTasks.length,
                                controlHeight,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: showEmptyFullScreen
                        ? EmptyState(
                            icon: Icons.view_timeline_outlined,
                            title: 'Нет задач с датами',
                            description:
                                'Укажите дату плана или дедлайн, либо откройте панель «Без дат» и назначьте задачи на сегодня.',
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // Pinned left task names column
                              Container(
                                width: leftColWidth,
                                decoration: BoxDecoration(
                                  color: c.bgSurface1,
                                  border: Border(
                                    right: BorderSide(
                                      color: c.borderSubtle,
                                      width: 1,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  children: <Widget>[
                                    Container(
                                      height: _headerHeight,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      alignment: Alignment.centerLeft,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: c.borderSubtle,
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'ЗАДАЧИ ($taskRowCount)',
                                        style: AppTypography.meta(c).copyWith(
                                          fontSize: 11,
                                          color: c.textMuted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: ListView.builder(
                                        controller: _leftVerticalController,
                                        itemCount: rows.length,
                                        itemBuilder: (ctx, index) {
                                          final row = rows[index];
                                          if (row is _TimelineGroupHeaderItem) {
                                            return Container(
                                              height: _groupHeaderHeight,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              alignment: Alignment.centerLeft,
                                              decoration: BoxDecoration(
                                                color: c.bgSurface2
                                                    .withValues(alpha: 0.6),
                                                border: Border(
                                                  bottom: BorderSide(
                                                    color: c.borderSubtle,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              child: Row(
                                                children: <Widget>[
                                                  if (row.colorToken !=
                                                      null) ...<Widget>[
                                                    ColorDot(
                                                      token: row.colorToken,
                                                      size: 6,
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  Expanded(
                                                    child: Text(
                                                      '${row.title} · ${row.count}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style:
                                                          AppTypography.meta(c)
                                                              .copyWith(
                                                        fontSize: 11,
                                                        color: c.textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }
                                          final item = row as _TimelineTaskItem;
                                          final t = item.task;
                                          final status =
                                              TaskStatus.fromValue(t.status);
                                          final proj = t.projectId != null
                                              ? widget.projectById[t.projectId]
                                              : null;
                                          final area = t.areaId != null
                                              ? widget.areaById[t.areaId]
                                              : null;
                                          final selected =
                                              widget.selectedTaskId == t.id;
                                          return GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () =>
                                                widget.onOpenTask(t.id),
                                            child: Container(
                                              height: _rowHeight,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? c.bgSurface2
                                                    : c.bgSurface1,
                                                border: Border(
                                                  bottom: BorderSide(
                                                    color: c.borderSubtle,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              child: Row(
                                                children: <Widget>[
                                                  if (t.isEvent)
                                                    Icon(
                                                      Icons.event_rounded,
                                                      size: 14,
                                                      color: c.accentPrimary,
                                                    )
                                                  else
                                                    AppCheckbox(
                                                      value: status.isClosed,
                                                      size: 15,
                                                      onChanged: (_) => repo
                                                          .toggleTaskCompletion(
                                                        t,
                                                        today: widget.today,
                                                      ),
                                                    ),
                                                  const SizedBox(width: 7),
                                                  if (proj != null ||
                                                      area != null)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        right: 6,
                                                      ),
                                                      child: ColorDot(
                                                        token:
                                                            proj?.colorToken ??
                                                                area?.colorToken,
                                                        size: 5,
                                                      ),
                                                    ),
                                                  if (isHourly &&
                                                      !item.isAllDay &&
                                                      item.startMinute !=
                                                          null) ...<Widget>[
                                                    Text(
                                                      TaskTimelineView
                                                          .formatMinutesHHmm(
                                                        item.startMinute!,
                                                      ),
                                                      style: AppTypography.tabular(
                                                        AppTypography.meta(c)
                                                            .copyWith(
                                                          fontSize: 10.5,
                                                          color: c.accentPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                  ],
                                                   Expanded(
                                                     child: Text(
                                                       t.title,
                                                       maxLines: 1,
                                                       overflow:
                                                           TextOverflow.ellipsis,
                                                       style: AppTypography
                                                               .bodyDesktop(c)
                                                           .copyWith(
                                                         fontSize: 12.5,
                                                         color: !t.isEvent &&
                                                                 status.isClosed
                                                             ? c.textMuted
                                                             : c.textPrimary,
                                                         decoration:
                                                             !t.isEvent &&
                                                                     status
                                                                         .isClosed
                                                                 ? TextDecoration
                                                                     .lineThrough
                                                                 : null,
                                                       ),
                                                     ),
                                                   ),
                                                   if (isHourly &&
                                                       widget.isDesktop &&
                                                       !TaskTimelineView
                                                           .isTimelinePrimaryForDay(
                                                         t,
                                                         _windowStart,
                                                         widget.today,
                                                       ))
                                                     Builder(
                                                       builder: (_) {
                                                         final nearest =
                                                             TaskTimelineView
                                                                 .nearestDateOf(
                                                           t,
                                                         );
                                                         if (nearest == null) {
                                                           return const SizedBox
                                                               .shrink();
                                                         }
                                                         return Padding(
                                                           padding:
                                                               const EdgeInsets
                                                                   .only(
                                                             left: 6,
                                                           ),
                                                           child: Text(
                                                             nearest
                                                                 .formatShortRussian(),
                                                             style: AppTypography
                                                                 .tabular(
                                                               AppTypography.meta(
                                                                 c,
                                                               ).copyWith(
                                                                 fontSize: 10.5,
                                                                 color: c
                                                                     .textMuted,
                                                               ),
                                                             ),
                                                           ),
                                                         );
                                                       },
                                                     ),
                                                 ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Horizontally scrollable / window-fitted timeline grid
                              Expanded(
                                child: Scrollbar(
                                  controller: _horizontalController,
                                  thumbVisibility: widget.isDesktop &&
                                      gridWidth > gridViewportWidth + 1,
                                  child: ScrollConfiguration(
                                    behavior: ScrollConfiguration.of(context)
                                        .copyWith(
                                      dragDevices: const <PointerDeviceKind>{
                                        PointerDeviceKind.touch,
                                        PointerDeviceKind.mouse,
                                        PointerDeviceKind.trackpad,
                                      },
                                    ),
                                    child: SingleChildScrollView(
                                      controller: _horizontalController,
                                      scrollDirection: Axis.horizontal,
                                      child: SizedBox(
                                        width: gridWidth,
                                        child: Column(
                                          children: <Widget>[
                                            if (isHourly)
                                              _TimelineHourlyHeader(
                                                hourWidth: hourWidth,
                                                height: _headerHeight,
                                                isToday:
                                                    _windowStart == widget.today,
                                                currentHour: now.hour,
                                                nowLineX: nowLineX,
                                                nowLabel: nowLabel,
                                              )
                                            else
                                              _TimelineDateHeader(
                                                windowStart: _windowStart,
                                                daysCount: effectiveDaysCount,
                                                dayWidth: dayWidth,
                                                today: widget.today,
                                                height: _headerHeight,
                                                compactLabels: dayWidth < 30.0,
                                                nowLineX: nowLineX,
                                                nowLabel: nowLabel,
                                              ),
                                            Expanded(
                                              child: Stack(
                                                children: <Widget>[
                                                  // Background vertical hour or day columns
                                                  if (isHourly)
                                                    Row(
                                                      children: <Widget>[
                                                        for (var h = 0;
                                                            h < 24;
                                                            h++)
                                                          _buildHourColumnBackdrop(
                                                            c: c,
                                                            hour: h,
                                                            hourWidth:
                                                                hourWidth,
                                                            isCurrentHour:
                                                                _windowStart ==
                                                                        widget
                                                                            .today &&
                                                                    now.hour ==
                                                                        h,
                                                          ),
                                                      ],
                                                    )
                                                  else
                                                    Row(
                                                      children: <Widget>[
                                                        for (var i = 0;
                                                            i <
                                                                effectiveDaysCount;
                                                            i++)
                                                          _buildDayColumnBackdrop(
                                                            c: c,
                                                            date: _windowStart
                                                                .addDays(i),
                                                            dayWidth: dayWidth,
                                                          ),
                                                      ],
                                                    ),
                                                  // Task bar rows (or empty 24h day notice)
                                                  if (isHourly && rows.isEmpty)
                                                    Center(
                                                      child: Container(
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 14,
                                                          vertical: 10,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: c.bgSurface1
                                                              .withValues(
                                                            alpha: 0.92,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            AppSpacing
                                                                .radiusCard,
                                                          ),
                                                          border: Border.all(
                                                            color:
                                                                c.borderSubtle,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          'На ${_windowStart.formatShortRussian()} нет задач',
                                                          style:
                                                              AppTypography.meta(
                                                            c,
                                                          ),
                                                        ),
                                                      ),
                                                    )
                                                  else
                                                    ListView.builder(
                                                      controller:
                                                          _rightVerticalController,
                                                      itemCount: rows.length,
                                                      itemBuilder:
                                                          (ctx, index) {
                                                        final row = rows[index];
                                                        if (row
                                                            is _TimelineGroupHeaderItem) {
                                                          return Container(
                                                            height:
                                                                _groupHeaderHeight,
                                                            decoration:
                                                                BoxDecoration(
                                                              color: c
                                                                  .bgSurface2
                                                                  .withValues(
                                                                alpha: 0.35,
                                                              ),
                                                              border: Border(
                                                                bottom:
                                                                    BorderSide(
                                                                  color: c
                                                                      .borderSubtle,
                                                                  width: 1,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }
                                                        final item = row
                                                            as _TimelineTaskItem;
                                                        final proj = item.task
                                                                    .projectId !=
                                                                null
                                                            ? widget
                                                                .projectById[item
                                                                    .task
                                                                    .projectId]
                                                            : null;
                                                        final area = item.task
                                                                    .areaId !=
                                                                null
                                                            ? widget.areaById[
                                                                item.task
                                                                    .areaId]
                                                            : null;
                                                        if (isHourly) {
                                                          return _TimelineHourlyBarRow(
                                                            item: item,
                                                            day: _windowStart,
                                                            today: widget.today,
                                                            hourWidth:
                                                                hourWidth,
                                                            gridWidth:
                                                                gridWidth,
                                                            rowHeight:
                                                                _rowHeight,
                                                            isDesktop: widget
                                                                .isDesktop,
                                                            project: proj,
                                                            area: area,
                                                            selected: widget
                                                                    .selectedTaskId ==
                                                                item.task.id,
                                                            onTap: () => widget
                                                                .onOpenTask(
                                                              item.task.id,
                                                            ),
                                                            onShiftMinutes:
                                                                (newMinutes) =>
                                                                    _shiftTaskMinutes(
                                                              item.task,
                                                              newMinutes,
                                                            ),
                                                          );
                                                        }
                                                        return _TimelineBarRow(
                                                          item: item,
                                                          windowStart:
                                                              _windowStart,
                                                          daysCount:
                                                              effectiveDaysCount,
                                                          dayWidth: dayWidth,
                                                          rowHeight: _rowHeight,
                                                          today: widget.today,
                                                          project: proj,
                                                          area: area,
                                                          selected: widget
                                                                  .selectedTaskId ==
                                                              item.task.id,
                                                          onTap: () => widget
                                                              .onOpenTask(
                                                            item.task.id,
                                                          ),
                                                          onShiftDays:
                                                              (delta) =>
                                                                  _shiftTaskDates(
                                                            item.task,
                                                            delta,
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  // Current time indicator line (10-minute step)
                                                  if (nowLineX != null)
                                                    Positioned(
                                                      key: const ValueKey<
                                                          String>(
                                                        'timeline_current_time_line',
                                                      ),
                                                      left: nowLineX - 1.0,
                                                      top: 0,
                                                      bottom: 0,
                                                      width: 2.0,
                                                      child: IgnorePointer(
                                                        child: DecoratedBox(
                                                          decoration:
                                                              BoxDecoration(
                                                            color:
                                                                c.accentPrimary,
                                                            boxShadow: <BoxShadow>[
                                                              BoxShadow(
                                                                color: c
                                                                    .accentPrimary
                                                                    .withValues(
                                                                  alpha: 0.35,
                                                                ),
                                                                blurRadius: 4,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (_showUndatedPanel && widget.isDesktop)
                    _UndatedSidebar(
                      tasks: undatedTasks,
                      today: widget.today,
                      projectById: widget.projectById,
                      areaById: widget.areaById,
                      onOpenTask: widget.onOpenTask,
                      onScheduleToday: (t) =>
                          _scheduleUndatedTo(t, widget.today),
                    ),
                ],
              ),
            ),
            if (_showUndatedPanel &&
                !widget.isDesktop &&
                undatedTasks.isNotEmpty)
              Container(
                height: 150,
                decoration: BoxDecoration(
                  color: c.bgSurface1,
                  border: Border(
                    top: BorderSide(color: c.borderSubtle, width: 1),
                  ),
                ),
                child: ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: undatedTasks.length,
                  itemBuilder: (ctx, i) {
                    final t = undatedTasks[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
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
                            label: 'На сегодня',
                            size: AppButtonSize.sm,
                            onPressed: () =>
                                _scheduleUndatedTo(t, widget.today),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildHourColumnBackdrop({
    required AppColors c,
    required int hour,
    required double hourWidth,
    required bool isCurrentHour,
  }) {
    final isNight = hour < 6 || hour >= 22;
    return Container(
      width: hourWidth,
      decoration: BoxDecoration(
        color: isCurrentHour
            ? c.accentPrimary.withValues(alpha: 0.06)
            : (isNight ? c.bgSurface1.withValues(alpha: 0.48) : null),
        border: Border(
          left: BorderSide(
            color: c.borderSubtle.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: hourWidth >= 48
          ? Align(
              alignment: Alignment.center,
              child: Container(
                width: 1,
                color: c.borderSubtle.withValues(alpha: 0.2),
              ),
            )
          : null,
    );
  }

  Widget _buildDayColumnBackdrop({
    required AppColors c,
    required LocalDate date,
    required double dayWidth,
  }) {
    final isToday = date == widget.today;
    final isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    final showSubDayGuides = dayWidth >= 100;
    return Container(
      width: dayWidth,
      decoration: BoxDecoration(
        color: isToday
            ? c.accentPrimary.withValues(alpha: 0.05)
            : (isWeekend ? c.bgSurface1.withValues(alpha: 0.45) : null),
        border: Border(
          left: BorderSide(
            color: isToday
                ? c.accentPrimary.withValues(alpha: 0.35)
                : c.borderSubtle.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: showSubDayGuides
          ? Row(
              children: <Widget>[
                for (var q = 0; q < 4; q++)
                  Expanded(
                    child: Container(
                      decoration: q > 0
                          ? BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: c.borderSubtle.withValues(alpha: 0.22),
                                  width: 1,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
              ],
            )
          : null,
    );
  }
}

class _TimelineHourlyHeader extends StatelessWidget {
  final double hourWidth;
  final double height;
  final bool isToday;
  final int currentHour;
  final double? nowLineX;
  final String nowLabel;

  const _TimelineHourlyHeader({
    required this.hourWidth,
    required this.height,
    required this.isToday,
    required this.currentHour,
    required this.nowLineX,
    required this.nowLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totalWidth = hourWidth * 24;
    final compactHourLabel = hourWidth < 44;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (var h = 0; h < 24; h++)
                Container(
                  width: hourWidth,
                  decoration: BoxDecoration(
                    color: isToday && h == currentHour
                        ? c.accentPrimary.withValues(alpha: 0.12)
                        : null,
                    border: Border(
                      left: BorderSide(
                        color: c.borderSubtle.withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        compactHourLabel
                            ? h.toString().padLeft(2, '0')
                            : '${h.toString().padLeft(2, '0')}:00',
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            fontSize: 10.5,
                            color: isToday && h == currentHour
                                ? c.accentPrimary
                                : c.textSecondary,
                          ),
                        ),
                      ),
                      if (hourWidth >= 48)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: hourWidth >= 72
                                ? List<Widget>.generate(
                                    5,
                                    (idx) => Container(
                                      width: 1,
                                      height: idx == 2 ? 6 : 3.5,
                                      color: c.borderStrong
                                          .withValues(alpha: 0.55),
                                    ),
                                  )
                                : <Widget>[
                                    Container(
                                      width: 1,
                                      height: 5,
                                      color: c.borderStrong
                                          .withValues(alpha: 0.55),
                                    ),
                                  ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (nowLineX != null) ...<Widget>[
            Positioned(
              left: (nowLineX! - 19).clamp(2.0, math.max(2.0, totalWidth - 40.0)),
              bottom: 5,
              child: Container(
                key: const ValueKey<String>('timeline_now_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: c.accentPrimary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  nowLabel,
                  style: AppTypography.tabular(
                    AppTypography.meta(c).copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: c.accentForeground,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: nowLineX! - 3.0,
              bottom: -3.0,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: c.accentPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineDateHeader extends StatelessWidget {
  final LocalDate windowStart;
  final int daysCount;
  final double dayWidth;
  final LocalDate today;
  final double height;
  final bool compactLabels;
  final double? nowLineX;
  final String nowLabel;

  const _TimelineDateHeader({
    required this.windowStart,
    required this.daysCount,
    required this.dayWidth,
    required this.today,
    required this.height,
    required this.compactLabels,
    required this.nowLineX,
    required this.nowLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totalWidth = daysCount * dayWidth;
    final showSubDayHours = dayWidth >= 100.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(bottom: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (var i = 0; i < daysCount; i++)
                Builder(
                  builder: (_) {
                    final d = windowStart.addDays(i);
                    final isToday = d == today;
                    final showDay = !compactLabels ||
                        d.weekday == DateTime.monday ||
                        d.day == 1 ||
                        isToday;
                    return Container(
                      width: dayWidth,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isToday
                            ? c.accentPrimary.withValues(alpha: 0.14)
                            : null,
                        border: Border(
                          left: BorderSide(
                            color: isToday
                                ? c.accentPrimary.withValues(alpha: 0.45)
                                : c.borderSubtle.withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                      ),
                      child: showDay
                          ? (showSubDayHours
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      '${LocalDate.shortWeekdayNames[d.weekday - 1]}, ${d.formatShortRussian()}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 11,
                                        fontWeight: isToday
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: isToday
                                            ? c.accentPrimary
                                            : c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: <Widget>[
                                        for (final label in const <String>[
                                          '00',
                                          '06',
                                          '12',
                                          '18',
                                        ])
                                          Expanded(
                                            child: Text(
                                              label,
                                              textAlign: TextAlign.center,
                                              style: AppTypography.tabular(
                                                AppTypography.meta(c).copyWith(
                                                  fontSize: 9.5,
                                                  color: c.textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      LocalDate.shortWeekdayNames[d.weekday - 1],
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 10,
                                        color: isToday
                                            ? c.accentPrimary
                                            : c.textMuted,
                                      ),
                                    ),
                                    Text(
                                      d.day == 1
                                          ? d.formatShortRussian()
                                          : '${d.day}',
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      style: AppTypography.meta(c).copyWith(
                                        fontSize: 11,
                                        color: isToday
                                            ? c.accentPrimary
                                            : c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ))
                          : const SizedBox.shrink(),
                    );
                  },
                ),
            ],
          ),
          if (nowLineX != null) ...<Widget>[
            if (dayWidth >= 56)
              Positioned(
                left: (nowLineX! - 19).clamp(2.0, math.max(2.0, totalWidth - 40.0)),
                bottom: 2,
                child: Container(
                  key: const ValueKey<String>('timeline_now_badge'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: c.accentPrimary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    nowLabel,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: c.accentForeground,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: nowLineX! - 3.0,
              bottom: -3.0,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: c.accentPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineHourlyBarRow extends StatefulWidget {
  final _TimelineTaskItem item;
  final LocalDate day;
  final LocalDate today;
  final double hourWidth;
  final double gridWidth;
  final double rowHeight;
  final bool isDesktop;
  final Project? project;
  final Area? area;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<int> onShiftMinutes;

  const _TimelineHourlyBarRow({
    required this.item,
    required this.day,
    required this.today,
    required this.hourWidth,
    required this.gridWidth,
    required this.rowHeight,
    required this.isDesktop,
    required this.project,
    required this.area,
    required this.selected,
    required this.onTap,
    required this.onShiftMinutes,
  });

  @override
  State<_TimelineHourlyBarRow> createState() => _TimelineHourlyBarRowState();
}

class _TimelineHourlyBarRowState extends State<_TimelineHourlyBarRow> {
  double _dragDeltaPx = 0.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = widget.item.task;
    final sched = widget.item.scheduled;
    final dead = widget.item.deadline;
    final status = TaskStatus.fromValue(t.status);
    final isClosed = !t.isEvent && status.isClosed;
    final isDeadlineOnly = sched == null && dead != null;
    final isOverdue = !t.isEvent &&
        !isClosed &&
        ((sched != null && sched < widget.today) ||
            (dead != null && dead < widget.today));

    final Color accentColor;
    if (t.isEvent) {
      accentColor = c.accentPrimary;
    } else if (isDeadlineOnly || isOverdue) {
      accentColor = c.semanticDanger;
    } else if (widget.project != null) {
      accentColor = c.dotColor(widget.project!.colorToken);
    } else if (widget.area != null) {
      accentColor = c.dotColor(widget.area!.colorToken);
    } else {
      accentColor = c.accentPrimary;
    }

    if (widget.item.isAllDay) {
      final allDayWidth = math.max(48.0, widget.gridWidth - 8);
      return Container(
        height: widget.rowHeight,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: c.borderSubtle.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 4,
              top: 6,
              width: allDayWidth,
              height: widget.rowHeight - 12,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: isClosed
                        ? c.bgSurface2
                        : accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: widget.selected
                          ? c.textPrimary
                          : accentColor.withValues(
                              alpha: isClosed ? 0.35 : 0.65,
                            ),
                      width: widget.selected ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 3,
                        height: 14,
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Весь день',
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 10,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isDeadlineOnly && !t.isEvent
                              ? 'до: ${t.title}'
                              : t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11,
                            color: isClosed ? c.textMuted : c.textPrimary,
                            decoration:
                                isClosed ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      if (dead == widget.day && !t.isEvent) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.flag_rounded,
                          size: 11,
                          color: c.semanticDanger,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final startMinute = widget.item.startMinute ?? 0;
    final stepPx = widget.hourWidth / 6.0; // 10-minute step in pixels
    final deltaSteps = (_dragDeltaPx / stepPx).round();
    final previewMinutes = (startMinute + deltaSteps * 10).clamp(0, 1430);
    final rawLeft = (startMinute / 60.0) * widget.hourWidth + _dragDeltaPx;
    final leftPx =
        rawLeft.clamp(0.0, math.max(0.0, widget.gridWidth - 28.0)).toDouble();
    final desiredWidth =
        math.max(widget.hourWidth, widget.isDesktop ? 136.0 : 124.0);
    final barWidth = math
        .min(desiredWidth, math.max(28.0, widget.gridWidth - leftPx - 2.0))
        .toDouble();
    final timeBadge = TaskTimelineView.formatMinutesHHmm(
      _dragDeltaPx.abs() > 0.5 ? previewMinutes : startMinute,
    );
    final showSplitTimeAndTitle = barWidth >= 108.0;

    return Container(
      height: widget.rowHeight,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: c.borderSubtle.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: leftPx,
            top: 6,
            width: barWidth,
            height: widget.rowHeight - 12,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              onHorizontalDragUpdate: (details) {
                setState(() => _dragDeltaPx += details.delta.dx);
              },
              onHorizontalDragEnd: (_) {
                final steps = (_dragDeltaPx / stepPx).round();
                setState(() => _dragDeltaPx = 0.0);
                if (steps != 0) {
                  widget.onShiftMinutes((startMinute + steps * 10).clamp(0, 1430));
                }
              },
              onHorizontalDragCancel: () {
                setState(() => _dragDeltaPx = 0.0);
              },
              child: Tooltip(
                message:
                    '${t.title} · $timeBadge\nПеретащите по горизонтали для переноса (шаг 10 мин)',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: isClosed
                        ? c.bgSurface2
                        : accentColor.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: widget.selected
                          ? c.textPrimary
                          : accentColor.withValues(
                              alpha: isClosed ? 0.35 : 0.78,
                            ),
                      width: widget.selected ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      if (barWidth >= 52.0) ...<Widget>[
                        Icon(
                          t.isEvent
                              ? Icons.event_rounded
                              : Icons.schedule_rounded,
                          size: 11,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (showSplitTimeAndTitle) ...<Widget>[
                        Text(
                          timeBadge,
                          style: AppTypography.tabular(
                            AppTypography.meta(c).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isClosed ? c.textMuted : accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: isClosed ? c.textMuted : c.textPrimary,
                              decoration:
                                  isClosed ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            barWidth >= 52.0 ? '$timeBadge ${t.title}' : t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: isClosed ? c.textMuted : c.textPrimary,
                              decoration:
                                  isClosed ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineBarRow extends StatefulWidget {
  final _TimelineTaskItem item;
  final LocalDate windowStart;
  final int daysCount;
  final double dayWidth;
  final double rowHeight;
  final LocalDate today;
  final Project? project;
  final Area? area;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<int> onShiftDays;

  const _TimelineBarRow({
    required this.item,
    required this.windowStart,
    required this.daysCount,
    required this.dayWidth,
    required this.rowHeight,
    required this.today,
    required this.project,
    required this.area,
    required this.selected,
    required this.onTap,
    required this.onShiftDays,
  });

  @override
  State<_TimelineBarRow> createState() => _TimelineBarRowState();
}

class _TimelineBarRowState extends State<_TimelineBarRow> {
  double _dragDeltaPx = 0.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = widget.item.task;
    final sched = widget.item.scheduled;
    final dead = widget.item.deadline;
    final status = TaskStatus.fromValue(t.status);
    final isClosed = !t.isEvent && status.isClosed;

    final isDeadlineOnly = sched == null && dead != null;
    final range = TaskTimelineView.resolveBarRange(
      scheduled: sched,
      deadline: dead,
      today: widget.today,
      isClosed: isClosed,
    );
    final startDate = range.start;
    final endDate = range.end;

    final rawStartIdx = startDate.differenceInDays(widget.windowStart);
    final rawEndIdx = endDate.differenceInDays(widget.windowStart);
    final visible = rawEndIdx >= 0 && rawStartIdx < widget.daysCount;

    final clampedStart = rawStartIdx.clamp(0, widget.daysCount - 1);
    final clampedEnd = rawEndIdx.clamp(0, widget.daysCount - 1);
    final leftPx = clampedStart * widget.dayWidth + 3 + _dragDeltaPx;
    final spanDays = (clampedEnd - clampedStart + 1).clamp(1, widget.daysCount);
    final double barWidth = (spanDays * widget.dayWidth - 6)
        .clamp(
          18.0,
          math.max<double>(4000.0, widget.daysCount * widget.dayWidth),
        )
        .toDouble();

    final isOverdue = !t.isEvent &&
        !isClosed &&
        ((sched != null && sched < widget.today) ||
            (dead != null && dead < widget.today));

    final Color accentColor;
    if (t.isEvent) {
      accentColor = c.accentPrimary;
    } else if (isDeadlineOnly || isOverdue) {
      accentColor = c.semanticDanger;
    } else if (widget.project != null) {
      accentColor = c.dotColor(widget.project!.colorToken);
    } else if (widget.area != null) {
      accentColor = c.dotColor(widget.area!.colorToken);
    } else {
      accentColor = c.accentPrimary;
    }

    final timePrefix = (widget.dayWidth >= 70 &&
            t.scheduledTime != null &&
            t.scheduledTime!.isNotEmpty)
        ? '${t.scheduledTime} '
        : '';

    return Container(
      height: widget.rowHeight,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: c.borderSubtle.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (visible)
            Positioned(
              left: leftPx,
              top: 6,
              width: barWidth,
              height: widget.rowHeight - 12,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                onHorizontalDragUpdate: (details) {
                  setState(() => _dragDeltaPx += details.delta.dx);
                },
                onHorizontalDragEnd: (_) {
                  final deltaDays = (_dragDeltaPx / widget.dayWidth).round();
                  setState(() => _dragDeltaPx = 0.0);
                  if (deltaDays != 0) {
                    widget.onShiftDays(deltaDays);
                  }
                },
                onHorizontalDragCancel: () {
                  setState(() => _dragDeltaPx = 0.0);
                },
                child: Tooltip(
                  message:
                      '${t.title}${sched != null ? ' · план ${sched.formatShortRussian()}' : ''}${t.scheduledTime != null ? ' ${t.scheduledTime}' : ''}${dead != null ? (isDeadlineOnly && dead >= widget.today ? ' · сегодня → до ${dead.formatShortRussian()}' : ' · до ${dead.formatShortRussian()}') : ''}\nПеретащите по горизонтали для переноса',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    decoration: BoxDecoration(
                      color: isClosed
                          ? c.bgSurface2
                          : accentColor.withValues(
                              alpha: isDeadlineOnly ? 0.14 : 0.22,
                            ),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: widget.selected
                            ? c.textPrimary
                            : accentColor.withValues(
                                alpha: isClosed ? 0.35 : 0.72,
                              ),
                        width: widget.selected ? 1.4 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        if (isDeadlineOnly &&
                            !t.isEvent &&
                            spanDays == 1) ...<Widget>[
                          Icon(
                            Icons.flag_rounded,
                            size: 11,
                            color: accentColor,
                          ),
                          const SizedBox(width: 4),
                        ] else if (t.isEvent) ...<Widget>[
                          Icon(
                            Icons.event_rounded,
                            size: 11,
                            color: accentColor,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            isDeadlineOnly && !t.isEvent
                                ? 'до: $timePrefix${t.title}'
                                : '$timePrefix${t.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: isClosed ? c.textMuted : c.textPrimary,
                              decoration: isClosed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if ((isDeadlineOnly && spanDays > 1 && !t.isEvent) ||
                            (!isDeadlineOnly &&
                                dead != null &&
                                !t.isEvent)) ...<Widget>[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.flag_rounded,
                            size: 11,
                            color: c.semanticDanger,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Align(
              alignment: rawEndIdx < 0
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  rawEndIdx < 0
                      ? '← ${startDate.formatShortRussian()}'
                      : '${startDate.formatShortRussian()} →',
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 10,
                    color: c.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UndatedSidebar extends StatelessWidget {
  final List<Task> tasks;
  final LocalDate today;
  final Map<String, Project> projectById;
  final Map<String, Area> areaById;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<Task> onScheduleToday;

  const _UndatedSidebar({
    required this.tasks,
    required this.today,
    required this.projectById,
    required this.areaById,
    required this.onOpenTask,
    required this.onScheduleToday,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 244,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(left: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: <Widget>[
                Text(
                  'Без дат',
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
                        'Все открытые задачи уже имеют дату или дедлайн.',
                        textAlign: TextAlign.center,
                        style: AppTypography.meta(c),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (ctx, i) {
                      final t = tasks[i];
                      final proj = t.projectId != null
                          ? projectById[t.projectId]
                          : null;
                      final area =
                          t.areaId != null ? areaById[t.areaId] : null;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.bgSurface2,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusControl,
                          ),
                          border: Border.all(color: c.borderSubtle, width: 1),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            GestureDetector(
                              onTap: () => onOpenTask(t.id),
                              child: Row(
                                children: <Widget>[
                                  ColorDot(
                                    token:
                                        proj?.colorToken ?? area?.colorToken,
                                    size: 6,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      t.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyDesktop(c)
                                          .copyWith(fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ViewTogglePill(
                                compact: true,
                                label: 'На сегодня',
                                selected: false,
                                onTap: () => onScheduleToday(t),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedSwitch extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final double height;
  final ValueChanged<int> onSelected;

  const _SegmentedSwitch({
    required this.labels,
    required this.selectedIndex,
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
                  color: i == selectedIndex
                      ? c.bgSurface3
                      : c.bgSurface3.withValues(alpha: 0),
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

class _DateStepper extends StatelessWidget {
  final double height;
  final VoidCallback onPrev;
  final VoidCallback onToday;
  final VoidCallback onNext;

  const _DateStepper({
    this.height = 26.0,
    required this.onPrev,
    required this.onToday,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final innerHeight = height - 2;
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
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              child: Icon(
                Icons.chevron_left_rounded,
                size: 15,
                color: c.textSecondary,
              ),
            ),
          ),
          Container(width: 1, height: innerHeight * 0.58, color: c.borderSubtle),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToday,
            child: Container(
              height: innerHeight,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              child: Text(
                'Сегодня',
                style: AppTypography.meta(c).copyWith(
                  fontSize: 11.5,
                  color: c.textPrimary,
                ),
              ),
            ),
          ),
          Container(width: 1, height: innerHeight * 0.58, color: c.borderSubtle),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onNext,
            child: Container(
              height: innerHeight,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 15,
                color: c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomStepper extends StatelessWidget {
  final double zoom;
  final double height;
  final bool canZoomOut;
  final bool canZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final VoidCallback onZoomIn;

  const _ZoomStepper({
    required this.zoom,
    this.height = 26.0,
    required this.canZoomOut,
    required this.canZoomIn,
    required this.onZoomOut,
    required this.onReset,
    required this.onZoomIn,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final innerHeight = height - 2;
    final pct = (zoom * 100).round();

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
          Tooltip(
            message: 'Уменьшить масштаб',
            child: _ZoomSegmentButton(
              icon: Icons.remove_rounded,
              enabled: canZoomOut,
              height: innerHeight,
              onTap: onZoomOut,
            ),
          ),
          Container(width: 1, height: innerHeight * 0.58, color: c.borderSubtle),
          Tooltip(
            message: 'Сбросить масштаб (100%)',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onReset,
              child: Container(
                height: innerHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                child: Text(
                  '$pct%',
                  style: AppTypography.tabular(
                    AppTypography.meta(c).copyWith(
                      fontSize: 11.5,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1, height: innerHeight * 0.58, color: c.borderSubtle),
          Tooltip(
            message: 'Увеличить масштаб',
            child: _ZoomSegmentButton(
              icon: Icons.add_rounded,
              enabled: canZoomIn,
              height: innerHeight,
              onTap: onZoomIn,
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomSegmentButton extends StatefulWidget {
  final IconData icon;
  final bool enabled;
  final double height;
  final VoidCallback onTap;

  const _ZoomSegmentButton({
    required this.icon,
    required this.enabled,
    required this.height,
    required this.onTap,
  });

  @override
  State<_ZoomSegmentButton> createState() => _ZoomSegmentButtonState();
}

class _ZoomSegmentButtonState extends State<_ZoomSegmentButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          color: _hovered && widget.enabled
              ? c.bgSurface3
              : c.bgSurface3.withValues(alpha: 0),
          child: Icon(
            widget.icon,
            size: 14,
            color: widget.enabled
                ? (_hovered ? c.textPrimary : c.textSecondary)
                : c.textMuted.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}
