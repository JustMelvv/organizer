import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/habit_analytics.dart';

/// CustomPainter GitHub-style daily Heatmap (1–12 months, 4px cell radius, 5 intensity levels)
/// with partial completion support, relapse diagonal marks, keyboard arrows, and
/// accessible 48px mobile navigation controls.
class HabitHeatmapWidget extends StatefulWidget {
  final List<HeatmapCellData> Function(int weeks) cellsBuilder;
  final List<HeatmapCellData> Function(LocalDate month) monthCellsBuilder;
  final String title;
  final int initialMonths;
  final bool isIndividual;
  final String? quantUnit;
  final LocalDate? referenceToday;
  final Object? error;
  final VoidCallback? onRetry;

  const HabitHeatmapWidget({
    super.key,
    required this.cellsBuilder,
    required this.monthCellsBuilder,
    required this.title,
    this.initialMonths = 6,
    this.isIndividual = false,
    this.quantUnit,
    this.referenceToday,
    this.error,
    this.onRetry,
  });

  @override
  State<HabitHeatmapWidget> createState() => _HabitHeatmapWidgetState();
}

class _HabitHeatmapWidgetState extends State<HabitHeatmapWidget> {
  late int _months;
  LocalDate _calendarMonth = LocalDate.today().startOfMonth;
  int? _hoveredIndex;
  int? _selectedIndex;
  bool _chartFocused = false;
  int _periodGeneration = 0;
  final ScrollController _scrollController = ScrollController();

  static const double _cellSize = 13.0;
  static const double _cellGap = 3.0;
  static const double _minLeftLabelWidth = 24.0;
  static const double _minTopLabelHeight = 18.0;

