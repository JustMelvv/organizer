import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/habit_analytics.dart';

/// Minimalist 12-week adherence trend chart (bars + smooth line) in Pure Black / Graphite style.
class HabitTrendChart extends StatefulWidget {
  final List<WeeklyTrendPoint> points;
  final String title;
  final Color? accentColor;

  const HabitTrendChart({
    super.key,
    required this.points,
    this.title = 'Динамика за 12 недель',
    this.accentColor,
  });

  @override
  State<HabitTrendChart> createState() => _HabitTrendChartState();
}

class _HabitTrendChartState extends State<HabitTrendChart> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lineColor = widget.accentColor ?? c.accentPrimary;
    final selected = (_hoveredIndex != null && _hoveredIndex! < widget.points.length)
        ? widget.points[_hoveredIndex!]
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
              Text(
                selected != null
                    ? 'Нед. от ${selected.weekStart.formatShortRussian()}: ${selected.percent}% (${selected.completed}/${selected.due})'
                    : (widget.points.isNotEmpty
                        ? 'Текущая: ${widget.points.last.percent}%'
                        : '—'),
                style: AppTypography.meta(c).copyWith(
                  color: selected != null ? c.textPrimary : c.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 120,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                int? indexAt(Offset pos) {
                  if (widget.points.isEmpty || width <= 0) return null;
                  final step = width / widget.points.length;
                  return (pos.dx / step)
                      .floor()
                      .clamp(0, widget.points.length - 1);
                }

                return MouseRegion(
                  onHover: (ev) {
                    final idx = indexAt(ev.localPosition);
                    if (idx != _hoveredIndex) {
                      setState(() => _hoveredIndex = idx);
                    }
                  },
                  onExit: (_) => setState(() => _hoveredIndex = null),
                  child: GestureDetector(
                    onTapDown: (d) =>
                        setState(() => _hoveredIndex = indexAt(d.localPosition)),
                    child: Semantics(
                      label: '${widget.title}, график динамики за 12 недель',
                      value: selected != null
                          ? 'Неделя от ${selected.weekStart.formatShortRussian()}: ${selected.percent}% (${selected.completed} из ${selected.due})'
                          : (widget.points.isNotEmpty
                              ? 'Текущая неделя: ${widget.points.last.percent}%'
                              : 'Нет данных'),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size(width, 120),
                          painter: _TrendPainter(
                            points: widget.points,
                            hoveredIndex: _hoveredIndex,
                            colors: c,
                            lineColor: lineColor,
                          ),
                        ),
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
  }
}

class _TrendPainter extends CustomPainter {
  final List<WeeklyTrendPoint> points;
  final int? hoveredIndex;
  final AppColors colors;
  final Color lineColor;

  const _TrendPainter({
    required this.points,
    required this.hoveredIndex,
    required this.colors,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const topPad = 8.0;
    const bottomPad = 18.0;
    final chartHeight = math.max(10.0, size.height - topPad - bottomPad);
    final step = size.width / points.length;

    // Subtle baseline & 50%/100% guides
    final guidePaint = Paint()
      ..color = colors.borderSubtle.withValues(alpha: 0.55)
      ..strokeWidth = 1.0;
    for (final ratio in <double>[0.0, 0.5, 1.0]) {
      final y = topPad + chartHeight * (1.0 - ratio);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guidePaint);
    }

    final barPaint = Paint()..style = PaintingStyle.fill;
    final linePoints = <Offset>[];
    final barWidth = math.min(18.0, step * 0.48);

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final cx = step * i + step / 2;
      final clamped = pt.rate.clamp(0.0, 1.0);
      final y = topPad + chartHeight * (1.0 - clamped);
      linePoints.add(Offset(cx, y));

      final barHeight = math.max(2.0, chartHeight * clamped);
      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - barWidth / 2,
          topPad + chartHeight - barHeight,
          barWidth,
          barHeight,
        ),
        const Radius.circular(4),
      );
      barPaint.color = hoveredIndex == i
          ? lineColor.withValues(alpha: 0.35)
          : lineColor.withValues(alpha: 0.14);
      canvas.drawRRect(barRect, barPaint);
    }

    // Smooth curve connecting weekly points
    if (linePoints.length >= 2) {
      final path = Path()..moveTo(linePoints.first.dx, linePoints.first.dy);
      for (var i = 0; i < linePoints.length - 1; i++) {
        final p0 = linePoints[i];
        final p1 = linePoints[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      final strokePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 1.75
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, strokePaint);
    }

    // Nodes & start/end week labels
    final dotPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < linePoints.length; i++) {
      final isHovered = hoveredIndex == i;
      dotPaint.color = isHovered ? colors.textPrimary : lineColor;
      canvas.drawCircle(linePoints[i], isHovered ? 4.0 : 2.5, dotPaint);
    }

    final labelStyle = TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: 10,
      fontWeight: FontWeight.w500,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: colors.textMuted,
    );
    for (final idx in <int>[0, points.length - 1]) {
      final tp = TextPainter(
        text: TextSpan(
          text: points[idx].weekStart.formatShortRussian(),
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = idx == 0 ? 0.0 : size.width - tp.width;
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.colors != colors;
  }
}
