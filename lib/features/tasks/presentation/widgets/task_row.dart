import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../domain/task_models.dart';

/// Compact Pure Black / Graphite task row for Today and Tasks Lists.
class TaskRow extends StatefulWidget {
  final Task task;
  final Project? project;
  final Area? area;
  final List<Tag> tags;
  final int subtaskDone;
  final int subtaskTotal;
  final int autoUrgentDays;
  final LocalDate today;
  final bool selected;
  final LocalDate? hideScheduledDateIf;
  final String? hideProjectId;
  final String? hideAreaId;
  final VoidCallback onToggleComplete;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onDelete;

  const TaskRow({
    super.key,
    required this.task,
    required this.today,
    required this.onToggleComplete,
    required this.onTap,
    this.onDoubleTap,
    this.project,
    this.area,
    this.tags = const <Tag>[],
    this.subtaskDone = 0,
    this.subtaskTotal = 0,
    this.autoUrgentDays = 2,
    this.selected = false,
    this.hideScheduledDateIf,
    this.hideProjectId,
    this.hideAreaId,
    this.onDelete,
  });

  @override
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> {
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
    final visibleScheduled = scheduled != null &&
            (widget.hideScheduledDateIf == null ||
                scheduled != widget.hideScheduledDateIf)
        ? scheduled
        : null;
    final deadline = LocalDate.tryParse(widget.task.deadline);
    final isOverdueNow = TaskViewPredicates.isOverdue(widget.task, widget.today);
    final hasRecurrence =
        RecurrenceRule.tryParse(widget.task.recurrenceJson) != null;

    final String? dotToken;
    final String? contextLabel;
    if (widget.project != null) {
      final hidden = widget.hideProjectId == widget.project!.id;
      dotToken = hidden ? null : widget.project!.colorToken;
      contextLabel = hidden ? null : widget.project!.name;
    } else if (widget.area != null) {
      final hidden = widget.hideAreaId == widget.area!.id;
      dotToken = hidden ? null : widget.area!.colorToken;
      contextLabel = hidden ? null : widget.area!.name;
    } else {
      dotToken = null;
      contextLabel = null;
    }

    final bg = widget.selected
        ? (c.isLight ? c.activeFill : c.bgSurface2)
        : (_hovered ? c.bgSurface1 : c.bgCanvas);
    final border = widget.selected
        ? c.borderStrong
        : (_hovered ? c.borderSubtle : c.borderSubtle.withValues(alpha: 0));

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
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.task.isEvent)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.event_rounded,
                    size: 18,
                    color: c.textSecondary,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: AppCheckbox(
                    value: isClosed,
                    onChanged: (_) => widget.onToggleComplete(),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            widget.task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyDesktop(c).copyWith(
                              color: !widget.task.isEvent && isClosed
                                  ? c.textMuted
                                  : c.textPrimary,
                              decoration: !widget.task.isEvent && isClosed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (widget.task.isImportant) ...<Widget>[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.flag_rounded,
                            size: 14,
                            color: c.semanticImportant,
                          ),
                        ],
                        if (effectiveUrgent) ...<Widget>[
                          const SizedBox(width: 5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.bolt_rounded,
                                size: 15,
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
                        ],
                      ],
                    ),
                    if (_hasMetadata(
                      contextLabel: contextLabel,
                      scheduled: visibleScheduled,
                      deadline: deadline,
                      hasRecurrence: hasRecurrence,
                    )) ...<Widget>[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (contextLabel != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                ColorDot(token: dotToken, size: 6),
                                const SizedBox(width: 5),
                                Text(
                                  contextLabel,
                                  style: AppTypography.meta(c),
                                ),
                              ],
                            ),
                          if (visibleScheduled != null)
                            _DateChip(
                              icon: Icons.event_outlined,
                              label: visibleScheduled.formatRelativeRussian(
                                relativeTo: widget.today,
                              ),
                              color: !widget.task.isEvent &&
                                      !isClosed &&
                                      (visibleScheduled < widget.today ||
                                          (visibleScheduled == widget.today &&
                                              isOverdueNow))
                                  ? c.semanticDanger
                                  : c.textSecondary,
                            ),
                          if (widget.task.scheduledTime != null)
                            _DateChip(
                              icon: Icons.access_time_rounded,
                              label: widget.task.scheduledTime!,
                              color: isOverdueNow
                                  ? c.semanticDanger
                                  : c.textSecondary,
                            ),
                          if (deadline != null)
                            _DateChip(
                              icon: Icons.flag_rounded,
                              label:
                                  'До ${deadline.formatRelativeRussian(relativeTo: widget.today)}',
                              color: !isClosed
                                  ? c.semanticDanger
                                  : c.textSecondary,
                            ),
                          if (widget.subtaskTotal > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.checklist_rounded,
                                  size: 13,
                                  color: c.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${widget.subtaskDone}/${widget.subtaskTotal}',
                                  style: AppTypography.meta(c),
                                ),
                              ],
                            ),
                          if (hasRecurrence)
                            Icon(
                              Icons.repeat_rounded,
                              size: 13,
                              color: c.textMuted,
                            ),
                          if (widget.task.linkedHabitId != null)
                            Icon(
                              Icons.loop_rounded,
                              size: 13,
                              color: c.textMuted,
                            ),
                          for (final tag in widget.tags.take(3))
                            Text(
                              '#${tag.name}',
                              style: AppTypography.meta(c).copyWith(
                                color: c.dotTextColor(tag.colorToken),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _hasMetadata({
    required String? contextLabel,
    required LocalDate? scheduled,
    required LocalDate? deadline,
    required bool hasRecurrence,
  }) {
    return contextLabel != null ||
        scheduled != null ||
        widget.task.scheduledTime != null ||
        deadline != null ||
        widget.subtaskTotal > 0 ||
        hasRecurrence ||
        widget.task.linkedHabitId != null ||
        widget.tags.isNotEmpty;
  }
}

class _DateChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _DateChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.meta(c).copyWith(color: color),
        ),
      ],
    );
  }
}
