import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/goal_models.dart';

/// Progress bar with an optional vertical marker indicating expected pace today.
class GoalPaceProgressBar extends StatelessWidget {
  final double progress;
  final double? expectedProgress;
  final Color color;
  final double height;

  const GoalPaceProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.expectedProgress,
    this.height = 5,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final exp = expectedProgress?.clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final markerLeft = exp != null && width > 4
            ? (exp * width - 1).clamp(0.0, width - 2)
            : null;

        return SizedBox(
          height: height + 4,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(height / 2),
                child: SizedBox(
                  height: height,
                  width: width,
                  child: LinearProgressIndicator(
                    value: clampedProgress,
                    backgroundColor: c.bgSurface3,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ),
              if (markerLeft != null)
                Positioned(
                  left: markerLeft,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      color: c.textPrimary.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Semantic pill displaying a goal's pace status (`С опережением`, `Отстаёт`, etc.).
class GoalPaceBadge extends StatelessWidget {
  final GoalPaceStatus status;
  final String label;
  final bool compact;

  const GoalPaceBadge({
    super.key,
    required this.status,
    required this.label,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (status == GoalPaceStatus.none || label.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final Color tone = switch (status) {
      GoalPaceStatus.ahead => c.semanticSuccess,
      GoalPaceStatus.onTrack => c.accentPrimary,
      GoalPaceStatus.behind => c.semanticWarning,
      GoalPaceStatus.overdue => c.semanticDanger,
      GoalPaceStatus.notStarted => c.textMuted,
      GoalPaceStatus.none => c.textMuted,
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: tone.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.meta(c).copyWith(
          fontSize: compact ? 10.5 : 11,
          fontWeight: FontWeight.w500,
          color: tone,
        ),
      ),
    );
  }
}
