import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Shared geometric vector brand mark used in title bar, sidebar, and mobile drawer.
class AppBrandMark extends StatelessWidget {
  final double size;
  final Color? color;

  const AppBrandMark({
    super.key,
    this.size = 20,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AppBrandMarkPainter(
          accent: color ?? c.accentPrimary,
          highlight: c.textPrimary,
        ),
      ),
    );
  }
}

class _AppBrandMarkPainter extends CustomPainter {
  final Color accent;
  final Color highlight;

  const _AppBrandMarkPainter({
    required this.accent,
    required this.highlight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.84)
      ..cubicTo(
        w * 0.36,
        h * 0.20,
        w * 0.64,
        h * 0.20,
        w * 0.78,
        h * 0.84,
      );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width <= 16 ? 2.0 : 2.4
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[highlight, accent],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(path, paint);

    final dotPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.24),
      size.width <= 16 ? 1.4 : 1.6,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AppBrandMarkPainter oldDelegate) {
    return oldDelegate.accent != accent || oldDelegate.highlight != highlight;
  }
}