  @override
  void initState() {
    super.initState();
    _months = widget.initialMonths;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void didUpdateWidget(covariant HabitHeatmapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title ||
        oldWidget.isIndividual != widget.isIndividual) {
      _hoveredIndex = null;
      _selectedIndex = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  LocalDate get _actualToday => widget.referenceToday ?? LocalDate.today();

  void _scrollToEnd() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  void _ensureCellVisible(
    int idx, {
    required double leftLabelWidth,
  }) {
    if (!_scrollController.hasClients) return;
    final col = idx ~/ 7;
    const step = _cellSize + _cellGap;
    final cellStart = leftLabelWidth + col * step;
    final cellEnd = cellStart + _cellSize + 8;
    final viewport = _scrollController.position.viewportDimension;
    final offset = _scrollController.offset;
    final maxExtent = _scrollController.position.maxScrollExtent;

    if (cellStart < offset + leftLabelWidth) {
      _scrollController.jumpTo(
        (cellStart - leftLabelWidth - 8).clamp(0.0, maxExtent),
      );
    } else if (cellEnd > offset + viewport) {
      _scrollController.jumpTo(
        (cellEnd - viewport + 8).clamp(0.0, maxExtent),
      );
    }
  }

  int get _weeksCount => switch (_months) {
        1 => (_calendarMonth.endOfMonth.endOfWeek
                    .differenceInDays(_calendarMonth.startOfWeek) ~/
                7) +
            1,
        3 => 13,
        6 => 26,
        _ => 52,
      };

  int? _hitTestCell(
    Offset localPos, {
    required int weeks,
    required List<HeatmapCellData> cells,
    required double leftLabelWidth,
    required double topLabelHeight,
    required int? activeMonth,
  }) {
    final dx = localPos.dx - leftLabelWidth;
    final dy = localPos.dy - topLabelHeight;
    if (dx < 0 || dy < 0) return null;
    const step = _cellSize + _cellGap;
    final col = (dx / step).floor();
    final row = (dy / step).floor();
    if (col < 0 || col >= weeks || row < 0 || row >= 7) return null;
    if ((dx % step) > _cellSize || (dy % step) > _cellSize) return null;
    final idx = col * 7 + row;
    if (idx < 0 || idx >= cells.length) return null;
    if (activeMonth != null && cells[idx].date.month != activeMonth) {
      return null;
    }
    return idx;
  }

  List<int> _validCellIndices(List<HeatmapCellData> cells, int? activeMonth) {
    final indices = <int>[];
    for (var i = 0; i < cells.length; i++) {
      if (activeMonth != null && cells[i].date.month != activeMonth) continue;
      indices.add(i);
    }
    return indices;
  }

  int _defaultIndex(List<HeatmapCellData> cells, int? activeMonth) {
    final today = _actualToday;
    final valid = _validCellIndices(cells, activeMonth);
    if (valid.isEmpty) return 0;
    for (var i = valid.length - 1; i >= 0; i--) {
      final idx = valid[i];
      if (!cells[idx].isFuture && cells[idx].date <= today) {
        return idx;
      }
    }
    return valid.last;
  }

  void _stepSelection(
    int delta,
    List<HeatmapCellData> cells,
    int? activeMonth,
    double leftLabelWidth,
  ) {
    final valid = _validCellIndices(cells, activeMonth);
    if (valid.isEmpty) return;
    final current = _selectedIndex ?? _hoveredIndex;
    int nextIdx;
    if (current == null || !valid.contains(current)) {
      nextIdx = _defaultIndex(cells, activeMonth);
    } else {
      final target = current + delta;
      if (valid.contains(target)) {
        nextIdx = target;
      } else {
        // Clamp to nearest valid cell in the requested direction
        if (delta > 0) {
          nextIdx = valid.firstWhere((i) => i >= target, orElse: () => valid.last);
        } else {
          nextIdx = valid.lastWhere((i) => i <= target, orElse: () => valid.first);
        }
      }
    }
    setState(() {
      _selectedIndex = nextIdx;
      _hoveredIndex = null;
    });
    _ensureCellVisible(nextIdx, leftLabelWidth: leftLabelWidth);
  }

  void _jumpToExtreme(
    bool toEnd,
    List<HeatmapCellData> cells,
    int? activeMonth,
    double leftLabelWidth,
  ) {
    final valid = _validCellIndices(cells, activeMonth);
    if (valid.isEmpty) return;
    final nextIdx = toEnd ? _defaultIndex(cells, activeMonth) : valid.first;
    setState(() {
      _selectedIndex = nextIdx;
      _hoveredIndex = null;
    });
    _ensureCellVisible(nextIdx, leftLabelWidth: leftLabelWidth);
  }

  Future<void> _pickDate(
    BuildContext context,
    List<HeatmapCellData> cells,
    int? activeMonth,
    double leftLabelWidth,
  ) async {
    final valid = _validCellIndices(cells, activeMonth);
    if (valid.isEmpty) return;
    final first = cells[valid.first].date;
    final lastCandidate = cells[valid.last].date;
    final last = lastCandidate > _actualToday ? _actualToday : lastCandidate;
    if (first > last) return;

    final initialDate = (() {
      final cur = _selectedIndex != null && _selectedIndex! < cells.length
          ? cells[_selectedIndex!].date
          : _actualToday;
      if (cur < first) return first;
      if (cur > last) return last;
      return cur;
    })();

    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initialDate.year, initialDate.month, initialDate.day),
      firstDate: DateTime(first.year, first.month, first.day),
      lastDate: DateTime(last.year, last.month, last.day),
      locale: const Locale('ru', 'RU'),
    );
    if (picked == null || !mounted) return;
    final target = LocalDate(picked.year, picked.month, picked.day);
    final matchIdx = valid.cast<int?>().firstWhere(
          (i) => i != null && cells[i].date == target,
          orElse: () => null,
        );
    if (matchIdx != null) {
      setState(() {
        _selectedIndex = matchIdx;
        _hoveredIndex = null;
      });
      _ensureCellVisible(matchIdx, leftLabelWidth: leftLabelWidth);
    }
  }

  String _describeCell(HeatmapCellData cell) {
    return HabitAnalyticsEngine.describeHeatmapCell(
      cell,
      isIndividual: widget.isIndividual,
      fallbackUnit: widget.quantUnit,
      referenceToday: _actualToday,
    );
  }

