import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/habit_analytics.dart';

/// Month-column weekly goal Heatmap for positive `timesPerWeek` habits (§7.3).
///
/// One tile represents one Monday–Sunday week. Months are arranged left-to-right
/// with up to five Monday rows per column (`row = (monday.day - 1) ~/ 7`).
class WeeklyHabitHeatmap extends StatefulWidget {
  final String title;
  final int targetPerWeek;
  final List<WeeklyHeatmapCell> Function(int weeks) cellsBuilder;
  final int initialMonths;
  final String? note;
  final Object? error;
  final VoidCallback? onRetry;

  const WeeklyHabitHeatmap({
    super.key,
    required this.title,
    required this.targetPerWeek,
    required this.cellsBuilder,
    this.initialMonths = 6,
    this.note,
    this.error,
    this.onRetry,
  });

  @override
  State<WeeklyHabitHeatmap> createState() => _WeeklyHabitHeatmapState();
}

class _MonthColumnData {
  final int year;
  final int month;
  final bool showYear;
  final bool hasCurrentWeek;
  final List<({int row, int cellIndex, WeeklyHeatmapCell cell})> entries;

  const _MonthColumnData({
    required this.year,
    required this.month,
    required this.showYear,
    required this.hasCurrentWeek,
    required this.entries,
  });
}

class _WeeklyHabitHeatmapState extends State<WeeklyHabitHeatmap> {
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

