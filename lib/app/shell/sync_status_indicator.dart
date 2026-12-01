import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/sync_status.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Compact Syncthing status indicator (green/grey/amber dot + status label).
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

    final Color dotColor = switch (status.state) {
      SyncConnectionState.localOnly => c.textMuted,
      SyncConnectionState.synced => c.semanticSuccess,
      SyncConnectionState.syncing => c.accentPrimary,
      SyncConnectionState.error => c.semanticWarning,
    };

    final widget = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 0 : 10,
        vertical: 7,
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment:
            compact ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          if (!compact) ...<Widget>[
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(
                  color: status.state == SyncConnectionState.error
                      ? c.semanticWarning
                      : c.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return Tooltip(message: status.label, child: widget);
    }

    return Semantics(
      button: true,
      label: status.label,
      child: Tooltip(
        message: status.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: widget,
          ),
        ),
      ),
    );
  }
}
