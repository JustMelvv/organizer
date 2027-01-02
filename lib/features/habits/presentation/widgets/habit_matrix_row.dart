import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../platform/platform_info.dart';
import '../../domain/habit_engine.dart';
import '../../domain/habit_models.dart';

/// Compact habit row with 7-day Monday–Sunday interactive matrix.
class HabitMatrixRow extends StatefulWidget {
  final Habit habit;
  final HabitEvaluation evaluation;
  final Map<LocalDate, HabitLog> logsByDate;
  final List<LocalDate> weekDays;
  final LocalDate today;
  final Area? area;
  final void Function(LocalDate date) onTapDay;
  final void Function(LocalDate date, int doseIndex)? onToggleMedicationDose;
  final void Function(LocalDate date) onLongPressDay;
  final VoidCallback onEdit;
  final bool selected;
  final bool isCurrentWeek;

  const HabitMatrixRow({
    super.key,
    required this.habit,
    required this.evaluation,
    required this.logsByDate,
    required this.weekDays,
    required this.today,
    required this.onTapDay,
    required this.onLongPressDay,
    required this.onEdit,
    this.onToggleMedicationDose,
    this.area,
    this.selected = false,
    this.isCurrentWeek = true,
  });

  @override
  State<HabitMatrixRow> createState() => _HabitMatrixRowState();
}

