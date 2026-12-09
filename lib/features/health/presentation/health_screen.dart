import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../platform/platform_info.dart';
import '../domain/health_analytics.dart';
import 'health_correlations_view.dart';
import 'health_providers.dart';
import 'widgets/daily_note_editor_screen.dart';

/// Main screen for Life OS module «Здоровье и состояние».
class HealthScreen extends ConsumerStatefulWidget {
  const HealthScreen({super.key});

  @override
  ConsumerState<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends ConsumerState<HealthScreen> {
  void _haptic() {
    if (PlatformInfo.isMobile) {
      HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final today = LocalDate.today();

    final mode = ref.watch(healthScreenModeProvider);
    final selectedDate = ref.watch(selectedHealthDateProvider);
    final logsMap = ref.watch(healthLogsMapProvider);
    final summary7d = HealthAnalyticsEngine.summarizePeriod(
      logsByDate: logsMap,
      today: today,
      days: 7,
    );

    final currentLog = logsMap[selectedDate];
    final activeLog =
        (currentLog != null && currentLog.deletedAt == null) ? currentLog : null;

    final repo = ref.read(healthRepositoryProvider);

    final modeSwitcher = AppSegmentedControl<HealthScreenMode>(
      items: <({HealthScreenMode value, String label})>[
        for (final m in HealthScreenMode.values) (value: m, label: m.label),
      ],
      selected: mode,
      onChanged: (m) => ref.read(healthScreenModeProvider.notifier).setMode(m),
    );

    final subtitle = summary7d.avgSleepHours != null
        ? '7 дн: средний сон ${summary7d.avgSleepHours!.toStringAsFixed(1)} ч'
        : 'Ежедневный трекер сна и заметок';

    final weekDays = selectedDate.weekDays;

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ScreenHeader(
              title: 'Здоровье и состояние',
              subtitle: isCompact ? null : subtitle,
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.pagePadding(isDesktop),
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: c.bgCanvas,
                border: Border(
                  bottom: BorderSide(color: c.borderSubtle, width: 1),
                ),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: modeSwitcher,
              ),
            ),
            if (mode == HealthScreenMode.correlations)
              const Expanded(child: HealthCorrelationsView())
            else
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.pagePadding(isDesktop),
                    vertical: AppSpacing.lg,
                  ),
                  children: <Widget>[
                    // Date navigator + Mon..Sun strip
                    Row(
                      children: <Widget>[
                        AppIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Предыдущий день',
                          onPressed: () => ref
                              .read(selectedHealthDateProvider.notifier)
                              .shiftDays(-1),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime(
                                  selectedDate.year,
                                  selectedDate.month,
                                  selectedDate.day,
                                ),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(
                                  today.year,
                                  today.month,
                                  today.day,
                                ),
                              );
                              if (picked != null && context.mounted) {
                                ref
                                    .read(selectedHealthDateProvider.notifier)
                                    .select(LocalDate.fromDateTime(picked));
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.calendar_today_rounded,
                                    size: 14,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      selectedDate.formatFullRussian(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.sectionTitle(c)
                                          .copyWith(
                                        color: c.textPrimary,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (selectedDate != today)
                          AppButton(
                            label: 'Сегодня',
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.ghost,
                            onPressed: () => ref
                                .read(selectedHealthDateProvider.notifier)
                                .resetToToday(),
                          ),
                        const SizedBox(width: 6),
                        AppIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Следующий день',
                          onPressed: selectedDate >= today
                              ? null
                              : () => ref
                                  .read(selectedHealthDateProvider.notifier)
                                  .shiftDays(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        for (var i = 0; i < weekDays.length; i++) ...<Widget>[
                          Expanded(
                            child: _WeekDaySelectorCell(
                              weekdayLabel: LocalDate.shortWeekdayNames[i],
                              date: weekDays[i],
                              isSelected: weekDays[i] == selectedDate,
                              isFuture: weekDays[i] > today,
                              hasLog: logsMap[weekDays[i]] != null &&
                                  logsMap[weekDays[i]]!.deletedAt == null,
                              onTap: () {
                                if (weekDays[i] <= today) {
                                  ref
                                      .read(selectedHealthDateProvider.notifier)
                                      .select(weekDays[i]);
                                }
                              },
                            ),
                          ),
                          if (i < 6) const SizedBox(width: 6),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Sleep card
                    AppSurface(
                      level: AppSurfaceLevel.surface1,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'Сон',
                                style: AppTypography.sectionTitle(c).copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                              if (activeLog?.sleepHours != null ||
                                  activeLog?.sleepQuality != null)
                                AppButton(
                                  label: 'Сбросить',
                                  size: AppButtonSize.sm,
                                  variant: AppButtonVariant.ghost,
                                  onPressed: () {
                                    _haptic();
                                    repo.clearSleep(selectedDate);
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Sleep stepper (clearly separated from preset pills)
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: c.bgSurface1,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusControl,
                              ),
                              border: Border.all(
                                color: c.borderSubtle,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                AppButton(
                                  label: '− 0.5 ч',
                                  size: AppButtonSize.sm,
                                  onPressed: () {
                                    _haptic();
                                    final cur = activeLog?.sleepHours ?? 7.5;
                                    repo.setSleep(
                                      selectedDate,
                                      sleepHours: (cur - 0.5).clamp(0.0, 16.0),
                                    );
                                  },
                                ),
                                Expanded(
                                  child: Text(
                                    activeLog?.sleepHours != null
                                        ? '${activeLog!.sleepHours!.toStringAsFixed(1)} ч'
                                        : '— ч',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.tabular(
                                      AppTypography.sectionTitle(c).copyWith(
                                        fontSize: 16,
                                        color: activeLog?.sleepHours != null
                                            ? c.textPrimary
                                            : c.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                                AppButton(
                                  label: '+ 0.5 ч',
                                  size: AppButtonSize.sm,
                                  onPressed: () {
                                    _haptic();
                                    final cur = activeLog?.sleepHours ?? 7.0;
                                    repo.setSleep(
                                      selectedDate,
                                      sleepHours: (cur + 0.5).clamp(0.0, 16.0),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Быстрый выбор',
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11,
                              color: c.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final preset in const <double>[
                                6.0,
                                7.0,
                                7.5,
                                8.0,
                                9.0,
                              ])
                                _MiniChoiceChip(
                                  label: preset == preset.roundToDouble()
                                      ? '${preset.toInt()} ч'
                                      : '$preset ч',
                                  selected: activeLog?.sleepHours == preset,
                                  centered: true,
                                  onTap: () {
                                    _haptic();
                                    if (activeLog?.sleepHours == preset) {
                                      repo.clearSleepHours(selectedDate);
                                    } else {
                                      repo.setSleep(
                                        selectedDate,
                                        sleepHours: preset,
                                      );
                                    }
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text('Качество сна (1–5)', style: AppTypography.meta(c)),
                          const SizedBox(height: 8),
                          RatingSquarePicker(
                            value: activeLog?.sleepQuality,
                            onSelect: (v) {
                              _haptic();
                              if (activeLog?.sleepQuality == v) {
                                repo.clearSleepQuality(selectedDate);
                              } else {
                                repo.setSleep(selectedDate, sleepQuality: v);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Daily note card -> opens full-screen Markdown editor
                    AppSurface(
                      level: AppSurfaceLevel.surface1,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      onTap: () => openDailyNoteEditor(context, selectedDate),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.edit_note_rounded,
                                size: 18,
                                color: (activeLog?.notesMd?.trim().isNotEmpty ??
                                        false)
                                    ? c.accentPrimary
                                    : c.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Заметка дня',
                                style: AppTypography.sectionTitle(c).copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                (activeLog?.notesMd?.trim().isNotEmpty ?? false)
                                    ? 'Открыть'
                                    : 'Написать',
                                style: AppTypography.meta(c).copyWith(
                                  color: c.accentPrimary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: c.accentPrimary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (activeLog?.notesMd?.trim().isNotEmpty ?? false)
                                ? activeLog!.notesMd!.trim()
                                : 'Добавить заметку за ${selectedDate.formatShortRussian()}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyDesktop(c).copyWith(
                              fontSize: 13,
                              color: (activeLog?.notesMd?.trim().isNotEmpty ??
                                      false)
                                  ? c.textSecondary
                                  : c.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekDaySelectorCell extends StatelessWidget {
  final String weekdayLabel;
  final LocalDate date;
  final bool isSelected;
  final bool isFuture;
  final bool hasLog;
  final VoidCallback onTap;

  const _WeekDaySelectorCell({
    required this.weekdayLabel,
    required this.date,
    required this.isSelected,
    required this.isFuture,
    required this.hasLog,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isFuture ? null : onTap,
      child: AnimatedContainer(
        duration: AppSpacing.anim(context),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? c.selectedSurface : c.controlSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: isSelected ? c.accentPrimary : c.borderSubtle,
            width: 1,
          ),
        ),
        child: Column(
          children: <Widget>[
            Text(
              weekdayLabel,
              style: AppTypography.meta(c).copyWith(
                fontSize: 10.5,
                color: isFuture ? c.textMuted : c.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${date.day}',
              style: AppTypography.meta(c).copyWith(
                color: isSelected
                    ? c.textPrimary
                    : (isFuture ? c.textMuted : c.textSecondary),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasLog ? c.accentPrimary : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool centered;

  const _MiniChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppChoiceChip(
      label: label,
      selected: selected,
      onTap: onTap,
      centered: centered,
      activeBorderColor: c.borderStrong,
    );
  }
}
