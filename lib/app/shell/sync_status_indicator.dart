import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_controls.dart';
import '../../data/sync/sync_providers.dart';
import '../../data/sync/sync_status.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Combined sync status & manual sync trigger row (UX-03).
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
    final status = ref.watch(syncStatusProvider);
    final isSyncing = status.state == SyncConnectionState.syncing;
    final isError = status.state == SyncConnectionState.error;

    final Color dotColor = switch (status.state) {
      SyncConnectionState.localOnly => c.textMuted,
      SyncConnectionState.synced => c.semanticSuccess,
      SyncConnectionState.syncing => c.accentPrimary,
      SyncConnectionState.error => c.semanticWarning,
    };

    void triggerSync() {
      if (isSyncing) return;
      ref.read(syncCoordinatorProvider).syncNow();
    }

    if (compact) {
      return Semantics(
        button: true,
        label: status.label,
        child: Tooltip(
          message: isError
              ? '${status.label} · Повторить'
              : '${status.label} · Настроить',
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
            label: '${status.label}. Открыть настройки синхронизации',
            child: Tooltip(
              message: 'Настройки синхронизации',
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
                          status.label,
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
              : (isError ? 'Повторить синхронизацию' : 'Синхронизировать'),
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
}
