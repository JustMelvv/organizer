import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/theme_provider.dart';
import '../db/app_database.dart';
import '../db/database_provider.dart';
import '../db/trash_service.dart';
import 'local_backup_service.dart';
import 'sync_coordinator.dart';
import 'sync_status.dart';

/// Reactive singleton stream of [AppSettingsRecord].
final appSettingsProvider = StreamProvider<AppSettingsRecord?>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.appSettings)
        ..where((s) => s.id.equals('singleton')))
      .watchSingleOrNull();
});

/// Syncs persisted [AppSettingsRecord.accentColorToken] with [accentPresetProvider].
final syncedAccentBridgeProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<AppSettingsRecord?>>(appSettingsProvider, (_, next) {
    final token = next.asData?.value?.accentColorToken;
    if (token != null) {
      final preset = AccentPreset.fromToken(token);
      if (ref.read(accentPresetProvider) != preset) {
        Future<void>.microtask(() {
          ref.read(accentPresetProvider.notifier).setPreset(preset);
        });
      }
    }
  });
});

/// Central mutation and Syncthing synchronization coordinator.
final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final db = ref.watch(databaseProvider);
  final statusNotifier = ref.read(syncStatusProvider.notifier);

  final coordinator = SyncCoordinator(
    db: db,
    onStatusChanged: statusNotifier.update,
  );
  ref.onDispose(() {
    coordinator.dispose();
  });
  return coordinator;
});

final localBackupServiceProvider = Provider<LocalBackupService>((ref) {
  final db = ref.watch(databaseProvider);
  return LocalBackupService(db: db);
});

final trashServiceProvider = Provider<TrashService>((ref) {
  final db = ref.watch(databaseProvider);
  return TrashService(db);
});
