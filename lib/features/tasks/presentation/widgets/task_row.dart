import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../domain/task_models.dart';

/// Compact Pure Black / Graphite task row for Today and Tasks Lists (§4).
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
  final bool showUrgency;
  final LocalDate? hideScheduledDateIf;
  final String? hideProjectId;
  final String? hideAreaId;
  final VoidCallback? onToggleComplete;
  final bool showOverdue;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onDelete;

  /// Optional accessible/keyboard section reordering actions in `Ещё` (§4).
  final VoidCallback? onMoveToSection;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  /// When true on desktop viewports, hides the trailing 3-dots overflow menu
  /// until the row is hovered, the menu is open, or it receives keyboard focus.
  final bool showOverflowOnHoverOnly;

  /// Kept for backward compatibility; multi-selection is Table-only.
  final bool showSelectionGutter;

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
    this.showUrgency = true,
    this.showOverdue = true,
    this.hideScheduledDateIf,
    this.hideProjectId,
    this.hideAreaId,
    this.onDelete,
    this.onMoveToSection,
    this.onMoveUp,
    this.onMoveDown,
    this.showOverflowOnHoverOnly = false,
    this.showSelectionGutter = false,
  });

  @override
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool _menuOpen = false;
  bool _overflowFocused = false;
  late final AnimationController _hoverCtrl;
  late final CurvedAnimation _hoverCurve;

  @override
  void initState() {
    super.initState();
    _hoverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 65),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _hoverCurve = CurvedAnimation(
      parent: _hoverCtrl,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _hoverCurve.dispose();
    _hoverCtrl.dispose();
    super.dispose();
  }

  void _setHovered(bool next) {
    if (_hovered == next) return;
    _hovered = next;
    final reduced =
        mounted && MediaQuery.disableAnimationsOf(context);
    if (next) {
      _hoverCtrl.duration =
          reduced ? Duration.zero : const Duration(milliseconds: 65);
      _hoverCtrl.forward();
    } else {
      _hoverCtrl.reverseDuration =
          reduced ? Duration.zero : const Duration(milliseconds: 160);
      _hoverCtrl.reverse();
    }
    if (widget.showOverflowOnHoverOnly && mounted) {
      setState(() {});
    }
  }

  bool get _hasOverflowMenu =>
      widget.onMoveToSection != null ||
      widget.onMoveUp != null ||
      widget.onMoveDown != null ||
      widget.onDelete != null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = TaskStatus.fromValue(widget.task.status);
    final mobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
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
    final isOverdueNow = TaskViewPredicates.isOverdue(
      widget.task,
      widget.today,
    );
    final hasRecurrence =
        RecurrenceRule.tryParse(widget.task.recurrenceJson) != null;

    final String? contextLabel;
    if (widget.project != null) {
      final hidden = widget.hideProjectId == widget.project!.id;
      contextLabel = hidden ? null : widget.project!.name;
    } else if (widget.area != null) {
      final hidden = widget.hideAreaId == widget.area!.id;
      contextLabel = hidden ? null : widget.area!.name;
    } else {
      contextLabel = null;
    }

    final hoverBase = c.hoverFill.withValues(alpha: 0.0);
    final hoverTarget = c.hoverFill.withValues(alpha: c.isLight ? 0.65 : 0.55);
    final noBorder = c.borderSubtle.withValues(alpha: 0.0);
    final rowRadius = BorderRadius.circular(AppSpacing.radiusControl);

    final titleColor = !widget.task.isEvent && isClosed
        ? c.textMuted
        : c.textPrimary;

    final rowContent = Padding(
      padding: mobile
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        crossAxisAlignment: mobile
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.task.isEvent)
            Padding(
              padding: mobile
                  ? const EdgeInsets.all(15)
                  : const EdgeInsets.only(top: 1),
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
                semanticLabel: widget.task.title,
                expandTarget: true,
                onChanged: widget.onToggleComplete == null
                    ? null
                    : (_) => widget.onToggleComplete!(),
              ),
            ),
          if (!mobile) const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: mobile ? 8 : 0),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.task.title,
                        maxLines: mobile ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: (mobile ? AppTypography.bodyMobile(c) : AppTypography.bodyDesktop(c)).copyWith(
                          color: titleColor,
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
                    if (widget.showUrgency && effectiveUrgent) ...<Widget>[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: c.semanticDanger,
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
                        Text(contextLabel, style: AppTypography.meta(c)),
                      if (visibleScheduled != null)
                        _DateChip(
                          icon: Icons.event_outlined,
                          label: visibleScheduled.formatRelativeRussian(
                            relativeTo: widget.today,
                          ),
                          color: c.textSecondary,
                        ),
                      if (widget.task.scheduledTime != null)
                        _DateChip(
                          icon: Icons.access_time_rounded,
                          label: widget.task.scheduledTime!,
                          color: c.textSecondary,
                        ),
                      if (deadline != null)
                        _DateChip(
                          icon: Icons.flag_rounded,
                          label: deadline.formatRelativeRussian(
                            relativeTo: widget.today,
                          ),
                          color: TaskUrgencyHelper.isDeadlineNear(
                            widget.task,
                            widget.today,
                            thresholdDays: widget.autoUrgentDays,
                          )
                              ? c.semanticDanger
                              : c.textSecondary,
                        ),
                      if (isOverdueNow && widget.showOverdue)
                        _DateChip(
                          icon: Icons.warning_amber_rounded,
                          label: 'Просрочено',
                          color: c.semanticDanger,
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
          ),
          if (_hasOverflowMenu) _buildOverflowMenu(c, mobile),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: RepaintBoundary(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: InstantDoubleTapDetector(
            onTap: widget.onTap,
            onDoubleTap: widget.onDoubleTap,
            child: AnimatedBuilder(
              animation: _hoverCurve,
              child: rowContent,
              builder: (_, child) {
                final bg = widget.selected
                    ? c.selectedSurface
                    : Color.lerp(hoverBase, hoverTarget, _hoverCurve.value)!;
                final borderColor =
                    widget.selected ? c.borderStrong : noBorder;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: rowRadius,
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: child,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverflowMenu(AppColors c, bool mobile) {
    void handleSelected(String action) {
      if (_menuOpen && mounted) {
        setState(() => _menuOpen = false);
      }
      switch (action) {
        case 'move_section':
          widget.onMoveToSection?.call();
        case 'move_up':
          widget.onMoveUp?.call();
        case 'move_down':
          widget.onMoveDown?.call();
        case 'delete':
          widget.onDelete?.call();
      }
    }

    List<PopupMenuEntry<String>> buildItems(BuildContext _) =>
        <PopupMenuEntry<String>>[
          if (widget.onMoveToSection != null)
            PopupMenuItem<String>(
              value: 'move_section',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.drive_file_move_outlined,
                    size: 16,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Переместить в секцию…',
                    style: AppTypography.bodyDesktop(c),
                  ),
                ],
              ),
            ),
          if (widget.onMoveUp != null)
            PopupMenuItem<String>(
              value: 'move_up',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.arrow_upward_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text('Выше', style: AppTypography.bodyDesktop(c)),
                ],
              ),
            ),
          if (widget.onMoveDown != null)
            PopupMenuItem<String>(
              value: 'move_down',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.arrow_downward_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text('Ниже', style: AppTypography.bodyDesktop(c)),
                ],
              ),
            ),
          if (widget.onDelete != null) ...<PopupMenuEntry<String>>[
            if (widget.onMoveToSection != null ||
                widget.onMoveUp != null ||
                widget.onMoveDown != null)
              const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'delete',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: c.semanticDanger,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Удалить',
                    style: AppTypography.bodyDesktop(c)
                        .copyWith(color: c.semanticDanger),
                  ),
                ],
              ),
            ),
          ],
        ];

    final menuChild = SizedBox(
      width: mobile ? AppSpacing.touchTargetMobile : 28,
      height: mobile ? AppSpacing.touchTargetMobile : 24,
      child: Icon(
        Icons.more_horiz_rounded,
        size: mobile ? 20 : 16,
        color: c.textMuted,
      ),
    );

    if (!widget.showOverflowOnHoverOnly || mobile) {
      return AppPopupMenuButton<String>(
        color: c.cardSurface,
        tooltip: 'Ещё',
        padding: EdgeInsets.zero,
        onSelected: handleSelected,
        itemBuilder: buildItems,
        child: menuChild,
      );
    }

    final resolvedRadius = BorderRadius.circular(AppSpacing.radiusControl);
    final isRevealed = _hovered || _menuOpen || _overflowFocused;
    final menuButton = Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        final next =
            focused &&
            FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
        if (_overflowFocused != next && mounted) {
          setState(() => _overflowFocused = next);
        }
      },
      child: Material(
        type: MaterialType.transparency,
        borderRadius: resolvedRadius,
        clipBehavior: Clip.antiAlias,
        child: PopupMenuButton<String>(
          color: c.cardSurface,
          tooltip: 'Ещё',
          padding: EdgeInsets.zero,
          borderRadius: resolvedRadius,
          useRootNavigator: true,
          position: PopupMenuPosition.under,
          offset: const Offset(0, 4),
          popUpAnimationStyle: AnimationStyle.noAnimation,
          onOpened: () {
            if (!_menuOpen && mounted) {
              setState(() => _menuOpen = true);
            }
          },
          onCanceled: () {
            if (_menuOpen && mounted) {
              setState(() => _menuOpen = false);
            }
          },
          onSelected: handleSelected,
          itemBuilder: buildItems,
          child: menuChild,
        ),
      ),
    );

    return IgnorePointer(
      ignoring: !isRevealed,
      child: AnimatedBuilder(
        animation: _hoverCurve,
        child: menuButton,
        builder: (_, child) => Opacity(
          opacity: (_menuOpen || _overflowFocused) ? 1.0 : _hoverCurve.value,
          child: child,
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
        Text(label, style: AppTypography.meta(c).copyWith(color: color)),
      ],
    );
  }
}
