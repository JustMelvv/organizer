import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/habit_analytics.dart';

/// CustomPainter GitHub-style Heatmap (3–12 months, 4px cell radius, 5 intensity levels).
class HabitHeatmapWidget extends StatefulWidget {
  final List<HeatmapCellData> Function(int weeks) cellsBuilder;
  final String title;
  final int initialMonths;
  final bool isIndividual;
  final String? quantUnit;

  const HabitHeatmapWidget({
    super.key,
    required this.cellsBuilder,
    required this.title,
    this.initialMonths = 6,
    this.isIndividual = false,
    this.quantUnit,
  });

  @override
  State<HabitHeatmapWidget> createState() => _HabitHeatmapWidgetState();
}

class _HabitHeatmapWidgetState extends State<HabitHeatmapWidget> {
  late int _months;
  int? _hoveredIndex;
  final ScrollController _scrollController = ScrollController();

  static const double _cellSize = 13.0;
  static const double _cellGap = 3.0;
  static const double _leftLabelWidth = 24.0;
  static const double _topLabelHeight = 18.0;

  @override
  void initState() {
    super.initState();
    _months = widget.initialMonths;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  int get _weeksCount => switch (_months) {
        3 => 13,
        6 => 26,
        _ => 52,
      };

  int? _hitTestCell(Offset localPos, int weeks, int cellCount) {
    final dx = localPos.dx - _leftLabelWidth;
    final dy = localPos.dy - _topLabelHeight;
    if (dx < 0 || dy < 0) return null;
    final step = _cellSize + _cellGap;
    final col = (dx / step).floor();
    final row = (dy / step).floor();
    if (col < 0 || col >= weeks || row < 0 || row >= 7) return null;
    if ((dx % step) > _cellSize || (dy % step) > _cellSize) return null;
    final idx = col * 7 + row;
    if (idx < 0 || idx >= cellCount) return null;
    return idx;
  }

  String _describeCell(HeatmapCellData cell) {
    final dateStr = cell.date.formatDayMonthRussian();
    if (cell.isRelapse) {
      return '$dateStr · Срыв';
    }
    if (widget.isIndividual) {
      if (cell.quantValue != null) {
        final v = cell.quantValue!;
        final valStr =
            v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
        final unit = widget.quantUnit != null && widget.quantUnit!.isNotEmpty
            ? ' ${widget.quantUnit}'
            : '';
        return '$dateStr · $valStr$unit (${(cell.ratio * 100).round()}%)';
      }
      if (cell.completedCount > 0) return '$dateStr · Выполнено';
      return '$dateStr · Нет отметки';
    }
    if (cell.totalDueCount == 0) return '$dateStr · Нет привычек';
    final pct = (cell.ratio * 100).round();
    return '$dateStr · ${cell.completedCount}/${cell.totalDueCount} ($pct%)';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final weeks = _weeksCount;
    final cells = widget.cellsBuilder(weeks);
    final step = _cellSize + _cellGap;
    final canvasWidth = _leftLabelWidth + weeks * step;
    final canvasHeight = _topLabelHeight + 7 * step;
    final hoveredCell = (_hoveredIndex != null && _hoveredIndex! < cells.length)
        ? cells[_hoveredIndex!]
        : null;

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  widget.title,
                  style: AppTypography.sectionTitle(c).copyWith(
                    color: c.textPrimary,
                  ),
                ),
              ),
              for (final m in <int>[3, 6, 12]) ...<Widget>[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _months = m;
                      _hoveredIndex = null;
                    });
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _scrollToEnd());
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: _months == m ? c.selectedSurface : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color:
                            _months == m ? c.borderStrong : c.borderSubtle,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '$m мес',
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 11,
                        color:
                            _months == m ? c.textPrimary : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Scrollbar(
            controller: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: MouseRegion(
                onHover: (ev) {
                  final idx = _hitTestCell(ev.localPosition, weeks, cells.length);
                  if (idx != _hoveredIndex) {
                    setState(() => _hoveredIndex = idx);
                  }
                },
                onExit: (_) => setState(() => _hoveredIndex = null),
                child: GestureDetector(
                  onTapDown: (details) {
                    final idx = _hitTestCell(
                      details.localPosition,
                      weeks,
                      cells.length,
                    );
                    setState(() => _hoveredIndex = idx);
                  },
                  child: Semantics(
                    label: '${widget.title}, календарь за $_months месяцев',
                    value: hoveredCell != null
                        ? _describeCell(hoveredCell)
                        : 'Период: $_months мес',
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(canvasWidth, canvasHeight),
                        painter: _HeatmapPainter(
                          cells: cells,
                          weeks: weeks,
                          today: LocalDate.today(),
                          hoveredIndex: _hoveredIndex,
                          colors: c,
                          cellSize: _cellSize,
                          cellGap: _cellGap,
                          leftLabelWidth: _leftLabelWidth,
                          topLabelHeight: _topLabelHeight,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: hoveredCell != null
                    ? Text(
                        _describeCell(hoveredCell),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11.5,
                          color: c.textPrimary,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 8),
              Text('Меньше', style: AppTypography.meta(c).copyWith(fontSize: 10.5)),
              const SizedBox(width: 5),
              for (var lvl = 0; lvl < c.heatmapLevels.length; lvl++) ...<Widget>[
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(
                    color: c.heatmapLevels[lvl],
                    borderRadius: BorderRadius.circular(2.5),
                    border: lvl == 0
                        ? Border.all(color: c.heatmapEmptyBorder, width: 1)
                        : null,
                  ),
                ),
              ],
              const SizedBox(width: 3),
              Text('Больше', style: AppTypography.meta(c).copyWith(fontSize: 10.5)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  final List<HeatmapCellData> cells;
  final int weeks;
  final LocalDate today;
  final int? hoveredIndex;
  final AppColors colors;
  final double cellSize;
  final double cellGap;
  final double leftLabelWidth;
  final double topLabelHeight;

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
    required this.hoveredIndex,
    required this.colors,
    required this.cellSize,
    required this.cellGap,
    required this.leftLabelWidth,
    required this.topLabelHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final step = cellSize + cellGap;
    final textStyle = TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: colors.textMuted,
    );

    // Draw weekday labels (Пн, Ср, Пт)
    for (final row in <int>[0, 2, 4]) {
      final tp = TextPainter(
        text: TextSpan(text: LocalDate.shortWeekdayNames[row], style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(0, topLabelHeight + row * step + (cellSize - tp.height) / 2),
      );
    }

    // Draw month labels along top edge
    int? lastLabeledMonth;
    for (var col = 0; col < weeks; col++) {
      final firstCellIdx = col * 7;
      if (firstCellIdx >= cells.length) break;
      final d = cells[firstCellIdx].date;
      if (lastLabeledMonth != d.month && (col == 0 || d.day <= 7)) {
        lastLabeledMonth = d.month;
        final tp = TextPainter(
          text: TextSpan(text: _shortMonths[d.month - 1], style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(leftLabelWidth + col * step, 0));
      }
    }

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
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

      final isFuture = cell.date > today;
      if (isFuture) {
        fillPaint.color = colors.heatmapLevels[0].withValues(alpha: 0.35);
        canvas.drawRRect(rrect, fillPaint);
        continue;
      }

      if (cell.isRelapse) {
        fillPaint.color = colors.semanticDanger.withValues(alpha: 0.45);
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

      if (hoveredIndex == i) {
        borderPaint.color = colors.textPrimary;
        canvas.drawRRect(rrect, borderPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    return oldDelegate.cells != cells ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.weeks != weeks ||
        oldDelegate.colors != colors;
  }
}
