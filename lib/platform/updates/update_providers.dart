import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state/ui_prefs_provider.dart';
import '../platform_info.dart';
import 'app_update_service.dart';

enum UpdateUiPhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  error,
}

@immutable
class UpdateUiState {
  final UpdateUiPhase phase;
  final AppReleaseInfo? release;
  final double progress;
  final String? message;
  final bool bannerDismissed;

  const UpdateUiState({
    this.phase = UpdateUiPhase.idle,
    this.release,
    this.progress = 0.0,
    this.message,
    this.bannerDismissed = false,
  });

  bool get bannerVisible =>
      !bannerDismissed &&
      release != null &&
      (phase == UpdateUiPhase.available || phase == UpdateUiPhase.downloading);

  UpdateUiState copyWith({
    UpdateUiPhase? phase,
    AppReleaseInfo? release,
    bool clearRelease = false,
    double? progress,
    String? message,
    bool clearMessage = false,
    bool? bannerDismissed,
  }) {
    return UpdateUiState(
      phase: phase ?? this.phase,
      release: clearRelease ? null : (release ?? this.release),
      progress: progress ?? this.progress,
      message: clearMessage ? null : (message ?? this.message),
      bannerDismissed: bannerDismissed ?? this.bannerDismissed,
    );
  }
}

class UpdateControllerNotifier extends Notifier<UpdateUiState> {
  @override
  UpdateUiState build() => const UpdateUiState();

  Future<void> checkForUpdates({bool silent = false}) async {
    final prefs = ref.read(uiPrefsProvider);
    if (silent && !prefs.autoUpdateEnabled) return;

    final repo = prefs.githubUpdateRepo.trim().isNotEmpty
        ? prefs.githubUpdateRepo.trim()
        : AppUpdateService.defaultGitHubRepo;

    if (AppUpdateService.normalizeRepo(repo) == null) {
      if (!silent) {
        state = const UpdateUiState(
          phase: UpdateUiPhase.error,
          message: 'Укажите GitHub-репозиторий (owner/repo).',
        );
      }
      return;
    }

    state = state.copyWith(
      phase: UpdateUiPhase.checking,
      clearMessage: true,
    );

    final result = await AppUpdateService.checkLatestRelease(repo);
    switch (result.status) {
      case UpdateCheckStatus.updateAvailable:
        final rel = result.release!;
        if (silent && prefs.skippedUpdateVersion == rel.version) {
          state = UpdateUiState(
            phase: UpdateUiPhase.upToDate,
            release: rel,
            bannerDismissed: true,
          );
          return;
        }
        state = UpdateUiState(
          phase: UpdateUiPhase.available,
          release: rel,
          bannerDismissed: false,
          message: 'Доступна версия ${rel.version}',
        );
      case UpdateCheckStatus.upToDate:
        state = UpdateUiState(
          phase: UpdateUiPhase.upToDate,
          release: result.release,
          message: silent
              ? null
              : 'У вас актуальная версия (${AppUpdateService.currentVersion}).',
        );
      case UpdateCheckStatus.notConfigured:
        state = UpdateUiState(
          phase: silent ? UpdateUiPhase.idle : UpdateUiPhase.error,
          message: silent ? null : result.errorMessage,
        );
      case UpdateCheckStatus.error:
        state = UpdateUiState(
          phase: silent ? UpdateUiPhase.idle : UpdateUiPhase.error,
          message: silent ? null : result.errorMessage,
        );
    }
  }

  Future<void> downloadAndInstall() async {
    final rel = state.release;
    if (rel == null || state.phase == UpdateUiPhase.downloading) return;

    final asset = AppUpdateService.selectBestAsset(
      rel.assets,
      isWindows: PlatformInfo.isWindows,
      isAndroid: PlatformInfo.isAndroid,
    );

    state = state.copyWith(
      phase: UpdateUiPhase.downloading,
      progress: 0.0,
      message: asset != null
          ? 'Загрузка ${asset.name}...'
          : 'Открытие страницы релиза...',
    );

    try {
      await AppUpdateService.downloadAndInstall(
        release: rel,
        asset: asset,
        onProgress: (p) {
          state = state.copyWith(
            phase: UpdateUiPhase.downloading,
            progress: p,
          );
        },
      );
      state = state.copyWith(
        phase: UpdateUiPhase.available,
        progress: 1.0,
        message: 'Запуск установщика...',
      );
    } catch (e) {
      state = state.copyWith(
        phase: UpdateUiPhase.error,
        message: 'Ошибка загрузки обновления: $e',
      );
    }
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }

  void skipVersion(String version) {
    ref.read(uiPrefsProvider.notifier).setUpdatePrefs(
          skippedUpdateVersion: version,
        );
    state = state.copyWith(bannerDismissed: true);
  }
}

final updateControllerProvider =
    NotifierProvider<UpdateControllerNotifier, UpdateUiState>(
  UpdateControllerNotifier.new,
);
