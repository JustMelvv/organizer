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
  final VoidCallback onToggleComplete;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const TaskRow({
    super.key,
    required this.task,
    required this.today,
    required this.onToggleComplete,
    required this.onTap,
    this.project,
    this.area,
    this.tags = const <Tag>[],
    this.subtaskDone = 0,
    this.subtaskTotal = 0,
    this.autoUrgentDays = 2,
    this.selected = false,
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
    final deadline = LocalDate.tryParse(widget.task.deadline);
    final isOverdueNow = TaskViewPredicates.isOverdue(widget.task, widget.today);
    final hasRecurrence =
        RecurrenceRule.tryParse(widget.task.recurrenceJson) != null;

    final dotToken = widget.project?.colorToken ?? widget.area?.colorToken;
    final contextLabel = widget.project?.name ?? widget.area?.name;

    final bg = widget.selected
        ? c.bgSurface2
        : (_hovered ? c.bgSurface1 : c.bgCanvas);
    final border = widget.selected
        ? c.borderStrong
        : (_hovered ? c.borderSubtle : c.borderSubtle.withValues(alpha: 0));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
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
                    color: c.accentPrimary,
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
                        if (widget.task.isEvent) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentPrimary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: c.accentPrimary.withValues(alpha: 0.35),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'Событие',
                              style: AppTypography.meta(c).copyWith(
                                fontSize: 10.5,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                        ],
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
                      scheduled: scheduled,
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
                          if (scheduled != null)
                            _DateChip(
                              icon: Icons.event_outlined,
                              label: scheduled.formatRelativeRussian(
                                relativeTo: widget.today,
                              ),
                              color: !widget.task.isEvent &&
                                      !isClosed &&
                                      (scheduled < widget.today ||
                                          (scheduled == widget.today &&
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
                                  : c.accentPrimary,
                            ),
                          if (deadline != null)
                            _DateChip(
                              icon: Icons.timer_outlined,
                              label:
                                  'до ${deadline.formatRelativeRussian(relativeTo: widget.today)}',
                              color: !widget.task.isEvent &&
                                      !isClosed &&
                                      (deadline < widget.today ||
                                          isOverdueNow)
                                  ? c.semanticDanger
                                  : (deadline == widget.today && !isClosed
                                      ? c.semanticDanger
                                      : (autoUrgent
                                          ? c.semanticWarning
                                          : c.textSecondary)),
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
                              color: c.accentPrimary,
                            ),
                          for (final tag in widget.tags.take(3))
                            Text(
                              '#${tag.name}',
                              style: AppTypography.meta(c).copyWith(
                                color: c.dotColor(tag.colorToken),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (_hovered && widget.onDelete != null) ...<Widget>[
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Удалить задачу',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onDelete,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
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
