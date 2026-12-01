import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state/ui_prefs_provider.dart';
import '../../core/date/local_date.dart';
import '../../features/health/data/health_repository.dart';
import '../../features/health/presentation/health_providers.dart';
import '../platform_info.dart';

enum HealthConnectAvailability { available, updateRequired, unavailable }

class HealthConnectSyncResult {
  final bool synced;
  final int daysUpdated;
  final double? latestSleepHours;
  final String? errorMessage;

  const HealthConnectSyncResult({
    required this.synced,
    this.daysUpdated = 0,
    this.latestSleepHours,
    this.errorMessage,
  });
}

/// Bridges Android Health Connect (Mi Fitness / Zepp Life / Mi Band data)
/// into the local Organizer health log database.
class HealthConnectService {
  static const MethodChannel _channel = MethodChannel(
    'dev.personal.personal_os/health_connect',
  );

  final HealthRepository healthRepo;
  final UiPrefsNotifier uiPrefsNotifier;
  final UiPrefsState Function() readPrefs;

  bool _syncInFlight = false;

  HealthConnectService({
    required this.healthRepo,
    required this.uiPrefsNotifier,
    required this.readPrefs,
  });

  static bool get isSupportedRuntime =>
      PlatformInfo.isAndroid &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      !WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Future<HealthConnectAvailability> getAvailability() async {
    if (!isSupportedRuntime) return HealthConnectAvailability.unavailable;
    try {
      final raw = await _channel.invokeMethod<String>('isAvailable');
      return switch (raw) {
        'available' => HealthConnectAvailability.available,
        'update_required' => HealthConnectAvailability.updateRequired,
        _ => HealthConnectAvailability.unavailable,
      };
    } catch (_) {
      return HealthConnectAvailability.unavailable;
    }
  }

  Future<bool> hasPermissions() async {
    if (!isSupportedRuntime) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermissions') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    if (!isSupportedRuntime) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermissions') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Syncs sleep/workout/weight from Health Connect (Mi Band) at most once per day
  /// automatically, or immediately when [force] is true.
  Future<HealthConnectSyncResult> autoSyncIfNeeded({
    bool force = false,
  }) async {
    if (!isSupportedRuntime) {
      return const HealthConnectSyncResult(synced: false);
    }
    if (_syncInFlight) {
      return const HealthConnectSyncResult(synced: false);
    }

    final prefs = readPrefs();
    final todayIso = LocalDate.today().toIsoString();
    if (!force) {
      if (!prefs.healthConnectEnabled) {
        return const HealthConnectSyncResult(synced: false);
      }
      if (prefs.lastHealthConnectSyncDate == todayIso) {
        return const HealthConnectSyncResult(synced: false);
      }
    }

    _syncInFlight = true;
    try {
      final avail = await getAvailability();
      if (avail != HealthConnectAvailability.available) {
        return HealthConnectSyncResult(
          synced: false,
          errorMessage: avail == HealthConnectAvailability.updateRequired
              ? 'Требуется установить/обновить Health Connect'
              : 'Health Connect недоступен на этом устройстве',
        );
      }

      var permitted = await hasPermissions();
      if (!permitted && force) {
        permitted = await requestPermissions();
      }
      if (!permitted) {
        return const HealthConnectSyncResult(
          synced: false,
          errorMessage: 'Нет разрешений Health Connect на чтение сна/тренировок',
        );
      }

      final rawList = await _channel.invokeMethod<List<Object?>>(
        'syncRecentDays',
        <String, Object?>{'days': force ? 7 : 3},
      );
      final entries = rawList ?? const <Object?>[];

      int updated = 0;
      double? latestSleep;
      for (final entry in entries) {
        if (entry is! Map) continue;
        final dateKey = entry['dateKey']?.toString();
        final date = LocalDate.tryParse(dateKey);
        if (date == null) continue;

        final sleep = (entry['sleepHours'] as num?)?.toDouble();
        final workoutFlag = entry['workoutFlag'] == true;
        final workoutType = entry['workoutType']?.toString();
        final weightKg = (entry['weightKg'] as num?)?.toDouble();

        final patch = <String, Object?>{};
        if (sleep != null && sleep > 0) {
          patch['sleepHours'] = sleep.clamp(0.0, 24.0);
          latestSleep = sleep;
        }
        if (workoutFlag) {
          patch['workoutFlag'] = true;
          if (workoutType != null && workoutType.isNotEmpty) {
            patch['workoutType'] = workoutType;
          }
        }
        if (weightKg != null && weightKg > 0) {
          patch['weightKg'] = weightKg;
        }
        if (patch.isNotEmpty) {
          await healthRepo.patchDailyLog(date, patch);
          updated++;
        }
      }

      uiPrefsNotifier.setLastHealthConnectSyncDate(todayIso);
      return HealthConnectSyncResult(
        synced: true,
        daysUpdated: updated,
        latestSleepHours: latestSleep,
      );
    } catch (e) {
      return HealthConnectSyncResult(
        synced: false,
        errorMessage: 'Ошибка чтения Health Connect: $e',
      );
    } finally {
      _syncInFlight = false;
    }
  }
}

final healthConnectServiceProvider = Provider<HealthConnectService>((ref) {
  return HealthConnectService(
    healthRepo: ref.watch(healthRepositoryProvider),
    uiPrefsNotifier: ref.read(uiPrefsProvider.notifier),
    readPrefs: () => ref.read(uiPrefsProvider),
  );
});
