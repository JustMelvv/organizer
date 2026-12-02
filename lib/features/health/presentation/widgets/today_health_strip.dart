import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../platform/platform_info.dart';
import '../health_providers.dart';
import 'daily_note_editor_screen.dart';

/// Compact daily check-in strip embedded in `TodayScreen` (`PLAN.md` §9.2).
class TodayHealthStrip extends ConsumerStatefulWidget {
  const TodayHealthStrip({super.key});

  @override
  ConsumerState<TodayHealthStrip> createState() => _TodayHealthStripState();
}

class _TodayHealthStripState extends ConsumerState<TodayHealthStrip> {
  bool _expanded = false;

  void _haptic() {
    if (PlatformInfo.isMobile) {
      HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = LocalDate.today();
    final logsMap = ref.watch(healthLogsMapProvider);
    final log = logsMap[today];
    final repo = ref.read(healthRepositoryProvider);

    final activeLog = (log != null && log.deletedAt == null) ? log : null;
    final hasNote = activeLog?.notesMd?.trim().isNotEmpty ?? false;
    final summaryParts = <String>[
      if (activeLog?.sleepHours != null)
        'Сон ${activeLog!.sleepHours!.toStringAsFixed(1)} ч',
      if (activeLog?.energy != null) 'Энергия ${activeLog!.energy}/5',
      if (activeLog?.mood != null) 'Настр. ${activeLog!.mood}/5',
      if (activeLog?.workoutFlag == true) 'Тренировка',
      if (hasNote) 'Заметка',
    ];
    final summaryText = summaryParts.isEmpty
        ? 'Отметить сон и состояние'
        : summaryParts.join(' · ');

    // Exact width matching 5 squares * 36 + 4 gaps * 6 = 204px so sleep stepper,
    // energy 1..5, and mood 1..5 align flush on both left and right edges.
    const double rightColumnWidth = 204.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: <Widget>[
              Icon(
                _expanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 16,
                color: c.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                'Сон и энергия',
                style: AppTypography.sectionTitle(c),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  summaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta(c).copyWith(
                    color: summaryParts.isEmpty ? c.textMuted : c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_expanded) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.bgSurface1,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: c.borderSubtle, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Row 1: Sleep hours stepper aligned right to match 1..5 grid
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Сон',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: rightColumnWidth,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.bgSurface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Row(
                        children: <Widget>[
                          _StepperSegmentBtn(
                            icon: Icons.remove_rounded,
                            isLeft: true,
                            onTap: () {
                              _haptic();
                              final cur = activeLog?.sleepHours ?? 7.5;
                              repo.setSleep(
                                today,
                                sleepHours: (cur - 0.5).clamp(0.0, 16.0),
                              );
                            },
                          ),
                          Container(width: 1, height: 20, color: c.borderSubtle),
                          Expanded(
                            child: Center(
                              child: Text(
                                activeLog?.sleepHours != null
                                    ? '${activeLog!.sleepHours!.toStringAsFixed(1)} ч'
                                    : '—',
                                style: AppTypography.tabular(
                                  AppTypography.meta(c).copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(width: 1, height: 20, color: c.borderSubtle),
                          _StepperSegmentBtn(
                            icon: Icons.add_rounded,
                            isLeft: false,
                            onTap: () {
                              _haptic();
                              final cur = activeLog?.sleepHours ?? 7.0;
                              repo.setSleep(
                                today,
                                sleepHours: (cur + 0.5).clamp(0.0, 16.0),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Row 2: Energy 1..5 flush right
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Энергия',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RatingSquarePicker(
                      value: activeLog?.energy,
                      compact: true,
                      compactSize: 36,
                      compactGap: 6,
                      onSelect: (v) {
                        _haptic();
                        repo.setEnergy(
                          today,
                          activeLog?.energy == v ? null : v,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Row 3: Mood 1..5 flush right, aligned directly below Energy
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Настроение',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RatingSquarePicker(
                      value: activeLog?.mood,
                      compact: true,
                      compactSize: 36,
                      compactGap: 6,
                      onSelect: (v) {
                        _haptic();
                        repo.setMood(today, activeLog?.mood == v ? null : v);
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(color: c.borderSubtle, height: 1),
                ),
                // Row 4: Equal-width Workout toggle & Daily Markdown Note launcher
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          _haptic();
                          repo.setWorkout(
                            today,
                            workoutFlag: !(activeLog?.workoutFlag ?? false),
                            workoutType: activeLog?.workoutType,
                          );
                        },
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: activeLog?.workoutFlag == true
                                ? c.semanticSuccess.withValues(alpha: c.isLight ? 0.10 : 0.14)
                                : c.controlSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
                            border: Border.all(
                              color: activeLog?.workoutFlag == true
                                  ? c.semanticSuccess.withValues(alpha: 0.5)
                                  : c.borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(
                                activeLog?.workoutFlag == true
                                    ? Icons.fitness_center_rounded
                                    : Icons.fitness_center_outlined,
                                size: 15,
                                color: activeLog?.workoutFlag == true
                                    ? c.semanticSuccess
                                    : c.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Тренировка',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c).copyWith(
                                    color: activeLog?.workoutFlag == true
                                        ? c.semanticSuccess
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          _haptic();
                          openDailyNoteEditor(context, today);
                        },
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: hasNote
                                ? c.selectedSurface
                                : c.controlSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
                            border: Border.all(
                              color: hasNote
                                  ? c.accentPrimary.withValues(alpha: 0.45)
                                  : c.borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(
                                Icons.edit_note_rounded,
                                size: 17,
                                color: hasNote
                                    ? c.accentPrimary
                                    : c.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Заметка дня',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.meta(c).copyWith(
                                    color: hasNote
                                        ? c.accentPrimary
                                        : c.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StepperSegmentBtn extends StatelessWidget {
  final IconData icon;
  final bool isLeft;
  final VoidCallback onTap;

  const _StepperSegmentBtn({
    required this.icon,
    required this.isLeft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.horizontal(
            left: isLeft ? const Radius.circular(7) : Radius.zero,
            right: isLeft ? Radius.zero : const Radius.circular(7),
          ),
        ),
        child: Icon(icon, size: 17, color: c.textPrimary),
      ),
    );
  }
}
