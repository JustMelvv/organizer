import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import 'multiwork_providers.dart';

/// Opens the per-project notification preferences dialog.
Future<void> showProjectNotificationSettingsDialog(
  BuildContext context, {
  required Project project,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => ProjectNotificationSettingsDialog(project: project),
  );
}

/// Dialog for configuring per-project notification rules stored locally in
/// `local_prefs`. Supports a master switch, granular task/member toggles, and
/// suppressing self-authored actions.
class ProjectNotificationSettingsDialog extends ConsumerStatefulWidget {
  final Project project;

  /// Optional initial override (handy for isolated widget tests without DB).
  final ProjectNotificationSettings? initialSettings;

  /// Optional persistence callback overriding [projectNotificationSettingsStoreProvider].
  final Future<void> Function(ProjectNotificationSettings settings)? onChanged;

  const ProjectNotificationSettingsDialog({
    super.key,
    required this.project,
    this.initialSettings,
    this.onChanged,
  });

  @override
  ConsumerState<ProjectNotificationSettingsDialog> createState() =>
      _ProjectNotificationSettingsDialogState();
}

class _ProjectNotificationSettingsDialogState
    extends ConsumerState<ProjectNotificationSettingsDialog> {
  ProjectNotificationSettings _settings = ProjectNotificationSettings.defaults;
  bool _loaded = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSettings != null) {
      _settings = widget.initialSettings!;
      _loaded = true;
    } else {
      _loadFromStore();
    }
  }

  Future<void> _loadFromStore() async {
    try {
      final loaded = await ref
          .read(projectNotificationSettingsStoreProvider)
          .load(widget.project.id);
      if (!mounted) return;
      setState(() {
        _settings = loaded;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loaded = true);
    }
  }

  Future<void> _update(ProjectNotificationSettings next) async {
    setState(() => _settings = next);
    try {
      if (widget.onChanged != null) {
        await widget.onChanged!(next);
      } else {
        await ref
            .read(projectNotificationSettingsStoreProvider)
            .save(widget.project.id, next);
      }
    } catch (_) {
      // Keep UI responsive; persistence errors should not lock the modal.
    }
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    safePopModalRoute<void>(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < AppSpacing.desktopBreakpoint;
    final masterOn = _settings.enabled;

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              masterOn
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              size: 18,
              color: masterOn ? c.accentPrimary : c.textMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Уведомления проекта',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    '«${widget.project.name}»',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppIconButton(
              icon: Icons.close_rounded,
              tooltip: 'Закрыть',
              onPressed: _close,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSurface1,
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusControl),
                    border: Border.all(
                      color: masterOn ? c.borderStrong : c.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: _NotificationSwitchRow(
                    switchKey: const ValueKey('project_notif_master_switch'),
                    label: 'Включить уведомления',
                    subtitle: 'Все уведомления для этого проекта',
                    value: _settings.enabled,
                    enabled: _loaded,
                    bold: true,
                    onChanged: (v) => _update(_settings.copyWith(enabled: v)),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'События задач',
                  style: AppTypography.sectionTitle(c).copyWith(
                    color: masterOn ? c.textSecondary : c.textMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_task_created'),
                  label: 'Добавление новой задачи',
                  subtitle: 'Когда участник добавляет задачу в проект',
                  value: _settings.onTaskCreated,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onTaskCreated: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_assigned_to_me'),
                  label: 'Назначение меня исполнителем',
                  subtitle: 'Когда задачу назначают на вас',
                  value: _settings.onTaskAssignedToMe,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onTaskAssignedToMe: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_my_task_completed'),
                  label: 'Выполнение моей задачи',
                  subtitle: 'Где вы создатель или исполнитель',
                  value: _settings.onMyTaskCompleted,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onMyTaskCompleted: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_any_task_completed'),
                  label: 'Выполнение любой задачи',
                  subtitle: 'Завершение любых задач в проекте',
                  value: _settings.onAnyTaskCompleted,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onAnyTaskCompleted: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_task_updated'),
                  label: 'Изменение задачи',
                  subtitle: 'Описание, срок, приоритет или секция',
                  value: _settings.onTaskUpdated,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onTaskUpdated: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_task_deleted'),
                  label: 'Удаление задачи',
                  value: _settings.onTaskDeleted,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onTaskDeleted: v)),
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: c.borderSubtle, height: 1),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Участники и фильтр',
                  style: AppTypography.sectionTitle(c).copyWith(
                    color: masterOn ? c.textSecondary : c.textMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_member_changed'),
                  label: 'Изменение участников',
                  subtitle: 'Присоединение, выход или смена прав',
                  value: _settings.onMemberChanged,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onMemberChanged: v)),
                ),
                _NotificationSwitchRow(
                  switchKey: const ValueKey('project_notif_only_from_others'),
                  label: 'Только от других участников',
                  subtitle: 'Не уведомлять о собственных действиях',
                  value: _settings.onlyFromOthers,
                  enabled: _loaded && masterOn,
                  onChanged: (v) =>
                      _update(_settings.copyWith(onlyFromOthers: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Divider(color: c.borderSubtle, height: 1),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _settings.summaryRu(),
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            ),
            AppButton(
              label: 'Готово',
              variant: AppButtonVariant.primary,
              onPressed: _close,
            ),
          ],
        ),
      ],
    );

    if (isMobile) {
      return Dialog.fullscreen(
        backgroundColor: c.cardSurface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: body,
          ),
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      backgroundColor: c.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
        side: BorderSide(color: c.borderStrong, width: 1),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: (size.height - 48).clamp(320.0, 720.0),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: body,
        ),
      ),
    );
  }
}

class _NotificationSwitchRow extends StatelessWidget {
  final Key? switchKey;
  final String label;
  final String? subtitle;
  final bool value;
  final bool enabled;
  final bool bold;
  final ValueChanged<bool> onChanged;

  const _NotificationSwitchRow({
    this.switchKey,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.subtitle,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final minHeight = isMobile ? 52.0 : 42.0;

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: enabled ? () => onChanged(!value) : null,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        splashFactory: NoSplash.splashFactory,
        hoverColor: enabled ? c.hoverFill : null,
        highlightColor: enabled ? c.pressedFill : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: (isMobile
                                ? AppTypography.bodyMobile(c)
                                : AppTypography.bodyDesktop(c))
                            .copyWith(
                          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                          color: enabled ? c.textPrimary : c.textMuted,
                        ),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          style: AppTypography.meta(c).copyWith(
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Switch.adaptive(
                  key: switchKey,
                  value: value,
                  onChanged: enabled ? onChanged : null,
                  activeTrackColor: c.accentPrimary,
                  activeThumbColor: c.accentForeground,
                  inactiveTrackColor: c.controlSurface,
                  inactiveThumbColor: enabled ? c.textSecondary : c.textMuted,
                  trackOutlineColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected) && enabled) {
                      return c.accentPrimary;
                    }
                    return enabled ? c.borderStrong : c.borderSubtle;
                  }),
                  trackOutlineWidth: const WidgetStatePropertyAll(1.0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