class _HabitMatrixRowState extends State<HabitMatrixRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final splitDayLabels =
        MediaQuery.sizeOf(context).width <
        75 + MediaQuery.textScalerOf(context).scale(260);
    final cellSize = isCompact ? 24.0 : 28.0;
    final cellGap = isCompact ? 4.0 : 6.0;
    final isAnti =
        HabitType.fromValue(widget.habit.habitType) == HabitType.anti;
    final isAtRisk =
        widget.isCurrentWeek && widget.evaluation.riskState == HabitRiskState.atRisk;
    final isWeekFailed =
        widget.evaluation.riskState == HabitRiskState.weekFailed;
    final showWarningIcon = isAtRisk || isWeekFailed;

    final Color borderColor = widget.selected
        ? c.accentPrimary
        : (_hovered ? c.borderStrong : c.borderSubtle);

    final Color bgColor = widget.selected
        ? c.selectedSurface
        : (_hovered ? c.hoverFill : c.cardSurface);

    final hasArea = widget.area != null;
    final habitColor =
        hasArea ? c.dotColor(widget.area!.colorToken) : c.textSecondary;
    final habitInk =
        hasArea ? c.dotTextColor(widget.area!.colorToken) : c.textSecondary;
    final isMedication =
        HabitType.fromValue(widget.habit.habitType) == HabitType.medication;
    final medNote = widget.habit.description?.trim();
    final medDoses = HabitEngine.medicationDoseLabels(widget.habit);
    final medCourse = HabitEngine.medicationCourseInfo(
      widget.habit,
      widget.isCurrentWeek ? widget.today : widget.weekDays.last,
    );
    String? medLabel;
    if (medCourse != null) {
      if (medCourse.notStarted) {
        medLabel = 'с ${medCourse.start.formatShortRussian()}';
      } else if (medCourse.totalDays != null) {
        final d = medCourse.dayIndex.clamp(1, medCourse.totalDays!);
        medLabel = 'День $d/${medCourse.totalDays}';
      }
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AppSpacing.anim(context),
        curve: AppSpacing.animCurve,
        margin: const EdgeInsets.only(bottom: 6),
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 12 : 14,
          vertical: isCompact ? 12 : 10,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  InkWell(
                    onTap: widget.onEdit,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        LayoutBuilder(
                          builder: (context, box) {
                            final hasNote =
                                medNote != null && medNote.isNotEmpty;
                            final nameStyle =
                                AppTypography.bodyDesktop(c).copyWith(
                              fontWeight: FontWeight.w500,
                              fontSize: 14.5,
                            );
                            final noteStyle = AppTypography.meta(c).copyWith(
                              color: c.textMuted,
                            );
                            final leadingWidth = (isMedication || isAnti)
                                ? 23.0
                                : (hasArea ? 15.0 : 0.0);
                            final trailingWidth =
                                (showWarningIcon ? 26.0 : 0.0) + 16.0;
                            final availTextWidth =
                                box.maxWidth - leadingWidth - trailingWidth;

                            var showInlineNote = false;
                            if (hasNote &&
                                box.maxWidth.isFinite &&
                                availTextWidth > 0) {
                              final scaler = MediaQuery.textScalerOf(context);
                              final nameTp = TextPainter(
                                text: TextSpan(
                                  text: widget.habit.name,
                                  style: nameStyle,
                                ),
                                maxLines: 1,
                                textScaler: scaler,
                                textDirection: TextDirection.ltr,
                              )..layout();
                              final noteTp = TextPainter(
                                text: TextSpan(text: medNote, style: noteStyle),
                                maxLines: 1,
                                textScaler: scaler,
                                textDirection: TextDirection.ltr,
                              )..layout();
                              showInlineNote =
                                  nameTp.width + 8.0 + noteTp.width <=
                                      availTextWidth;
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    if (isMedication)
                                      Icon(
                                        Icons.medication_outlined,
                                        size: 15,
                                        color: habitColor,
                                      )
                                    else if (isAnti)
                                      Icon(
                                        Icons.block_rounded,
                                        size: 15,
                                        color: habitColor,
                                      )
                                    else if (hasArea)
                                      ColorDot(color: habitColor, size: 7),
                                    if (isMedication || isAnti || hasArea)
                                      const SizedBox(width: 8),
                                    Expanded(
                                      child: Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text(
                                              widget.habit.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: nameStyle,
                                            ),
                                          ),
                                          if (hasNote &&
                                              showInlineNote) ...<Widget>[
                                            const SizedBox(width: 8),
                                            Text(
                                              medNote,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: noteStyle,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (showWarningIcon)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: Icon(Icons.warning_amber_rounded,
                                            size: 18, color: c.textSecondary),
                                      ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: c.textMuted,
                                    ),
                                  ],
                                ),
                                if (hasNote && !showInlineNote) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    medNote,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: noteStyle,
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (medLabel != null)
                              Text(
                                medLabel,
                                style: AppTypography.meta(c).copyWith(
                                  color: habitInk,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            if (widget.evaluation.currentStreak > 0)
                              StreakBadge(label: widget.evaluation.streakLabel),
                            if (widget.evaluation.weeklyTarget != null)
                              Text(
                                widget.evaluation.isAntiWeeklyLimit
                                    ? 'Случаев: ${widget.evaluation.relapsesThisWeek}/${widget.evaluation.weeklyTarget}'
                                    : '${widget.evaluation.doneThisWeek}/${widget.evaluation.weeklyTarget}',
                                style: AppTypography.meta(c).copyWith(
                                  color: widget.evaluation.isAntiWeeklyLimit
                                      ? (widget.evaluation.relapsesThisWeek >
                                              widget.evaluation.weeklyTarget!
                                          ? c.semanticDanger
                                          : (widget.evaluation
                                                      .relapsesThisWeek ==
                                                  widget
                                                      .evaluation.weeklyTarget!
                                              ? c.semanticWarning
                                              : c.textSecondary))
                                      : (widget.evaluation.doneThisWeek >=
                                              widget.evaluation.weeklyTarget!
                                          ? c.semanticSuccess
                                          : c.textSecondary),
                                ),
                              ),
                            if (widget.isCurrentWeek &&
                                HabitType.fromValue(widget.habit.habitType) ==
                                    HabitType.quantitative)
                              TextButton(
                                onPressed: () => widget.onLongPressDay(widget.today),
                                child: Text(_formatQuantLabel(
                                  widget.logsByDate[widget.today]?.value ?? 0,
                                  widget.habit.targetValue ?? 1,
                                  widget.habit.unit,
                                ),
                                style: AppTypography.meta(c)),
                              ),
                            if (widget.area != null)
                              Text(
                                widget.area!.name,
                                style: AppTypography.meta(c)
                                    .copyWith(color: c.textMuted),
                              ),
                            if (isAtRisk ||
                                (isWeekFailed &&
                                    !widget.evaluation.isAntiWeeklyLimit))
                              _RiskBadge(
                                label: isWeekFailed
                                    ? 'Цель недели упущена'
                                    : 'Под угрозой',
                                color: c.textSecondary,
                              ),
                          ],
                        ),
                        if (widget.isCurrentWeek &&
                            isMedication &&
                            medDoses.length > 1) ...<Widget>[
                          const SizedBox(height: 8),
                          _MedicationDoseChipsRow(
                            habit: widget.habit,
                            doses: medDoses,
                            log: widget.logsByDate[widget.today],
                            accentColor: hasArea ? habitColor : c.accentPrimary,
                            onToggleDose: widget.onToggleMedicationDose != null
                                ? (idx) => widget.onToggleMedicationDose!(
                                      widget.today,
                                      idx,
                                    )
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      for (
                        var i = 0;
                        i < widget.weekDays.length;
                        i++
                      ) ...<Widget>[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '${LocalDate.shortWeekdayNames[i]}${splitDayLabels ? '\n' : ' '}${widget.weekDays[i].day}',
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                style: AppTypography.meta(c).copyWith(
                                  fontSize: 12,
                                  fontWeight: widget.weekDays[i] == widget.today
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: widget.weekDays[i] == widget.today
                                      ? c.accentPrimary
                                      : c.textMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              _MatrixDayCell(
                                habit: widget.habit,
                                date: widget.weekDays[i],
                                today: widget.today,
                                log: widget.logsByDate[widget.weekDays[i]],
                                habitColor:
                                    hasArea ? habitColor : c.accentPrimary,
                                size: 42.0,
                                fillWidth: true,
                                onTap: () =>
                                    widget.onTapDay(widget.weekDays[i]),
                                onLongPress: () =>
                                    widget.onLongPressDay(widget.weekDays[i]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      onTap: widget.onEdit,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          LayoutBuilder(
                            builder: (context, box) {
                              final hasNote =
                                  medNote != null && medNote.isNotEmpty;
                              final nameStyle = AppTypography.bodyDesktop(c)
                                  .copyWith(fontWeight: FontWeight.w500);
                              final noteStyle = AppTypography.meta(c).copyWith(
                                color: c.textMuted,
                              );
                              final leadingWidth = (isMedication || isAnti)
                                  ? 23.0
                                  : (hasArea ? 15.0 : 0.0);
                              final availTextWidth =
                                  box.maxWidth - leadingWidth;

                              var showInlineNote = false;
                              if (hasNote &&
                                  box.maxWidth.isFinite &&
                                  availTextWidth > 0) {
                                final scaler = MediaQuery.textScalerOf(context);
                                final nameTp = TextPainter(
                                  text: TextSpan(
                                    text: widget.habit.name,
                                    style: nameStyle,
                                  ),
                                  maxLines: 1,
                                  textScaler: scaler,
                                  textDirection: TextDirection.ltr,
                                )..layout();
                                final noteTp = TextPainter(
                                  text:
                                      TextSpan(text: medNote, style: noteStyle),
                                  maxLines: 1,
                                  textScaler: scaler,
                                  textDirection: TextDirection.ltr,
                                )..layout();
                                showInlineNote =
                                    nameTp.width + 8.0 + noteTp.width <=
                                        availTextWidth;
                              }

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      if (isMedication)
                                        Icon(
                                          Icons.medication_outlined,
                                          size: 15,
                                          color: habitColor,
                                        )
                                      else if (isAnti)
                                        Icon(
                                          Icons.block_rounded,
                                          size: 15,
                                          color: habitColor,
                                        )
                                      else if (hasArea)
                                        ColorDot(color: habitColor, size: 7),
                                      if (isMedication || isAnti || hasArea)
                                        const SizedBox(width: 8),
                                      Expanded(
                                        child: Row(
                                          children: <Widget>[
                                            Flexible(
                                              child: Text(
                                                widget.habit.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: nameStyle,
                                              ),
                                            ),
                                            if (hasNote &&
                                                showInlineNote) ...<Widget>[
                                              const SizedBox(width: 8),
                                              Text(
                                                medNote,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: noteStyle,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (hasNote && !showInlineNote) ...<Widget>[
                                    const SizedBox(height: 2),
                                    Text(
                                      medNote,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: noteStyle,
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              if (medLabel != null)
                                Text(
                                  medLabel,
                                  style: AppTypography.meta(c).copyWith(
                                    color: habitInk,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              if (widget.evaluation.currentStreak > 0)
                                StreakBadge(
                                  label: widget.evaluation.streakLabel,
                                ),
                              if (widget.evaluation.weeklyTarget != null)
                                Text(
                                  widget.evaluation.isAntiWeeklyLimit
                                      ? 'Случаев: ${widget.evaluation.relapsesThisWeek}/${widget.evaluation.weeklyTarget}'
                                      : '${widget.evaluation.doneThisWeek}/${widget.evaluation.weeklyTarget}',
                                  style: AppTypography.meta(c).copyWith(
                                    color: widget.evaluation.isAntiWeeklyLimit
                                        ? (widget.evaluation.relapsesThisWeek >
                                                widget.evaluation.weeklyTarget!
                                            ? c.semanticDanger
                                            : (widget.evaluation
                                                        .relapsesThisWeek ==
                                                    widget.evaluation
                                                        .weeklyTarget!
                                                ? c.semanticWarning
                                                : c.textSecondary))
                                        : (widget.evaluation.doneThisWeek >=
                                                widget.evaluation.weeklyTarget!
                                            ? c.semanticSuccess
                                            : c.textSecondary),
                                  ),
                                ),
                              if (widget.isCurrentWeek &&
                                  HabitType.fromValue(widget.habit.habitType) ==
                                      HabitType.quantitative)
                                TextButton(
                                  onPressed: () => widget.onLongPressDay(widget.today),
                                  child: Text(_formatQuantLabel(
                                    widget.logsByDate[widget.today]?.value ?? 0,
                                    widget.habit.targetValue ?? 1,
                                    widget.habit.unit,
                                  ),
                                  style: AppTypography.meta(c)),
                                ),
                              if (widget.area != null)
                                Text(
                                  widget.area!.name,
                                  style: AppTypography.meta(c)
                                      .copyWith(color: c.textMuted),
                                ),
                              if (isAtRisk ||
                                  (isWeekFailed &&
                                      !widget.evaluation.isAntiWeeklyLimit))
                                _RiskBadge(
                                  label: isWeekFailed
                                      ? 'Цель недели упущена'
                                      : 'Под угрозой',
                                  color: c.textSecondary,
                                ),
                            ],
                          ),
                          if (widget.isCurrentWeek &&
                              isMedication &&
                              medDoses.length > 1) ...<Widget>[
                            const SizedBox(height: 8),
                            _MedicationDoseChipsRow(
                              habit: widget.habit,
                              doses: medDoses,
                              log: widget.logsByDate[widget.today],
                              accentColor:
                                  hasArea ? habitColor : c.accentPrimary,
                              onToggleDose:
                                  widget.onToggleMedicationDose != null
                                      ? (idx) => widget.onToggleMedicationDose!(
                                            widget.today,
                                            idx,
                                          )
                                      : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 24,
                    child: showWarningIcon
                        ? Center(
                            child: Tooltip(
                              message: 'Под угрозой',
                              child: Icon(
                                Icons.warning_amber_rounded,
                                size: 20,
                                color: c.textSecondary,
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (var i = 0;
                          i < widget.weekDays.length;
                          i++) ...<Widget>[
                        if (i > 0) SizedBox(width: cellGap),
                        _MatrixDayCell(
                          habit: widget.habit,
                          date: widget.weekDays[i],
                          today: widget.today,
                          log: widget.logsByDate[widget.weekDays[i]],
                          habitColor: hasArea ? habitColor : c.accentPrimary,
                          size: cellSize,
                          onTap: () => widget.onTapDay(widget.weekDays[i]),
                          onLongPress: () =>
                              widget.onLongPressDay(widget.weekDays[i]),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  String _formatQuantLabel(double value, double target, String? unit) {
    String fmt(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
    final suffix = unit != null && unit.isNotEmpty ? ' $unit' : '';
    return '${fmt(value)}/${fmt(target)}$suffix';
  }
}

class _RiskBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _RiskBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(label, style: AppTypography.meta(c).copyWith(color: color));
  }
}

class _MedicationDoseChipsRow extends StatelessWidget {
  final Habit habit;
  final List<String> doses;
  final HabitLog? log;
  final Color accentColor;
  final ValueChanged<int>? onToggleDose;

  const _MedicationDoseChipsRow({
    required this.habit,
    required this.doses,
    required this.log,
    required this.accentColor,
    required this.onToggleDose,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (var i = 0; i < doses.length; i++)
          Builder(
            builder: (_) {
              final taken = HabitEngine.isMedicationDoseDone(habit, log, i);
              return Semantics(checked: taken, child: InkWell(
                onTap: onToggleDose != null
                    ? () {
                        if (PlatformInfo.isMobile) {
                          HapticFeedback.lightImpact();
                        }
                        onToggleDose!(i);
                      }
                    : null,
                child: AnimatedContainer(
                  duration: AppSpacing.anim(context),
                  constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint ? AppSpacing.touchTargetMobile : 32),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: taken
                        ? accentColor.withValues(alpha: c.isLight ? 0.12 : 0.18)
                        : c.controlSurface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: taken
                          ? accentColor.withValues(alpha: 0.7)
                          : c.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        taken
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 13,
                        color: taken ? accentColor : c.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(child: Text(
                        doses[i],
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            fontSize: 13,
                            color: taken ? c.textPrimary : c.textSecondary,
                          ),
                        ),
                      )),
                    ],
                  ),
                ),
              ));
            },
          ),
      ],
    );
  }
}

class _MatrixDayCell extends StatelessWidget {
  final Habit habit;
  final LocalDate date;
  final LocalDate today;
  final HabitLog? log;
  final Color habitColor;
  final double size;
  final bool fillWidth;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _MatrixDayCell({
    required this.habit,
    required this.date,
    required this.today,
    required this.log,
    required this.habitColor,
    required this.size,
    this.fillWidth = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isFuture = date > today;
    final isToday = date == today;
    final completed = HabitEngine.isDayCompleted(habit, log);
    final relapse = HabitEngine.isDayRelapse(habit, log);
    final isQuantPartial = !completed &&
        !relapse &&
        log != null &&
        log!.deletedAt == null &&
        log!.value > 0 &&
        HabitType.fromValue(habit.habitType) == HabitType.quantitative;
    final medDoseCount = HabitEngine.medicationDoseCount(habit);
    final medDoneCount =
        HabitType.fromValue(habit.habitType) == HabitType.medication &&
                medDoseCount > 1
            ? HabitEngine.medicationDosesDoneCount(habit, log)
            : 0;
    final isMedPartial = !completed && medDoneCount > 0;
    final isPartial = isQuantPartial || isMedPartial;

    final double ratio;
    if (isQuantPartial && (habit.targetValue ?? 0) > 0) {
      ratio = (log!.value / habit.targetValue!).clamp(0.15, 0.95);
    } else if (isMedPartial && medDoseCount > 0) {
      ratio = (medDoneCount / medDoseCount).clamp(0.15, 0.95);
    } else {
      ratio = 0.0;
    }

    final isScheduledWeekday =
        HabitScheduleType.fromValue(habit.scheduleType) ==
                HabitScheduleType.specificWeekdays &&
            HabitType.fromValue(habit.habitType) != HabitType.anti &&
            habit.weekdaysMask != null &&
            ((habit.weekdaysMask! & (1 << (date.weekday - 1))) != 0);

    Color bg = isScheduledWeekday
        ? Color.alphaBlend(
            habitColor.withValues(alpha: c.isLight ? 0.10 : 0.11),
            c.subtleBadgeSurface,
          )
        : c.subtleBadgeSurface;
    Color border = isToday
        ? c.textSecondary
        : (isScheduledWeekday
              ? habitColor.withValues(alpha: c.isLight ? 0.42 : 0.34)
              : c.borderSubtle);
    Widget? child;

    if (completed) {
      bg = habitColor.withValues(alpha: 0.22);
      border = habitColor.withValues(alpha: 0.75);
      child = Icon(Icons.check_rounded, size: size * 0.56, color: habitColor);
    } else if (relapse) {
      bg = c.semanticDanger.withValues(alpha: 0.16);
      border = c.semanticDanger.withValues(alpha: 0.65);
      child = Icon(
        Icons.close_rounded,
        size: size * 0.56,
        color: c.semanticDanger,
      );
    } else if (isPartial) {
      bg = c.bgSurface2;
      border = habitColor.withValues(alpha: 0.45);
      child = Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: ratio,
          widthFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: habitColor.withValues(alpha: 0.35),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(5),
              ),
            ),
          ),
        ),
      );
    }

    final isAnti = HabitType.fromValue(habit.habitType) == HabitType.anti;
    final statusLabel = completed
        ? (isAnti ? 'Чистый день' : 'Выполнено')
        : relapse
        ? 'Отмечен случай'
        : isMedPartial
        ? 'Приёмов: $medDoneCount из $medDoseCount'
        : isQuantPartial
        ? '${log!.value} из ${habit.targetValue ?? 1} ${habit.unit ?? ''}'
              .trim()
        : 'Не отмечено';
    final tooltip = isFuture
        ? date.formatShortRussian()
        : (isAnti
              ? '${date.formatShortRussian()} · $statusLabel\nВыбрать отметку'
              : '${date.formatShortRussian()} · $statusLabel');

    return Semantics(
      button: true,
      enabled: !isFuture,
      label: '${habit.name}, ${date.formatShortRussian()}: $statusLabel',
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: FocusableActionDetector(
          enabled: !isFuture,
          mouseCursor:
              isFuture ? SystemMouseCursors.basic : SystemMouseCursors.click,
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                if (!isFuture) onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isFuture
                ? null
                : () {
                    if (PlatformInfo.isMobile) {
                      HapticFeedback.lightImpact();
                    }
                    onTap();
                  },
            onLongPress: isFuture ? null : onLongPress,
            onSecondaryTap: isFuture ? null : onLongPress,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: fillWidth ? 0 : size,
                minHeight: fillWidth ? AppSpacing.touchTargetMobile : size,
              ),
              child: Center(
                child: Opacity(
                  opacity: isFuture ? 0.35 : 1.0,
                  child: AnimatedContainer(
                    duration: AppSpacing.anim(context),
                    curve: AppSpacing.animCurve,
                    width: fillWidth ? double.infinity : size,
                    height: size,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(fillWidth ? 10 : 6),
                      border: Border.all(
                        color: border,
                        width: isToday && !completed && !relapse ? 1.5 : 1,
                      ),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
