import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/ordering/fractional_index.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../platform/platform_info.dart';
import '../../domain/task_models.dart';

/// Shared helpers and compact Pure Black / Graphite card widgets for task views.
abstract final class TaskViewHelpers {
  /// Safely computes a fractional index between [prev] and [next], handling
  /// duplicate or out-of-order keys produced offline by two devices.
  static String safeSortOrderBetween(String? prev, String? next) {
    if (prev == null && next == null) return FractionalIndex.initial();
    if (prev == null) return FractionalIndex.before(next!);
    if (next == null) return FractionalIndex.after(prev);
    if (prev.compareTo(next) < 0) {
      try {
        return FractionalIndex.between(prev, next);
      } catch (_) {
        return FractionalIndex.after(prev);
      }
    }
    return FractionalIndex.after(prev);
  }

  /// Opens the app's themed dark date picker.
  static Future<LocalDate?> pickLocalDate(
    BuildContext context, {
    LocalDate? initialDate,
  }) async {
    final base = initialDate ?? LocalDate.today();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(base.year, base.month, base.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).colorScheme.copyWith(
                  surface: ctx.colors.bgSurface2,
                ),
          ),
          child: child!,
        );
      },
    );
    return picked == null ? null : LocalDate.fromDateTime(picked);
  }

  /// Opens a dark 24-hour time picker returning `'HH:mm'`.
  static Future<String?> pickTimeString(
    BuildContext context, {
    String? initialTime,
  }) async {
    TimeOfDay init = const TimeOfDay(hour: 10, minute: 0);
    if (initialTime != null && initialTime.contains(':')) {
      final parts = initialTime.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        init = TimeOfDay(hour: h, minute: m);
      }
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: init,
      builder: (ctx, child) {
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: Theme.of(ctx).copyWith(
              colorScheme: Theme.of(ctx).colorScheme.copyWith(
                    surface: ctx.colors.bgSurface2,
                  ),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked == null) return null;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

/// Platform-aware draggable wrapper: immediate drag on desktop, long-press drag on touch.
class TaskDraggableWrapper extends StatelessWidget {
  final Task task;
  final Widget child;
  final double feedbackWidth;
  final ValueChanged<DragUpdateDetails>? onDragUpdate;
  final VoidCallback? onDragEnd;

  const TaskDraggableWrapper({
    super.key,
    required this.task,
    required this.child,
    this.feedbackWidth = 264,
    this.onDragUpdate,
    this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final feedback = Material(
      color: Colors.transparent,
      child: Container(
        width: feedbackWidth,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.bgSurface3,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          border: Border.all(color: c.accentPrimary, width: 1),
        ),
        child: Text(
          task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodyDesktop(c).copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );

    final childWhenDragging = Opacity(opacity: 0.35, child: child);

    if (PlatformInfo.isDesktop) {
      return Draggable<Task>(
        data: task,
        feedback: feedback,
        childWhenDragging: childWhenDragging,
        onDragUpdate: onDragUpdate,
        onDragEnd: (_) => onDragEnd?.call(),
        onDraggableCanceled: (_, _) => onDragEnd?.call(),
        onDragCompleted: () => onDragEnd?.call(),
        child: child,
      );
    }

    return LongPressDraggable<Task>(
      data: task,
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      onDragUpdate: onDragUpdate,
      onDragEnd: (_) => onDragEnd?.call(),
      onDraggableCanceled: (_, _) => onDragEnd?.call(),
      onDragCompleted: () => onDragEnd?.call(),
      child: child,
    );
  }
}

/// Compact card used in Kanban boards and Eisenhower quadrants.
class CompactTaskCard extends StatefulWidget {
  final Task task;
  final Project? project;
  final Area? area;
  final List<Tag> tags;
  final int subtaskDone;
  final int subtaskTotal;
  final LocalDate today;
  final int autoUrgentDays;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback onToggleComplete;
  final Widget? trailingAction;

  const CompactTaskCard({
    super.key,
    required this.task,
    required this.today,
    required this.autoUrgentDays,
    required this.onTap,
    this.onDoubleTap,
    required this.onToggleComplete,
    this.project,
    this.area,
    this.tags = const <Tag>[],
    this.subtaskDone = 0,
    this.subtaskTotal = 0,
    this.selected = false,
    this.trailingAction,
  });

  @override
  State<CompactTaskCard> createState() => _CompactTaskCardState();
}

class _CompactTaskCardState extends State<CompactTaskCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = TaskStatus.fromValue(widget.task.status);
    final isClosed = status.isClosed;
    final autoUrgent = TaskUrgencyHelper.isAutoUrgent(
      widget.task,
      widget.today,
      thresholdDays: widget.autoUrgentDays,
    );
    final effectiveUrgent = widget.task.isUrgent || autoUrgent;
    final scheduled = LocalDate.tryParse(widget.task.scheduledDate);
    final deadline = LocalDate.tryParse(widget.task.deadline);
    final dotToken = widget.project?.colorToken ?? widget.area?.colorToken;
    final contextName = widget.project?.name ?? widget.area?.name;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InstantDoubleTapDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onDoubleTap: widget.onDoubleTap,
        child: AnimatedContainer(
          duration: AppSpacing.anim(context),
          curve: AppSpacing.animCurve,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: widget.selected
                ? c.activeFill
                : (_hovered
                    ? (c.isLight ? c.bgSurface1 : c.bgSurface3.withValues(alpha: 0.72))
                    : c.cardSurface),
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(
              color: widget.selected
                  ? c.accentPrimary
                  : (_hovered ? c.borderStrong : c.borderSubtle),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (widget.task.isEvent)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.event_rounded,
                        size: 16,
                        color: c.accentPrimary,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: AppCheckbox(
                        value: isClosed,
                        size: 16,
                        onChanged: (_) => widget.onToggleComplete(),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.task.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyDesktop(c).copyWith(
                        fontSize: 13.5,
                        color: !widget.task.isEvent && isClosed
                            ? c.textMuted
                            : c.textPrimary,
                        decoration: !widget.task.isEvent && isClosed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  if (widget.trailingAction != null) ...<Widget>[
                    const SizedBox(width: 4),
                    widget.trailingAction!,
                  ],
                ],
              ),
              if (contextName != null ||
                  widget.task.isEvent ||
                  widget.task.isImportant ||
                  effectiveUrgent ||
                  scheduled != null ||
                  widget.task.scheduledTime != null ||
                  deadline != null ||
                  widget.subtaskTotal > 0 ||
                  widget.tags.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (widget.task.isEvent)
                      Text(
                        'Событие',
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 10.5,
                          color: c.accentPrimary,
                        ),
                      ),
                    if (widget.task.isImportant)
                      Icon(
                        Icons.flag_rounded,
                        size: 13,
                        color: c.semanticImportant,
                      ),
                    if (effectiveUrgent)
                      Tooltip(
                        message: autoUrgent && !widget.task.isUrgent
                            ? 'Авто-срочно по дедлайну'
                            : 'Срочно',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.bolt_rounded,
                              size: 14,
                              color: c.semanticDanger,
                            ),
                            if (autoUrgent && !widget.task.isUrgent)
                              Icon(
                                Icons.schedule_rounded,
                                size: 11,
                                color: c.semanticWarning,
                              ),
                          ],
                        ),
                      ),
                    if (contextName != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ColorDot(token: dotToken, size: 6),
                          const SizedBox(width: 4),
                          Text(
                            contextName,
                            style: AppTypography.meta(c).copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    if (scheduled != null)
                      Text(
                        scheduled.formatRelativeRussian(relativeTo: widget.today),
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: !widget.task.isEvent &&
                                  scheduled < widget.today &&
                                  !isClosed
                              ? c.semanticDanger
                              : c.textSecondary,
                        ),
                      ),
                    if (widget.task.scheduledTime != null)
                      Text(
                        widget.task.scheduledTime!,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: c.accentPrimary,
                        ),
                      ),
                    if (deadline != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.flag_rounded,
                            size: 11,
                            color: !isClosed
                                ? c.semanticDanger
                                : c.textSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            deadline.formatRelativeRussian(
                              relativeTo: widget.today,
                            ),
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: !isClosed
                                  ? c.semanticDanger
                                  : c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    if (widget.subtaskTotal > 0)
                      Text(
                        '${widget.subtaskDone}/${widget.subtaskTotal}',
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: c.textMuted,
                        ),
                      ),
                    for (final tag in widget.tags.take(2))
                      Text(
                        '#${tag.name}',
                        style: AppTypography.meta(c).copyWith(
                          fontSize: 11,
                          color: c.dotTextColor(tag.colorToken),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimalist pill toggle used across task views.
class ViewTogglePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool compact;

  const ViewTogglePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppChoiceChip(
      label: label,
      selected: selected,
      onTap: onTap,
      compact: compact,
    );
  }
}
