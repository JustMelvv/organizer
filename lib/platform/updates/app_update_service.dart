import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../platform_info.dart';

class ReleaseAsset {
  final String name;
  final String downloadUrl;
  final int sizeBytes;

  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });
}

class AppReleaseInfo {
  final String tagName;
  final String version;
  final String title;
  final String notes;
  final String htmlUrl;
  final List<ReleaseAsset> assets;

  const AppReleaseInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.notes,
    required this.htmlUrl,
    required this.assets,
  });
}

enum UpdateCheckStatus {
  upToDate,
  updateAvailable,
  notConfigured,
  error,
}

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final AppReleaseInfo? release;
  final String? errorMessage;

  const UpdateCheckResult({
    required this.status,
    this.release,
    this.errorMessage,
  });
}

/// Checks GitHub Releases (`releases/latest`), downloads the matching platform
/// installer/package, and triggers in-place update on Windows & Android.
abstract final class AppUpdateService {
  static const String currentVersion = '1.3.1';
  static const String defaultGitHubRepo = String.fromEnvironment(
    'GITHUB_REPO',
    defaultValue: 'JustMelvv/organizer',
  );
  static const MethodChannel _androidChannel =
      MethodChannel('dev.personal.personal_os/updater');

  /// Normalizes `'owner/repo'` or `'https://github.com/owner/repo'` to `'owner/repo'`.
  static String? normalizeRepo(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    trimmed = trimmed
        .replaceFirst(RegExp(r'^https?://(www\.)?github\.com/'), '')
        .replaceAll(RegExp(r'\.git$'), '')
        .replaceAll(RegExp(r'^/+|/+$'), '');
    final parts = trimmed.split('/');
    if (parts.length < 2) return null;
    final owner = parts[0].trim();
    final repo = parts[1].trim();
    if (owner.isEmpty || repo.isEmpty) return null;
    return '$owner/$repo';
  }

