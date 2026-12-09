import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/health_analytics.dart';

/// Custom dual-overlay chart showing daily habit adherence % (bars) and a
/// selected health metric (smooth curve) in Pure Black + Graphite style.
class HealthCorrelationChart extends StatefulWidget {
  final List<HealthDailyPoint> points;
  final HealthMetricKind metricKind;

  const HealthCorrelationChart({
    super.key,
    required this.points,
    required this.metricKind,
  });

  @override
  State<HealthCorrelationChart> createState() => _HealthCorrelationChartState();
}

class _HealthCorrelationChartState extends State<HealthCorrelationChart> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = (_hoveredIndex != null && _hoveredIndex! < widget.points.length)
        ? widget.points[_hoveredIndex!]
        : null;

    String? inspectionText;
    if (selected != null) {
      final metricVal = selected.metricValue(widget.metricKind);
      final metricStr = metricVal == null
          ? 'нет данных'
          : switch (widget.metricKind) {
              HealthMetricKind.sleepHours => '${metricVal.toStringAsFixed(1)} ч',
              HealthMetricKind.weightKg => '${metricVal.toStringAsFixed(1)} кг',
              HealthMetricKind.energy ||
              HealthMetricKind.mood =>
                '${metricVal.toInt()}/5',
            };
      final habitStr = selected.habitCompletionRatio != null
          ? '${(selected.habitCompletionRatio! * 100).round()}%'
          : '—';
      inspectionText =
          '${selected.date.formatShortRussian()} · ${widget.metricKind.label}: $metricStr · Привычки: $habitStr';
    }

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '${widget.metricKind.label} и выполнение привычек',
                style: AppTypography.sectionTitle(c).copyWith(
                  color: c.textPrimary,
                ),
              ),
              if (inspectionText != null)
                Text(
                  inspectionText,
                  style: AppTypography.meta(c).copyWith(
                    color: c.textPrimary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 156,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                int? indexAt(Offset pos) {
                  if (widget.points.isEmpty || width <= 0) return null;
                  const plotLeft = _CorrelationPainter.leftAxisWidth;
                  final plotWidth = math.max(
                    24.0,
                    width -
                        _CorrelationPainter.leftAxisWidth -
                        _CorrelationPainter.rightAxisWidth,
                  );
                  final localX = pos.dx - plotLeft;
                  if (localX < 0 || localX > plotWidth) return null;
                  final step = plotWidth / widget.points.length;
                  return (localX / step)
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
                      label:
                          '${widget.metricKind.label} и выполнение привычек за ${widget.points.length} дней',
                      value: inspectionText ?? 'График сопоставления',
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size(width, 156),
                          painter: _CorrelationPainter(
                            points: widget.points,
                            metricKind: widget.metricKind,
                            hoveredIndex: _hoveredIndex,
                            colors: c,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: c.semanticSuccess.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('Привычки дня (%)', style: AppTypography.meta(c)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 12,
                    height: 2,
                    color: c.accentPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(widget.metricKind.label, style: AppTypography.meta(c)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CorrelationPainter extends CustomPainter {
  static const double leftAxisWidth = 34.0;
  static const double rightAxisWidth = 36.0;

  final List<HealthDailyPoint> points;
  final HealthMetricKind metricKind;
  final int? hoveredIndex;
  final AppColors colors;

  const _CorrelationPainter({
    required this.points,
    required this.metricKind,
    required this.hoveredIndex,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const topPad = 12.0;
    const bottomPad = 20.0;
    const plotLeft = leftAxisWidth;
    final plotWidth =
        math.max(24.0, size.width - leftAxisWidth - rightAxisWidth);
    final chartHeight = math.max(12.0, size.height - topPad - bottomPad);
    final step = plotWidth / points.length;

    // 1px horizontal guides
    final guidePaint = Paint()
      ..color = colors.borderSubtle.withValues(alpha: 0.55)
      ..strokeWidth = 1.0;
    for (final ratio in <double>[0.0, 0.5, 1.0]) {
      final y = topPad + chartHeight * (1.0 - ratio);
      canvas.drawLine(
        Offset(plotLeft, y),
        Offset(plotLeft + plotWidth, y),
        guidePaint,
      );
    }

    // Habit completion bars
    final barPaint = Paint()..style = PaintingStyle.fill;
    final barWidth = math.max(2.0, math.min(12.0, step * 0.52));
    for (var i = 0; i < points.length; i++) {
      final ratio = points[i].habitCompletionRatio;
      if (ratio == null) continue;
      final cx = plotLeft + step * i + step / 2;
      final h = math.max(2.0, chartHeight * ratio.clamp(0.0, 1.0));
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          cx - barWidth / 2,
          topPad + chartHeight - h,
          barWidth,
          h,
        ),
        const Radius.circular(3),
      );
      barPaint.color = hoveredIndex == i
          ? colors.semanticSuccess.withValues(alpha: 0.45)
          : colors.semanticSuccess.withValues(alpha: 0.16);
      canvas.drawRRect(rect, barPaint);
    }

    // Determine Y bounds for selected metric
    final values = <double>[
      for (final pt in points)
        if (pt.metricValue(metricKind) != null) pt.metricValue(metricKind)!,
    ];

    double minY;
    double maxY;
    switch (metricKind) {
      case HealthMetricKind.sleepHours:
        minY = 4.0;
        maxY = 10.0;
      case HealthMetricKind.energy:
      case HealthMetricKind.mood:
        minY = 1.0;
        maxY = 5.0;
      case HealthMetricKind.weightKg:
        if (values.isEmpty) {
          minY = 60.0;
          maxY = 80.0;
        } else {
          final low = values.reduce(math.min);
          final high = values.reduce(math.max);
          final pad = math.max(1.0, (high - low) * 0.25);
          minY = low - pad;
          maxY = high + pad;
        }
    }
    final spanY = math.max(0.1, maxY - minY);

    // Line segments connecting non-null metric points
    final linePaint = Paint()
      ..color = colors.accentPrimary
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()..style = PaintingStyle.fill;
    final path = Path();
    Offset? prev;
    final drawnPoints = <(int, Offset)>[];

    for (var i = 0; i < points.length; i++) {
      final v = points[i].metricValue(metricKind);
      if (v == null) {
        prev = null;
        continue;
      }
      final cx = plotLeft + step * i + step / 2;
      final norm = ((v - minY) / spanY).clamp(0.0, 1.0);
      final y = topPad + chartHeight * (1.0 - norm);
      final pt = Offset(cx, y);
      drawnPoints.add((i, pt));
      if (prev == null) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        final midX = (prev.dx + pt.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, pt.dy, pt.dx, pt.dy);
      }
      prev = pt;
    }

    if (drawnPoints.length >= 2) {
      canvas.drawPath(path, linePaint);
    }

    for (final item in drawnPoints) {
      final isHovered = hoveredIndex == item.$1;
      dotPaint.color = isHovered ? colors.textPrimary : colors.accentPrimary;
      canvas.drawCircle(item.$2, isHovered ? 4.2 : 2.6, dotPaint);
    }

    // Left (habits %) and right (metric with units) Y-axis labels
    final labelStyle = TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: 10,
      fontWeight: FontWeight.w500,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: colors.textMuted,
    );
    String fmtRight(double v) => switch (metricKind) {
          HealthMetricKind.sleepHours =>
            '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(1)} ч',
          HealthMetricKind.weightKg => '${v.toStringAsFixed(0)} кг',
          HealthMetricKind.energy || HealthMetricKind.mood => '${v.toInt()}',
        };
    for (final ratio in <double>[0.0, 0.5, 1.0]) {
      final y = topPad + chartHeight * (1.0 - ratio);
      final leftTp = TextPainter(
        text: TextSpan(text: '${(ratio * 100).round()}%', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      leftTp.paint(
        canvas,
        Offset(leftAxisWidth - leftTp.width - 4, y - leftTp.height / 2),
      );
      final rightVal = minY + spanY * ratio;
      final rightTp = TextPainter(
        text: TextSpan(text: fmtRight(rightVal), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      rightTp.paint(
        canvas,
        Offset(plotLeft + plotWidth + 4, y - rightTp.height / 2),
      );
    }

    // Start & end date labels
    for (final idx in <int>[0, points.length - 1]) {
      final tp = TextPainter(
        text: TextSpan(
          text: points[idx].date.formatShortRussian(),
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = idx == 0 ? plotLeft : plotLeft + plotWidth - tp.width;
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _CorrelationPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.metricKind != metricKind ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.colors != colors;
  }
}
