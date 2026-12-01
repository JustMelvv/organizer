import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

/// Muted 6-8px colored dot for areas, projects, tags, and habits.
class ColorDot extends StatelessWidget {
  final String? token;
  final Color? color;
  final double size;

  const ColorDot({
    super.key,
    this.token,
    this.color,
    this.size = 7,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? context.colors.dotColor(token);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: resolved,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Subtle 1px badge with 10% tinted background for tags and area labels.
class ColorBadge extends StatelessWidget {
  final String label;
  final String? token;
  final Color? color;

  const ColorBadge({
    super.key,
    required this.label,
    this.token,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolved = color ?? c.dotColor(token);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: resolved.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: resolved.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ColorDot(color: resolved, size: 6),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.meta(c).copyWith(color: c.textPrimary),
          ),
        ],
      ),
    );
  }
}
