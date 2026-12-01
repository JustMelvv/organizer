import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

/// Custom geometric vector flame icon (replaces emoji flame).
class StreakFlameIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const StreakFlameIcon({
    super.key,
    this.size = 13,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolvedColor = color ?? (c.isLight ? c.textPrimary : Colors.white);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StreakFlamePainter(color: resolvedColor),
      ),
    );
  }
}

class _StreakFlamePainter extends CustomPainter {
  final Color color;

  const _StreakFlamePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outer = Path()
      ..moveTo(w * 0.54, h * 0.06)
      ..cubicTo(
        w * 0.54,
        h * 0.24,
        w * 0.85,
        h * 0.37,
        w * 0.85,
        h * 0.62,
      )
      ..cubicTo(
        w * 0.85,
        h * 0.83,
        w * 0.70,
        h * 0.95,
        w * 0.50,
        h * 0.95,
      )
      ..cubicTo(
        w * 0.29,
        h * 0.95,
        w * 0.15,
        h * 0.82,
        w * 0.15,
        h * 0.61,
      )
      ..cubicTo(
        w * 0.15,
        h * 0.45,
        w * 0.24,
        h * 0.34,
        w * 0.31,
        h * 0.26,
      )
      ..cubicTo(
        w * 0.31,
        h * 0.38,
        w * 0.38,
        h * 0.43,
        w * 0.40,
        h * 0.43,
      )
      ..cubicTo(
        w * 0.37,
        h * 0.26,
        w * 0.44,
        h * 0.13,
        w * 0.54,
        h * 0.06,
      )
      ..close();

    final innerCutout = Path()
      ..moveTo(w * 0.50, h * 0.54)
      ..cubicTo(
        w * 0.59,
        h * 0.63,
        w * 0.63,
        h * 0.71,
        w * 0.61,
        h * 0.79,
      )
      ..cubicTo(
        w * 0.59,
        h * 0.85,
        w * 0.55,
        h * 0.88,
        w * 0.50,
        h * 0.88,
      )
      ..cubicTo(
        w * 0.44,
        h * 0.88,
        w * 0.39,
        h * 0.83,
        w * 0.39,
        h * 0.76,
      )
      ..cubicTo(
        w * 0.39,
        h * 0.68,
        w * 0.44,
        h * 0.61,
        w * 0.50,
        h * 0.54,
      )
      ..close();

    final combined = Path.combine(PathOperation.difference, outer, innerCutout);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(combined, paint);
  }

  @override
  bool shouldRepaint(covariant _StreakFlamePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Crisp streak pill featuring the custom white vector flame icon.
class StreakBadge extends StatelessWidget {
  final String label;
  final bool subtle;

  const StreakBadge({
    super.key,
    required this.label,
    this.subtle = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: subtle
            ? c.bgSurface2
            : (c.isLight ? const Color(0xFF181A20) : c.bgSurface3),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: subtle ? c.borderSubtle : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          StreakFlameIcon(
            size: 12,
            color: subtle ? c.textSecondary : Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.meta(c).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: subtle ? c.textSecondary : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