  late int _months;
  int? _hoveredIndex;
  int? _pinnedIndex;
  int? _focusedIndex;
  int _periodGeneration = 0;
  final ScrollController _scrollController = ScrollController();
  final Map<LocalDate, FocusNode> _slotFocusNodes = <LocalDate, FocusNode>{};
  final Map<LocalDate, GlobalKey> _slotKeys = <LocalDate, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _months = _normalizeMonths(widget.initialMonths);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void didUpdateWidget(covariant WeeklyHabitHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title ||
        oldWidget.targetPerWeek != widget.targetPerWeek) {
      _hoveredIndex = null;
      _pinnedIndex = null;
      _focusedIndex = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final node in _slotFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  int _normalizeMonths(int m) => switch (m) {
        3 => 3,
        12 => 12,
        _ => 6,
      };

  int get _weeksCount => switch (_months) {
        3 => 13,
        12 => 52,
        _ => 26,
      };

  FocusNode _focusNodeFor(LocalDate start) {
    return _slotFocusNodes.putIfAbsent(
      start,
      () => FocusNode(debugLabel: 'weekly_heatmap_${start.toIsoString()}'),
    );
  }

  GlobalKey _keyFor(LocalDate start) {
    return _slotKeys.putIfAbsent(start, GlobalKey.new);
  }

  void _pruneUnusedSlotState(List<WeeklyHeatmapCell> cells) {
    final activeStarts = {for (final c in cells) c.start};
    final staleFocus = _slotFocusNodes.keys
        .where((d) => !activeStarts.contains(d))
        .toList(growable: false);
    for (final d in staleFocus) {
      _slotFocusNodes.remove(d)?.dispose();
    }
    _slotKeys.removeWhere((d, _) => !activeStarts.contains(d));
  }

  void _scrollToEnd() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  void _focusAndReveal(int index, List<WeeklyHeatmapCell> cells) {
    if (index < 0 || index >= cells.length) return;
    final start = cells[index].start;
    setState(() {
      _focusedIndex = index;
      _pinnedIndex = index;
      _hoveredIndex = null;
    });
    final node = _focusNodeFor(start);
    node.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _slotKeys[start]?.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: Duration.zero,
        );
      }
    });
  }

  List<_MonthColumnData> _groupIntoMonthColumns(List<WeeklyHeatmapCell> cells) {
    final columns = <_MonthColumnData>[];
    int? prevYear;
    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      final y = cell.start.year;
      final m = cell.start.month;
      final row = (cell.start.day - 1) ~/ 7;

      if (columns.isEmpty ||
          columns.last.year != y ||
          columns.last.month != m) {
        final showYear = m == 1 || (prevYear != null && prevYear != y);
        columns.add(
          _MonthColumnData(
            year: y,
            month: m,
            showYear: showYear,
            hasCurrentWeek: cell.isCurrent,
            entries: <({int row, int cellIndex, WeeklyHeatmapCell cell})>[
              (row: row, cellIndex: i, cell: cell),
            ],
          ),
        );
        prevYear = y;
      } else {
        final last = columns.removeLast();
        last.entries.add((row: row, cellIndex: i, cell: cell));
        columns.add(
          _MonthColumnData(
            year: last.year,
            month: last.month,
            showYear: last.showYear,
            hasCurrentWeek: last.hasCurrentWeek || cell.isCurrent,
            entries: last.entries,
          ),
        );
      }
    }
    return columns;
  }

  int? _findVerticalNeighbor(
    int currentIndex,
    int direction,
    List<_MonthColumnData> columns,
  ) {
    for (final col in columns) {
      final pos = col.entries.indexWhere((e) => e.cellIndex == currentIndex);
      if (pos != -1) {
        final nextPos = pos + direction;
        if (nextPos >= 0 && nextPos < col.entries.length) {
          return col.entries[nextPos].cellIndex;
        }
        return null;
      }
    }
    return null;
  }

  double _measureHeaderHeight(
    TextStyle monthStyle,
    TextStyle yearStyle,
    TextScaler textScaler,
    double minHeaderHeight,
  ) {
    final mTp = TextPainter(
      text: TextSpan(text: 'Май', style: monthStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final yTp = TextPainter(
      text: TextSpan(text: '2026', style: yearStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    // Month + underline gap + underline + year line + bottom gap
    return math.max(minHeaderHeight, mTp.height + 5.0 + yTp.height + 6.0);
  }

  double _measureColumnWidth(
    _MonthColumnData col,
    TextStyle monthStyle,
    TextStyle yearStyle,
    TextScaler textScaler,
    double slotWidth,
  ) {
    final mTp = TextPainter(
      text: TextSpan(text: _shortMonths[col.month - 1], style: monthStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    var labelW = mTp.width;
    if (col.showYear) {
      final yTp = TextPainter(
        text: TextSpan(text: '${col.year}', style: yearStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      if (yTp.width > labelW) labelW = yTp.width;
    }
    return math.max(slotWidth, labelW + 8.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final textScaler = MediaQuery.textScalerOf(context);
    final cells = widget.cellsBuilder(_weeksCount);
    _pruneUnusedSlotState(cells);

    final columns = _groupIntoMonthColumns(cells);
    final allUnavailable =
        cells.isEmpty || cells.every((cell) => cell.isUnavailable && cell.done == 0);

    final safeHovered =
        (_hoveredIndex != null && _hoveredIndex! < cells.length)
            ? _hoveredIndex
            : null;
    final safePinned = (_pinnedIndex != null && _pinnedIndex! < cells.length)
        ? _pinnedIndex
        : null;
    final safeFocused =
        (_focusedIndex != null && _focusedIndex! < cells.length)
            ? _focusedIndex
            : null;

    final activeIndex = safeHovered ?? safePinned ?? safeFocused;
    final activeCell = activeIndex != null ? cells[activeIndex] : null;
    final defaultCurrentIdx = cells.isEmpty
        ? null
        : (cells.lastIndexWhere((cell) => cell.isCurrent) >= 0
            ? cells.lastIndexWhere((cell) => cell.isCurrent)
            : cells.length - 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile =
            MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
        final isNarrowHeader = isMobile || constraints.maxWidth < 360;

        final slotWidth = isMobile ? 48.0 : 36.0;
        final slotHeight = isMobile ? 48.0 : 32.0;
        final tileSize = isMobile ? 32.0 : 24.0;
        final minHeaderHeight = isMobile ? 40.0 : 36.0;

        final monthStyle = AppTypography.meta(c).copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: c.textSecondary,
          height: 1.15,
        );
        final yearStyle = AppTypography.tabular(
          AppTypography.meta(c).copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: c.textMuted,
            height: 1.15,
          ),
        );
        final headerHeight = _measureHeaderHeight(
          monthStyle,
          yearStyle,
          textScaler,
          minHeaderHeight,
        );

        final periodSwitcher = AppSegmentedControl<int>(
          expanded: isNarrowHeader,
          items: const [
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
              _pinnedIndex = null;
              _focusedIndex = null;
              _periodGeneration++;
            });
            WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
          },
        );

        final subtitleText =
            HabitAnalyticsEngine.formatTimesPerWeekLabel(widget.targetPerWeek);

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

        final readoutCell = activeCell ??
            ((isMobile && defaultCurrentIdx != null)
                ? cells[defaultCurrentIdx]
                : null);

        return AppSurface(
          level: AppSurfaceLevel.surface2,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (isNarrowHeader) ...<Widget>[
                Text(widget.title, style: AppTypography.sectionTitle(c)),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 10),
                periodSwitcher,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.title,
                            style: AppTypography.sectionTitle(c),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleText,
                            style: AppTypography.meta(c).copyWith(
                              color: c.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    periodSwitcher,
                  ],
                ),
              if (widget.note != null && widget.note!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  widget.note!,
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11,
                    color: c.textMuted,
                  ),
                ),
              ],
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
                        style: AppTypography.meta(c).copyWith(
                          color: c.textPrimary,
                        ),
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
              if (allUnavailable)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Пока нет отметок',
                    textAlign: TextAlign.center,
                    style: AppTypography.meta(c).copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                )
              else
                AnimatedSwitcher(
                  duration: AppSpacing.anim(context),
                  switchInCurve: AppSpacing.animCurve,
                  switchOutCurve: AppSpacing.animCurve,
                  child: Scrollbar(
                    key: ValueKey<int>(_periodGeneration),
                    controller: _scrollController,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (final col in columns)
                            _buildMonthColumn(
                              context: context,
                              c: c,
                              col: col,
                              cells: cells,
                              columns: columns,
                              colWidth: _measureColumnWidth(
                                col,
                                monthStyle,
                                yearStyle,
                                textScaler,
                                slotWidth,
                              ),
                              slotHeight: slotHeight,
                              tileSize: tileSize,
                              headerHeight: headerHeight,
                              monthStyle: monthStyle,
                              yearStyle: yearStyle,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              if (isMobile) ...<Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.touchTargetMobile,
                  ),
                  child: Row(
                    children: <Widget>[
                      AppIconButton(
                        icon: Icons.chevron_left_rounded,
                        tooltip: 'Предыдущая неделя',
                        size: AppSpacing.touchTargetMobile,
                        onPressed: cells.isEmpty
                            ? null
                            : () {
                                final base =
                                    activeIndex ?? defaultCurrentIdx ?? 0;
                                final next = (base - 1).clamp(0, cells.length - 1);
                                _focusAndReveal(next, cells);
                              },
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          readoutCell != null
                              ? HabitAnalyticsEngine.describeWeeklyCell(
                                  readoutCell,
                                )
                              : '',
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
                        tooltip: 'Следующая неделя',
                        size: AppSpacing.touchTargetMobile,
                        onPressed: cells.isEmpty
                            ? null
                            : () {
                                final base =
                                    activeIndex ?? defaultCurrentIdx ?? 0;
                                final next = (base + 1).clamp(0, cells.length - 1);
                                _focusAndReveal(next, cells);
                              },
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
                              HabitAnalyticsEngine.describeWeeklyCell(
                                activeCell,
                              ),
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
      },
    );
  }

  Widget _buildMonthColumn({
    required BuildContext context,
    required AppColors c,
    required _MonthColumnData col,
    required List<WeeklyHeatmapCell> cells,
    required List<_MonthColumnData> columns,
    required double colWidth,
    required double slotHeight,
    required double tileSize,
    required double headerHeight,
    required TextStyle monthStyle,
    required TextStyle yearStyle,
  }) {
    final entriesByRow = <int, ({int row, int cellIndex, WeeklyHeatmapCell cell})>{
      for (final e in col.entries) e.row: e,
    };

    return SizedBox(
      width: colWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            height: headerHeight,
            width: colWidth,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (col.showYear)
                  Text(
                    '${col.year}',
                    maxLines: 1,
                    softWrap: false,
                    style: yearStyle,
                  ),
                const SizedBox(height: 1),
                Text(
                  _shortMonths[col.month - 1],
                  maxLines: 1,
                  softWrap: false,
                  style: col.hasCurrentWeek
                      ? monthStyle.copyWith(color: c.textPrimary)
                      : monthStyle,
                ),
                const SizedBox(height: 3),
                Container(
                  width: col.hasCurrentWeek ? math.min(20.0, colWidth - 8) : 0,
                  height: 2,
                  decoration: BoxDecoration(
                    color: col.hasCurrentWeek
                        ? c.borderStrong
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
          for (var row = 0; row < 5; row++)
            if (entriesByRow.containsKey(row))
              _WeeklySlot(
                key: _keyFor(entriesByRow[row]!.cell.start),
                focusNode: _focusNodeFor(entriesByRow[row]!.cell.start),
                cell: entriesByRow[row]!.cell,
                slotWidth: colWidth,
                slotHeight: slotHeight,
                tileSize: tileSize,
                isPinned: _pinnedIndex == entriesByRow[row]!.cellIndex,
                isFocused: _focusedIndex == entriesByRow[row]!.cellIndex,
                onHoverChanged: (hovering) {
                  final idx = entriesByRow[row]!.cellIndex;
                  if (hovering) {
                    if (_hoveredIndex != idx) {
                      setState(() => _hoveredIndex = idx);
                    }
                  } else if (_hoveredIndex == idx) {
                    setState(() => _hoveredIndex = null);
                  }
                },
                onFocusChanged: (focused) {
                  final idx = entriesByRow[row]!.cellIndex;
                  if (focused) {
                    if (_focusedIndex != idx) {
                      setState(() => _focusedIndex = idx);
                    }
                  } else if (_focusedIndex == idx) {
                    setState(() => _focusedIndex = null);
                  }
                },
                onTap: () {
                  final idx = entriesByRow[row]!.cellIndex;
                  setState(() {
                    _pinnedIndex = (_pinnedIndex == idx) ? null : idx;
                    _hoveredIndex = null;
                  });
                },
                onDismiss: () {
                  setState(() {
                    _pinnedIndex = null;
                    _hoveredIndex = null;
                  });
                },
                onMoveHorizontal: (delta) {
                  final next = (entriesByRow[row]!.cellIndex + delta)
                      .clamp(0, cells.length - 1);
                  if (next != entriesByRow[row]!.cellIndex) {
                    _focusAndReveal(next, cells);
                  }
                },
                onMoveVertical: (dir) {
                  final next = _findVerticalNeighbor(
                    entriesByRow[row]!.cellIndex,
                    dir,
                    columns,
                  );
                  if (next != null) {
                    _focusAndReveal(next, cells);
                  }
                },
                onJumpExtreme: (toEnd) {
                  if (cells.isEmpty) return;
                  _focusAndReveal(toEnd ? cells.length - 1 : 0, cells);
                },
              )
            else
              SizedBox(width: colWidth, height: slotHeight),
        ],
      ),
    );
  }
}

class _WeeklySlot extends StatelessWidget {
  final FocusNode focusNode;
  final WeeklyHeatmapCell cell;
  final double slotWidth;
  final double slotHeight;
  final double tileSize;
  final bool isPinned;
  final bool isFocused;
  final ValueChanged<bool> onHoverChanged;
  final ValueChanged<bool> onFocusChanged;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final ValueChanged<int> onMoveHorizontal;
  final ValueChanged<int> onMoveVertical;
  final ValueChanged<bool> onJumpExtreme;

  const _WeeklySlot({
    super.key,
    required this.focusNode,
    required this.cell,
    required this.slotWidth,
    required this.slotHeight,
    required this.tileSize,
    required this.isPinned,
    required this.isFocused,
    required this.onHoverChanged,
    required this.onFocusChanged,
    required this.onTap,
    required this.onDismiss,
    required this.onMoveHorizontal,
    required this.onMoveVertical,
    required this.onJumpExtreme,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tooltipText = HabitAnalyticsEngine.describeWeeklyCell(cell);
    final semanticsLabel = HabitAnalyticsEngine.describeWeeklyCell(
      cell,
      includeCurrentSuffix: true,
    );

    final Color fillColor;
    Color? tileBorderColor;
    if (cell.isUnavailable) {
      fillColor = c.heatmapLevels[0].withValues(alpha: 0.35);
      tileBorderColor = null;
    } else {
      final lvl = cell.level.clamp(0, c.heatmapLevels.length - 1);
      fillColor = c.heatmapLevels[lvl];
      tileBorderColor = lvl == 0 ? c.heatmapEmptyBorder : null;
    }

    final tile = CustomPaint(
      size: Size.square(tileSize),
      painter: _WeeklyTilePainter(
        fillColor: fillColor,
        emptyBorderColor: tileBorderColor,
        isCurrent: cell.isCurrent,
        isHighlighted: isFocused || isPinned,
        surfaceColor: c.cardSurface,
        currentOutlineColor: c.borderStrong,
        focusOutlineColor: c.textPrimary,
      ),
    );

    return Semantics(
      button: true,
      selected: isPinned,
      label: semanticsLabel,
      child: Tooltip(
        message: tooltipText,
        waitDuration: const Duration(milliseconds: 220),
        child: FocusableActionDetector(
          focusNode: focusNode,
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: onHoverChanged,
          onShowFocusHighlight: onFocusChanged,
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.arrowLeft): _WeeklyMoveH(-1),
            SingleActivator(LogicalKeyboardKey.arrowRight): _WeeklyMoveH(1),
            SingleActivator(LogicalKeyboardKey.arrowUp): _WeeklyMoveV(-1),
            SingleActivator(LogicalKeyboardKey.arrowDown): _WeeklyMoveV(1),
            SingleActivator(LogicalKeyboardKey.home): _WeeklyJump(false),
            SingleActivator(LogicalKeyboardKey.end): _WeeklyJump(true),
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.escape): _WeeklyDismiss(),
          },
          actions: <Type, Action<Intent>>{
            _WeeklyMoveH: CallbackAction<_WeeklyMoveH>(
              onInvoke: (intent) {
                onMoveHorizontal(intent.delta);
                return null;
              },
            ),
            _WeeklyMoveV: CallbackAction<_WeeklyMoveV>(
              onInvoke: (intent) {
                onMoveVertical(intent.direction);
                return null;
              },
            ),
            _WeeklyJump: CallbackAction<_WeeklyJump>(
              onInvoke: (intent) {
                onJumpExtreme(intent.toEnd);
                return null;
              },
            ),
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                onTap();
                return null;
              },
            ),
            _WeeklyDismiss: CallbackAction<_WeeklyDismiss>(
              onInvoke: (_) {
                onDismiss();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: slotWidth,
              height: slotHeight,
              child: Center(child: tile),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyMoveH extends Intent {
  final int delta;
  const _WeeklyMoveH(this.delta);
}

class _WeeklyMoveV extends Intent {
  final int direction;
  const _WeeklyMoveV(this.direction);
}

class _WeeklyJump extends Intent {
  final bool toEnd;
  const _WeeklyJump(this.toEnd);
}

class _WeeklyDismiss extends Intent {
  const _WeeklyDismiss();
}

class _WeeklyTilePainter extends CustomPainter {
  final Color fillColor;
  final Color? emptyBorderColor;
  final bool isCurrent;
  final bool isHighlighted;
  final Color surfaceColor;
  final Color currentOutlineColor;
  final Color focusOutlineColor;

  const _WeeklyTilePainter({
    required this.fillColor,
    required this.emptyBorderColor,
    required this.isCurrent,
    required this.isHighlighted,
    required this.surfaceColor,
    required this.currentOutlineColor,
    required this.focusOutlineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final baseRRect = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(AppSpacing.radiusHeatmap),
    );

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = fillColor;
    canvas.drawRRect(baseRRect, fillPaint);

    if (emptyBorderColor != null) {
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = emptyBorderColor!;
      canvas.drawRRect(baseRRect.deflate(0.5), borderPaint);
    }

    // Current week marker: 1px borderStrong outline with 2px surface gap.
    if (isCurrent) {
      final gapPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = surfaceColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(1.0),
          const Radius.circular(AppSpacing.radiusHeatmap + 1.0),
        ),
        gapPaint,
      );
      final currentPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = currentOutlineColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(2.5),
          const Radius.circular(AppSpacing.radiusHeatmap + 2.5),
        ),
        currentPaint,
      );
    }

    // Focus/selected marker: 2px textPrimary outline with contrasting surface gap.
    if (isHighlighted) {
      final focusInflate = isCurrent ? 5.5 : 2.5;
      final gapPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = surfaceColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(focusInflate - 1.5),
          Radius.circular(AppSpacing.radiusHeatmap + focusInflate - 1.5),
        ),
        gapPaint,
      );
      final focusPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = focusOutlineColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(focusInflate),
          Radius.circular(AppSpacing.radiusHeatmap + focusInflate),
        ),
        focusPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyTilePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.emptyBorderColor != emptyBorderColor ||
        oldDelegate.isCurrent != isCurrent ||
        oldDelegate.isHighlighted != isHighlighted ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.currentOutlineColor != currentOutlineColor ||
        oldDelegate.focusOutlineColor != focusOutlineColor;
  }
}