  double _measureLeftLabelWidth(
    TextStyle labelStyle,
    TextScaler textScaler,
  ) {
    var maxW = 0.0;
    for (final row in <int>[0, 2, 4]) {
      final tp = TextPainter(
        text: TextSpan(text: LocalDate.shortWeekdayNames[row], style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      if (tp.width > maxW) maxW = tp.width;
    }
    return math.max(_minLeftLabelWidth, maxW + 6.0);
  }

  double _measureTopLabelHeight(
    TextStyle labelStyle,
    TextScaler textScaler,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: 'Май', style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    return math.max(_minTopLabelHeight, tp.height + 5.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final textScaler = MediaQuery.textScalerOf(context);
    final labelStyle = AppTypography.meta(c).copyWith(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: c.textMuted,
      height: 1.15,
    );
    final leftLabelWidth = _measureLeftLabelWidth(labelStyle, textScaler);
    final topLabelHeight = _measureTopLabelHeight(labelStyle, textScaler);

    final weeks = _weeksCount;
    final activeMonth = _months == 1 ? _calendarMonth.month : null;
    final cells = _months == 1
        ? widget.monthCellsBuilder(_calendarMonth)
        : widget.cellsBuilder(weeks);

    // Clamp stale indices if cells shrank
    final safeHovered = (_hoveredIndex != null && _hoveredIndex! < cells.length)
        ? _hoveredIndex
        : null;
    final safeSelected =
        (_selectedIndex != null && _selectedIndex! < cells.length)
            ? _selectedIndex
            : null;
    final activeIndex = safeHovered ?? safeSelected;
    final activeCell = activeIndex != null ? cells[activeIndex] : null;
    final fallbackCell = cells.isNotEmpty
        ? cells[_defaultIndex(cells, activeMonth)]
        : null;
    final readoutCell = activeCell ?? (isMobile ? fallbackCell : null);

    const step = _cellSize + _cellGap;
    final canvasWidth = leftLabelWidth + weeks * step + 2;
    final canvasHeight = topLabelHeight + 7 * step + 2;

    final legendRow = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          'Меньше',
          style: AppTypography.meta(c).copyWith(
            fontSize: 10.5,
            color: c.textSecondary,
          ),
        ),
        const SizedBox(width: 2),
        for (var lvl = 0; lvl < c.heatmapLevels.length; lvl++)
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: c.heatmapLevels[lvl],
              borderRadius: BorderRadius.circular(2.5),
              border: lvl == 0
                  ? Border.all(color: c.heatmapEmptyBorder, width: 1)
                  : null,
            ),
          ),
        const SizedBox(width: 2),
        Text(
          'Больше',
          style: AppTypography.meta(c).copyWith(
            fontSize: 10.5,
            color: c.textSecondary,
          ),
        ),
      ],
    );

    final chartArea = FocusableActionDetector(
      onShowFocusHighlight: (v) {
        if (_chartFocused != v) setState(() => _chartFocused = v);
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowUp): _MoveHeatmapIntent(-1),
        SingleActivator(LogicalKeyboardKey.arrowDown): _MoveHeatmapIntent(1),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveHeatmapIntent(-7),
        SingleActivator(LogicalKeyboardKey.arrowRight): _MoveHeatmapIntent(7),
        SingleActivator(LogicalKeyboardKey.home): _JumpHeatmapIntent(false),
        SingleActivator(LogicalKeyboardKey.end): _JumpHeatmapIntent(true),
        SingleActivator(LogicalKeyboardKey.escape): _ClearHeatmapIntent(),
      },
      actions: <Type, Action<Intent>>{
        _MoveHeatmapIntent: CallbackAction<_MoveHeatmapIntent>(
          onInvoke: (intent) {
            _stepSelection(intent.delta, cells, activeMonth, leftLabelWidth);
            return null;
          },
        ),
        _JumpHeatmapIntent: CallbackAction<_JumpHeatmapIntent>(
          onInvoke: (intent) {
            _jumpToExtreme(intent.toEnd, cells, activeMonth, leftLabelWidth);
            return null;
          },
        ),
        _ClearHeatmapIntent: CallbackAction<_ClearHeatmapIntent>(
          onInvoke: (_) {
            if (_selectedIndex != null || _hoveredIndex != null) {
              setState(() {
                _selectedIndex = null;
                _hoveredIndex = null;
              });
            }
            return null;
          },
        ),
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusHeatmap + 2),
          border: _chartFocused && activeIndex == null
              ? Border.all(color: c.accentPrimary, width: 1.5)
              : Border.all(color: Colors.transparent, width: 1.5),
        ),
        child: Scrollbar(
          controller: _scrollController,
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            child: MouseRegion(
              onHover: (ev) {
                final idx = _hitTestCell(
                  ev.localPosition,
                  weeks: weeks,
                  cells: cells,
                  leftLabelWidth: leftLabelWidth,
                  topLabelHeight: topLabelHeight,
                  activeMonth: activeMonth,
                );
                if (idx != _hoveredIndex) {
                  setState(() => _hoveredIndex = idx);
                }
              },
              onExit: (_) {
                if (_hoveredIndex != null) {
                  setState(() => _hoveredIndex = null);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  final idx = _hitTestCell(
                    details.localPosition,
                    weeks: weeks,
                    cells: cells,
                    leftLabelWidth: leftLabelWidth,
                    topLabelHeight: topLabelHeight,
                    activeMonth: activeMonth,
                  );
                  if (idx != null) {
                    setState(() {
                      _selectedIndex = (_selectedIndex == idx) ? null : idx;
                      _hoveredIndex = null;
                    });
                  }
                },
                child: Builder(
                  builder: (_) {
                    final validIndices = _validCellIndices(cells, activeMonth);
                    final semanticsIdx = activeIndex != null &&
                            validIndices.contains(activeIndex)
                        ? activeIndex
                        : (cells.isNotEmpty
                            ? _defaultIndex(cells, activeMonth)
                            : null);
                    final posInValid = semanticsIdx != null
                        ? validIndices.indexOf(semanticsIdx)
                        : -1;
                    final prevIdx = posInValid > 0
                        ? validIndices[posInValid - 1]
                        : null;
                    final nextIdx = posInValid >= 0 &&
                            posInValid < validIndices.length - 1
                        ? validIndices[posInValid + 1]
                        : null;
                    final semanticsValue = activeCell != null
                        ? _describeCell(activeCell)
                        : (fallbackCell != null
                            ? _describeCell(fallbackCell)
                            : 'Период: $_months мес');

                    return Semantics(
                      label: '${widget.title}, календарь за $_months мес',
                      value: semanticsValue,
                      increasedValue: nextIdx != null
                          ? _describeCell(cells[nextIdx])
                          : null,
                      decreasedValue: prevIdx != null
                          ? _describeCell(cells[prevIdx])
                          : null,
                      onIncrease: nextIdx != null
                          ? () => _stepSelection(
                              1, cells, activeMonth, leftLabelWidth)
                          : null,
                      onDecrease: prevIdx != null
                          ? () => _stepSelection(
                              -1, cells, activeMonth, leftLabelWidth)
                          : null,
                      child: AnimatedSwitcher(
                        duration: AppSpacing.anim(context),
                        switchInCurve: AppSpacing.animCurve,
                        switchOutCurve: AppSpacing.animCurve,
                        child: RepaintBoundary(
                          key: ValueKey<int>(_periodGeneration),
                          child: CustomPaint(
                            size: Size(canvasWidth, canvasHeight),
                            painter: _HeatmapPainter(
                              cells: cells,
                              weeks: weeks,
                              today: _actualToday,
                              highlightedIndex: activeIndex,
                              showFocusOutline:
                                  _chartFocused || safeSelected != null,
                              colors: c,
                              labelStyle: labelStyle,
                              textScaler: textScaler,
                              cellSize: _cellSize,
                              cellGap: _cellGap,
                              leftLabelWidth: leftLabelWidth,
                              topLabelHeight: topLabelHeight,
                              activeMonth: activeMonth,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(widget.title, style: AppTypography.sectionTitle(c)),
              AppSegmentedControl<int>(
                items: const [
                  (value: 1, label: 'Месяц'),
                  (value: 3, label: '3 мес'),
                  (value: 6, label: '6 мес'),
                  (value: 12, label: 'Год'),
                ],
                selected: _months,
                onChanged: (months) {
                  if (months == _months) return;
                  setState(() {
                    _months = months;
                    _hoveredIndex = null;
                    _selectedIndex = null;
                    _periodGeneration++;
                  });
                  WidgetsBinding.instance
                      .addPostFrameCallback((_) => _scrollToEnd());
                },
              ),
            ],
          ),
          if (widget.error != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: c.semanticDanger,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Не удалось загрузить отметки',
                    style: AppTypography.meta(c).copyWith(color: c.textPrimary),
                  ),
                ),
                if (widget.onRetry != null)
                  AppButton(
                    label: 'Повторить',
                    size: AppButtonSize.sm,
                    variant: AppButtonVariant.ghost,
                    onPressed: widget.onRetry,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (_months == 1) ...<Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Предыдущий месяц',
                  onPressed: () => setState(() {
                    _calendarMonth = _calendarMonth.addMonths(-1);
                    _hoveredIndex = null;
                    _selectedIndex = null;
                    _periodGeneration++;
                  }),
                ),
                const SizedBox(width: 4),
                Text(
                  _calendarMonth.formatMonthYearRussian(),
                  style: AppTypography.meta(c).copyWith(color: c.textPrimary),
                ),
                const SizedBox(width: 4),
                AppIconButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Следующий месяц',
                  onPressed: _calendarMonth < _actualToday.startOfMonth
                      ? () => setState(() {
                            _calendarMonth = _calendarMonth.addMonths(1);
                            _hoveredIndex = null;
                            _selectedIndex = null;
                            _periodGeneration++;
                          })
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          chartArea,
          const SizedBox(height: 10),
          if (isMobile) ...<Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.touchTargetMobile),
              child: Row(
                children: <Widget>[
                  AppIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Предыдущий день',
                    size: AppSpacing.touchTargetMobile,
                    onPressed: () =>
                        _stepSelection(-1, cells, activeMonth, leftLabelWidth),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      readoutCell != null ? _describeCell(readoutCell) : '',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 12,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AppIconButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Следующий день',
                    size: AppSpacing.touchTargetMobile,
                    onPressed: () =>
                        _stepSelection(1, cells, activeMonth, leftLabelWidth),
                  ),
                  AppIconButton(
                    icon: Icons.calendar_today_rounded,
                    tooltip: 'Выбрать дату',
                    size: AppSpacing.touchTargetMobile,
                    iconSize: 18,
                    onPressed: () =>
                        _pickDate(context, cells, activeMonth, leftLabelWidth),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            legendRow,
          ] else
            Row(
              children: <Widget>[
                Expanded(
                  child: activeCell != null
                      ? Text(
                          _describeCell(activeCell),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta(c).copyWith(
                            fontSize: 11.5,
                            color: c.textPrimary,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 12),
                legendRow,
              ],
            ),
        ],
      ),
    );
  }
}

class _MoveHeatmapIntent extends Intent {
  final int delta;
  const _MoveHeatmapIntent(this.delta);
}

class _JumpHeatmapIntent extends Intent {
  final bool toEnd;
  const _JumpHeatmapIntent(this.toEnd);
}

class _ClearHeatmapIntent extends Intent {
  const _ClearHeatmapIntent();
}

class _HeatmapPainter extends CustomPainter {
  final List<HeatmapCellData> cells;
  final int weeks;
  final LocalDate today;
  final int? highlightedIndex;
  final bool showFocusOutline;
  final AppColors colors;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final double cellSize;
  final double cellGap;
  final double leftLabelWidth;
  final double topLabelHeight;
  final int? activeMonth;

  static const List<String> _shortMonths = <String>[
    'Янв',
    'Фев',
    'Мар',
    'Апр',
    'Май',
    'Июн',
    'Июл',
    'Авг',
    'Сен',
    'Окт',
    'Ноя',
    'Дек',
  ];

  const _HeatmapPainter({
    required this.cells,
    required this.weeks,
    required this.today,
    required this.highlightedIndex,
    required this.showFocusOutline,
    required this.colors,
    required this.labelStyle,
    required this.textScaler,
    required this.cellSize,
    required this.cellGap,
    required this.leftLabelWidth,
    required this.topLabelHeight,
    this.activeMonth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final step = cellSize + cellGap;

    // Draw weekday labels (Пн, Ср, Пт)
    for (final row in <int>[0, 2, 4]) {
      final tp = TextPainter(
        text: TextSpan(
          text: LocalDate.shortWeekdayNames[row],
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      tp.paint(
        canvas,
        Offset(0, topLabelHeight + row * step + (cellSize - tp.height) / 2),
      );
    }

    // Draw month labels along top edge, skipping collisions
    if (activeMonth != null) {
      final tp = TextPainter(
        text: TextSpan(text: _shortMonths[activeMonth! - 1], style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      tp.paint(canvas, Offset(leftLabelWidth, 0));
    } else {
      int? lastLabeledMonth;
      var lastRightEdge = -100.0;
      for (var col = 0; col < weeks; col++) {
        final firstCellIdx = col * 7;
        if (firstCellIdx >= cells.length) break;
        final d = cells[firstCellIdx].date;
        if (lastLabeledMonth != d.month && (col == 0 || d.day <= 7)) {
          final x = leftLabelWidth + col * step;
          final tp = TextPainter(
            text: TextSpan(text: _shortMonths[d.month - 1], style: labelStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout();
          if (x >= lastRightEdge + 4.0) {
            tp.paint(canvas, Offset(x, 0));
            lastRightEdge = x + tp.width;
            lastLabeledMonth = d.month;
          }
        }
      }
    }

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final stripePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = colors.semanticDanger;

    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      if (activeMonth != null && cell.date.month != activeMonth) continue;
      final col = i ~/ 7;
      final row = i % 7;
      final rect = Rect.fromLTWH(
        leftLabelWidth + col * step,
        topLabelHeight + row * step,
        cellSize,
        cellSize,
      );
      final rrect = RRect.fromRectAndRadius(
        rect,
        const Radius.circular(AppSpacing.radiusHeatmap),
      );

      final isFuture = cell.isFuture || cell.date > today;
      final isDimmed = isFuture || cell.isUnavailable;

      if (cell.isRelapse) {
        fillPaint.color = colors.semanticDanger.withValues(alpha: 0.45);
        canvas.drawRRect(rrect, fillPaint);
        canvas.save();
        canvas.clipRRect(rrect);
        canvas.drawLine(
          Offset(rect.left + 2, rect.bottom - 2),
          Offset(rect.right - 2, rect.top + 2),
          stripePaint,
        );
        canvas.restore();
      } else if (isDimmed) {
        fillPaint.color = colors.heatmapLevels[0].withValues(alpha: 0.35);
        canvas.drawRRect(rrect, fillPaint);
      } else {
        final lvl = cell.level.clamp(0, colors.heatmapLevels.length - 1);
        fillPaint.color = colors.heatmapLevels[lvl];
        canvas.drawRRect(rrect, fillPaint);
        if (lvl == 0) {
          borderPaint.color = colors.heatmapEmptyBorder;
          canvas.drawRRect(rrect, borderPaint);
        }
      }

      if (highlightedIndex == i) {
        final gapRect = RRect.fromRectAndRadius(
          rect.inflate(1.0),
          const Radius.circular(AppSpacing.radiusHeatmap + 0.75),
        );
        final outerRect = RRect.fromRectAndRadius(
          rect.inflate(showFocusOutline ? 1.75 : 1.5),
          const Radius.circular(AppSpacing.radiusHeatmap + 1.5),
        );
        borderPaint
          ..color = colors.cardSurface
          ..strokeWidth = 1.0;
        canvas.drawRRect(gapRect, borderPaint);
        borderPaint
          ..color = colors.textPrimary
          ..strokeWidth = showFocusOutline ? 1.5 : 1.0;
        canvas.drawRRect(outerRect, borderPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    return oldDelegate.cells != cells ||
        oldDelegate.highlightedIndex != highlightedIndex ||
        oldDelegate.showFocusOutline != showFocusOutline ||
        oldDelegate.weeks != weeks ||
        oldDelegate.today != today ||
        oldDelegate.activeMonth != activeMonth ||
        oldDelegate.colors != colors ||
        oldDelegate.labelStyle != labelStyle ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.leftLabelWidth != leftLabelWidth ||
        oldDelegate.topLabelHeight != topLabelHeight;
  }
}
