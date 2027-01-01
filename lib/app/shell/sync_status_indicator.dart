import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_controls.dart';
import '../../data/sync/sync_providers.dart';
import '../../data/sync/sync_status.dart';
import '../../features/multiwork/multiwork_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Combined personal + Multiwork project sync status & manual sync trigger row.
class SyncStatusIndicator extends ConsumerWidget {
  final bool compact;
  final VoidCallback? onTap;

  const SyncStatusIndicator({
    super.key,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final personal = ref.watch(syncStatusProvider);
    final projectSnapshot = ref.watch(projectSyncStatusProvider);
    // Keep the Multiwork background sync engine running even when personal sync is off.
    ref.watch(projectSyncCoordinatorProvider);

    final hasPersonal = personal.state != SyncConnectionState.localOnly;
    final hasProjects = projectSnapshot.hasConfiguredProjects;
    final project = projectSnapshot.status;

    final SyncStatusSnapshot effectiveStatus;
    final String displayLabel;
    final String tooltipDetail;

    if (!hasPersonal && hasProjects) {
      effectiveStatus = project;
      displayLabel = switch (project.state) {
        SyncConnectionState.syncing => 'Синхронизация проекта…',
        SyncConnectionState.error => 'Ошибка · проект',
        SyncConnectionState.synced => project.hasPendingChanges
            ? 'Отправка · проект'
            : 'Синхронизировано · проект',
        SyncConnectionState.localOnly => project.label,
      };
      tooltipDetail = switch (project.state) {
        SyncConnectionState.error =>
          project.errorMessage ?? 'Ошибка синхронизации проекта',
        _ => displayLabel,
      };
    } else if (hasPersonal && hasProjects) {
      final anySyncing = personal.state == SyncConnectionState.syncing ||
          project.state == SyncConnectionState.syncing;
      final personalError = personal.state == SyncConnectionState.error;
      final projectError = project.state == SyncConnectionState.error;
      final latestSync = _latestDate(personal.lastSyncAt, project.lastSyncAt);
      final anyPending = personal.hasPendingChanges || project.hasPendingChanges;

      if (anySyncing) {
        effectiveStatus = SyncStatusSnapshot(
          state: SyncConnectionState.syncing,
          lastSyncAt: latestSync,
          hasPendingChanges: anyPending,
        );
        displayLabel = 'Синхронизация…';
        tooltipDetail = displayLabel;
      } else if (personalError || projectError) {
        final msg = personalError
            ? (personal.errorMessage ?? 'Ошибка синхронизации')
            : (project.errorMessage ?? 'Ошибка · проект');
        effectiveStatus = SyncStatusSnapshot(
          state: SyncConnectionState.error,
          lastSyncAt: latestSync,
          errorMessage: msg,
          hasPendingChanges: anyPending,
        );
        displayLabel = msg;
        tooltipDetail = msg;
      } else {
        effectiveStatus = SyncStatusSnapshot(
          state: SyncConnectionState.synced,
          lastSyncAt: latestSync,
          hasPendingChanges: anyPending,
        );
        displayLabel = effectiveStatus.label;
        tooltipDetail = displayLabel;
      }
    } else {
      effectiveStatus = personal;
      displayLabel = personal.label;
      tooltipDetail = personal.label;
    }

    final isSyncing = effectiveStatus.state == SyncConnectionState.syncing;
    final isError = effectiveStatus.state == SyncConnectionState.error;

    final Color dotColor = switch (effectiveStatus.state) {
      SyncConnectionState.localOnly => c.textMuted,
      SyncConnectionState.synced => c.semanticSuccess,
      SyncConnectionState.syncing => c.accentPrimary,
      SyncConnectionState.error => c.semanticWarning,
    };

    void triggerSync() {
      if (isSyncing) return;
      if (hasPersonal) {
        ref.read(syncCoordinatorProvider).syncNow();
      }
      if (hasProjects) {
        ref.read(projectSyncCoordinatorProvider).syncAllProjects();
      }
      if (!hasPersonal && !hasProjects) {
        ref.read(syncCoordinatorProvider).syncNow();
      }
    }

    if (compact) {
      return Semantics(
        button: true,
        label: tooltipDetail,
        child: Tooltip(
          message: isError
              ? '$tooltipDetail · Повторить'
              : '$tooltipDetail · Настроить',
          child: InkWell(
            onTap: isError ? triggerSync : onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            button: onTap != null,
            label: '$tooltipDetail. Открыть настройки синхронизации',
            child: Tooltip(
              message: isError ? tooltipDetail : 'Настройки синхронизации',
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.meta(c).copyWith(
                            color: isError
                                ? c.semanticWarning
                                : c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AppIconButton(
          icon: isError ? Icons.refresh_rounded : Icons.sync_rounded,
          tooltip: isSyncing
              ? 'Синхронизация…'
              : (isError
                  ? 'Повторить синхронизацию'
                  : (hasProjects && !hasPersonal
                      ? 'Синхронизировать проекты'
                      : 'Синхронизировать')),
          size: 32,
          iconSize: 16,
          iconColor: isError
              ? c.semanticWarning
              : (isSyncing ? c.textMuted : c.textSecondary),
          onPressed: isSyncing ? null : triggerSync,
        ),
      ],
    );
  }

  static DateTime? _latestDate(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }
}
