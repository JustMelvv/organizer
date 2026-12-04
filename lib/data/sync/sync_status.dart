import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Syncthing synchronization status shown in the sidebar and drawer.
enum SyncConnectionState {
  localOnly,
  synced,
  syncing,
  error,
}

@immutable
class SyncStatusSnapshot {
  final SyncConnectionState state;
  final DateTime? lastSyncAt;
  final String? errorMessage;
  final bool hasPendingChanges;

  const SyncStatusSnapshot({
    this.state = SyncConnectionState.localOnly,
    this.lastSyncAt,
    this.errorMessage,
    this.hasPendingChanges = false,
  });

  String get label {
    return switch (state) {
      SyncConnectionState.localOnly => 'Локальный режим',
      SyncConnectionState.syncing => 'Синхронизация...',
      SyncConnectionState.synced =>
        hasPendingChanges ? 'Отправка изменений...' : _formatSyncedLabel(),
      SyncConnectionState.error => errorMessage ?? 'Ошибка синхронизации',
    };
  }

  String _formatSyncedLabel() {
    final ts = lastSyncAt;
    if (ts == null) return 'Синхронизировано';
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 45) return 'Синхронизировано только что';
    if (diff.inMinutes < 60) {
      return 'Синхронизировано ${diff.inMinutes} мин назад';
    }
    if (diff.inHours < 24) {
      return 'Синхронизировано ${diff.inHours} ч назад';
    }
    return 'Синхронизировано';
  }
}

class SyncStatusNotifier extends Notifier<SyncStatusSnapshot> {
  @override
  SyncStatusSnapshot build() => const SyncStatusSnapshot();

  void update(SyncStatusSnapshot snapshot) {
    state = snapshot;
  }
}

final syncStatusProvider =
    NotifierProvider<SyncStatusNotifier, SyncStatusSnapshot>(
  SyncStatusNotifier.new,
);