  /// Semantic version comparison (`1.0.1` > `1.0.0`, `v1.2.0` > `1.1.9`).
  static bool isNewerVersion(String latestTag, String current) {
    final latestParts = _parseVersionParts(latestTag);
    final currentParts = _parseVersionParts(current);
    if (latestParts == null || currentParts == null) return false;
    final len = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;
    for (var i = 0; i < len; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l != c) return l > c;
    }
    return false;
  }

  static List<int>? _parseVersionParts(String raw) {
    var clean = raw.trim();
    if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1);
    }
    clean = clean.split('+').first.split('-').first.trim();
    if (clean.isEmpty) return null;
    final segments = clean.split('.');
    final nums = <int>[];
    for (final s in segments) {
      final parsed = int.tryParse(s.trim());
      if (parsed == null) return null;
      nums.add(parsed);
    }
    return nums;
  }

  /// Selects the most appropriate release asset for the current platform.
  static ReleaseAsset? selectBestAsset(
    List<ReleaseAsset> assets, {
    required bool isWindows,
    required bool isAndroid,
  }) {
    if (assets.isEmpty) return null;
    if (isWindows) {
      for (final a in assets) {
        final lower = a.name.toLowerCase();
        if (lower.endsWith('.exe') &&
            (lower.contains('setup') || lower.contains('installer'))) {
          return a;
        }
      }
      for (final a in assets) {
        if (a.name.toLowerCase().endsWith('.exe')) return a;
      }
      for (final a in assets) {
        final lower = a.name.toLowerCase();
        if (lower.endsWith('.zip') &&
            (lower.contains('win') || lower.contains('x64'))) {
          return a;
        }
      }
      for (final a in assets) {
        if (a.name.toLowerCase().endsWith('.zip')) return a;
      }
      return null;
    }

    if (isAndroid) {
      for (final a in assets) {
        final lower = a.name.toLowerCase();
        if (lower.endsWith('.apk') && lower.contains('arm64')) {
          return a;
        }
      }
      for (final a in assets) {
        final lower = a.name.toLowerCase();
        if (lower.endsWith('.apk') &&
            !lower.contains('armeabi') &&
            !lower.contains('x86')) {
          return a;
        }
      }
      for (final a in assets) {
        if (a.name.toLowerCase().endsWith('.apk')) return a;
      }
      return null;
    }

    return assets.first;
  }

  /// Fetches `/repos/<owner>/<repo>/releases/latest` from GitHub API.
  static Future<UpdateCheckResult> checkLatestRelease(String repoRaw) async {
    final repo = normalizeRepo(repoRaw);
    if (repo == null) {
      return const UpdateCheckResult(
        status: UpdateCheckStatus.notConfigured,
        errorMessage: 'Укажите репозиторий GitHub (owner/repo) в настройках.',
      );
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.https('api.github.com', '/repos/$repo/releases/latest');
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'OrganizerApp/$currentVersion');
      final res = await req.close().timeout(const Duration(seconds: 12));
      final body = await res.transform(utf8.decoder).join();

      if (res.statusCode == 404) {
        return const UpdateCheckResult(
          status: UpdateCheckStatus.error,
          errorMessage: 'Репозиторий или релизы не найдены (HTTP 404).',
        );
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.error,
          errorMessage: 'Ошибка GitHub API: HTTP ${res.statusCode}.',
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult(
          status: UpdateCheckStatus.error,
          errorMessage: 'Некорректный ответ GitHub Releases.',
        );
      }

      final tagName = (decoded['tag_name'] as String?) ?? '';
      final version = tagName.replaceFirst(RegExp(r'^[vV]'), '').trim();
      final title = (decoded['name'] as String?)?.trim();
      final notes = (decoded['body'] as String?) ?? '';
      final htmlUrl = (decoded['html_url'] as String?) ??
          'https://github.com/$repo/releases/latest';

      final rawAssets = decoded['assets'];
      final assets = <ReleaseAsset>[
        if (rawAssets is List)
          for (final item in rawAssets)
            if (item is Map<String, dynamic> &&
                item['name'] is String &&
                item['browser_download_url'] is String)
              ReleaseAsset(
                name: item['name'] as String,
                downloadUrl: item['browser_download_url'] as String,
                sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
              ),
      ];

      final release = AppReleaseInfo(
        tagName: tagName,
        version: version.isEmpty ? tagName : version,
        title: (title != null && title.isNotEmpty) ? title : tagName,
        notes: notes,
        htmlUrl: htmlUrl,
        assets: assets,
      );

      if (isNewerVersion(release.version, currentVersion)) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.updateAvailable,
          release: release,
        );
      }
      return UpdateCheckResult(
        status: UpdateCheckStatus.upToDate,
        release: release,
      );
    } catch (e) {
      return UpdateCheckResult(
        status: UpdateCheckStatus.error,
        errorMessage: 'Не удалось проверить обновления: $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads [asset] and triggers platform installation (Windows EXE/ZIP or Android APK).
  static Future<void> downloadAndInstall({
    required AppReleaseInfo release,
    required ReleaseAsset? asset,
    required void Function(double progress) onProgress,
  }) async {
    if (asset == null) {
      await launchUrl(
        Uri.parse(release.htmlUrl),
        mode: LaunchMode.externalApplication,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final updateDir = Directory(p.join(tempDir.path, 'organizer_updates'));
    await updateDir.create(recursive: true);
    final targetFile = File(p.join(updateDir.path, asset.name));

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(asset.downloadUrl));
      req.headers.set('User-Agent', 'OrganizerApp/$currentVersion');
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException('HTTP ${res.statusCode} while downloading update');
      }

      final totalBytes =
          res.contentLength > 0 ? res.contentLength : asset.sizeBytes;
      var received = 0;
      final sink = targetFile.openWrite();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            onProgress((received / totalBytes).clamp(0.0, 1.0));
          }
        }
      } finally {
        await sink.close();
      }
      onProgress(1.0);
    } finally {
      client.close(force: true);
    }

    if (PlatformInfo.isWindows) {
      await _installOnWindows(targetFile);
    } else if (PlatformInfo.isAndroid) {
      try {
        final ok = await _androidChannel.invokeMethod<bool>(
          'installApk',
          <String, Object?>{'path': targetFile.path},
        );
        if (ok != true) {
          await launchUrl(
            Uri.parse(release.htmlUrl),
            mode: LaunchMode.externalApplication,
          );
        }
      } catch (_) {
        await launchUrl(
          Uri.parse(release.htmlUrl),
          mode: LaunchMode.externalApplication,
        );
      }
    } else {
      await launchUrl(
        Uri.parse(release.htmlUrl),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  static Future<void> _installOnWindows(File downloadedFile) async {
    final lower = downloadedFile.path.toLowerCase();
    if (lower.endsWith('.exe')) {
      await Process.start(
        downloadedFile.path,
        const <String>[
          '/SILENT',
          '/CLOSEAPPLICATIONS',
          '/RESTARTAPPLICATIONS',
        ],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }

    if (lower.endsWith('.zip')) {
      final exePath = Platform.resolvedExecutable;
      final installDir = File(exePath).parent.path;
      final exeName = p.basename(exePath);
      final tempDir = await getTemporaryDirectory();
      final scriptFile = File(p.join(tempDir.path, 'organizer_apply_update.ps1'));
      final escapedZip = downloadedFile.path.replaceAll("'", "''");
      final escapedDir = installDir.replaceAll("'", "''");
      final escapedExe = p.join(installDir, exeName).replaceAll("'", "''");
      final script = '''
\$ErrorActionPreference = 'Stop'
Start-Sleep -Milliseconds 1200
while (Get-Process -Id $pid -ErrorAction SilentlyContinue) {
  Start-Sleep -Milliseconds 300
}
Expand-Archive -Path '$escapedZip' -DestinationPath '$escapedDir' -Force
Start-Process -FilePath '$escapedExe'
''';
      await scriptFile.writeAsString(script, flush: true);
      await Process.start(
        'powershell.exe',
        <String>[
          '-NoProfile',
          '-ExecutionPolicy',
          'Bypass',
          '-WindowStyle',
          'Hidden',
          '-File',
          scriptFile.path,
        ],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }
  }
}
