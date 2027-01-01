import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

/// Default WebDAV settings (disabled by default; user enters provider & credentials).
abstract final class WebDavDefaults {
  static const String url = '';
  static const String username = '';
  static const String password = '';
  static const String remoteRoot = 'OrganizerSync';
}

/// Popular WebDAV provider presets for quick selection in Settings.
enum WebDavProviderPreset {
  koofr('Koofr', 'https://app.koofr.net/dav/Koofr'),
  yandex('Яндекс.Диск', 'https://webdav.yandex.ru'),
  custom('Nextcloud / Свой', '');

  final String label;
  final String defaultUrl;

  const WebDavProviderPreset(this.label, this.defaultUrl);
}

/// WebDAV connection settings.
class WebDavConfig {
  final String baseUrl;
  final String username;
  final String password;
  final String remoteRoot;

  const WebDavConfig({
    this.baseUrl = WebDavDefaults.url,
    this.username = WebDavDefaults.username,
    this.password = WebDavDefaults.password,
    this.remoteRoot = WebDavDefaults.remoteRoot,
  });

  bool get isValid =>
      baseUrl.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      password.isNotEmpty;

  String get normalizedBaseUrl {
    var url = baseUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  String get normalizedRoot {
    var root = remoteRoot.trim();
    while (root.startsWith('/')) {
      root = root.substring(1);
    }
    while (root.endsWith('/')) {
      root = root.substring(0, root.length - 1);
    }
    return root;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WebDavConfig &&
          normalizedBaseUrl == other.normalizedBaseUrl &&
          username.trim() == other.username.trim() &&
          password == other.password &&
          normalizedRoot == other.normalizedRoot;

  @override
  int get hashCode => Object.hash(
        normalizedBaseUrl,
        username.trim(),
        password,
        normalizedRoot,
      );
}

class WebDavEntry {
  final String name;
  final String relativePath;
  final bool isCollection;
  final int? contentLength;
  final String? etag;

  const WebDavEntry({
    required this.name,
    required this.relativePath,
    required this.isCollection,
    this.contentLength,
    this.etag,
  });
}

class WebDavException implements Exception {
  final int? statusCode;
  final String message;

  const WebDavException(this.message, {this.statusCode});

  @override
  String toString() =>
      statusCode != null ? 'WebDavException($statusCode): $message' : message;
}

/// Lightweight WebDAV client backed by `dart:io` [HttpClient] (zero extra deps).
///
/// Supports persistent connection reuse across a sync cycle via [openSession]
/// and [closeSession] (or falls back to one-shot clients for standalone calls).
class WebDavClient {
  final WebDavConfig config;
  static const Duration _timeout = Duration(seconds: 15);
  static const Duration _transferTimeout = Duration(seconds: 45);
  HttpClient? _sessionClient;

  WebDavClient(this.config);

  void openSession() {
    _sessionClient ??= _createHttpClient();
  }

  void closeSession({bool force = false}) {
    _sessionClient?.close(force: force);
    _sessionClient = null;
  }

  Future<T> _withClient<T>(Future<T> Function(HttpClient client) action) async {
    final existing = _sessionClient;
    if (existing != null) {
      return action(existing);
    }
    final client = _createHttpClient();
    try {
      return await action(client);
    } finally {
      client.close();
    }
  }

  String get _authHeader {
    final token = base64Encode(
      utf8.encode('${config.username.trim()}:${config.password}'),
    );
    return 'Basic $token';
  }

  String _encodePathSegments(String path) {
    return path
        .split('/')
        .where((s) => s.isNotEmpty)
        .map(Uri.encodeComponent)
        .join('/');
  }

  Uri _buildUri(String relPath, {bool trailingSlash = false}) {
    final cleanRel = _encodePathSegments(relPath);
    final cleanRoot = _encodePathSegments(config.normalizedRoot);
    final prefix = cleanRoot.isEmpty ? '' : '/$cleanRoot';
    final pathPart = cleanRel.isEmpty ? prefix : '$prefix/$cleanRel';
    final full =
        '${config.normalizedBaseUrl}$pathPart${trailingSlash ? '/' : ''}';
    return Uri.parse(full);
  }

  HttpClient _createHttpClient() {
    return HttpClient()
      ..connectionTimeout = _timeout
      ..idleTimeout = const Duration(seconds: 20);
  }

  Future<({bool ok, int? statusCode, String? message})> testConnection() async {
    return _withClient((client) async {
      try {
        final uri = Uri.parse('${config.normalizedBaseUrl}/');
        final req = await client.openUrl('PROPFIND', uri).timeout(_timeout);
        req.headers.set(HttpHeaders.authorizationHeader, _authHeader);
        req.headers.set('Depth', '0');
        final resp = await req.close().timeout(_timeout);
        await resp.drain<void>();
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          return (ok: true, statusCode: resp.statusCode, message: null);
        }
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          return (
            ok: false,
            statusCode: resp.statusCode,
            message:
                'Ошибка авторизации (${resp.statusCode}). Проверьте логин или App Password Koofr.',
          );
        }
        return (
          ok: false,
          statusCode: resp.statusCode,
          message: 'Сервер вернул код ${resp.statusCode}',
        );
      } catch (e) {
        return (
          ok: false,
          statusCode: null,
          message: 'Нет соединения с WebDAV: $e',
        );
      }
    });
  }

  /// Creates the remote root and any subdirectories in [relPath].
  /// Splits multi-segment roots (e.g. `OrganizerProjects/<projectId>`) so each
  /// directory segment is created and URL-encoded independently.
  Future<void> ensureDirectory(String relPath) async {
    final segments = <String>[
      ...config.normalizedRoot.split('/').where((s) => s.isNotEmpty),
      ...relPath.split('/').where((s) => s.isNotEmpty),
    ];
    if (segments.isEmpty) return;

    await _withClient((client) async {
      var currentUrl = config.normalizedBaseUrl;
      for (final seg in segments) {
        currentUrl = '$currentUrl/${Uri.encodeComponent(seg)}';
        final dirUri = Uri.parse('$currentUrl/');
        final req = await client.openUrl('MKCOL', dirUri).timeout(_timeout);
        req.headers.set(HttpHeaders.authorizationHeader, _authHeader);
        final resp = await req.close().timeout(_timeout);
        await resp.drain<void>();
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          throw WebDavException(
            'WebDAV авторизация отклонена',
            statusCode: resp.statusCode,
          );
        }
        // 200, 201, 204 = created; 301/405 = already exists
        if (resp.statusCode == 409 || resp.statusCode == 400 || resp.statusCode == 404) {
          // Verify whether the collection already exists (some servers return 409).
          final checkReq =
              await client.openUrl('PROPFIND', dirUri).timeout(_timeout);
          checkReq.headers.set(HttpHeaders.authorizationHeader, _authHeader);
          checkReq.headers.set('Depth', '0');
          final checkResp = await checkReq.close().timeout(_timeout);
          await checkResp.drain<void>();
          if (checkResp.statusCode < 200 || checkResp.statusCode >= 300) {
            throw WebDavException(
              'Не удалось создать папку «$seg» (${resp.statusCode})',
              statusCode: resp.statusCode,
            );
          }
          continue;
        }
        if (resp.statusCode >= 500) {
          throw WebDavException(
            'Ошибка MKCOL (${resp.statusCode})',
            statusCode: resp.statusCode,
          );
        }
      }
    });
  }

  /// Lists direct children of [relPath] (`PROPFIND Depth: 1`).
  /// Returns empty list if the directory does not exist (404).
  Future<List<WebDavEntry>> listDirectory(String relPath) async {
    return _withClient((client) async {
      final targetUri = _buildUri(relPath, trailingSlash: true);
      final req = await client.openUrl('PROPFIND', targetUri).timeout(_timeout);
      req.headers.set(HttpHeaders.authorizationHeader, _authHeader);
      req.headers.set('Depth', '1');
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/xml; charset=utf-8',
      );
      req.write(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<d:propfind xmlns:d="DAV:">'
        '<d:prop><d:resourcetype/><d:getcontentlength/><d:getetag/></d:prop>'
        '</d:propfind>',
      );
      final resp = await req.close().timeout(_timeout);
      final body = await utf8.decodeStream(resp).timeout(_transferTimeout);

      if (resp.statusCode == 404) {
        return const <WebDavEntry>[];
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        throw WebDavException(
          'WebDAV авторизация отклонена',
          statusCode: resp.statusCode,
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw WebDavException(
          'Ошибка чтения каталога (${resp.statusCode})',
          statusCode: resp.statusCode,
        );
      }

      return _parsePropfindResponses(
        body: body,
        requestedRelPath: relPath,
        targetPathPrefix: _trimTrailingSlash(targetUri.path),
      );
    });
  }

  Future<List<int>?> downloadFile(String relPath) async {
    return _withClient((client) async {
      final req = await client.getUrl(_buildUri(relPath)).timeout(_timeout);
      req.headers.set(HttpHeaders.authorizationHeader, _authHeader);
      final resp = await req.close().timeout(_transferTimeout);
      if (resp.statusCode == 404) {
        await resp.drain<void>();
        return null;
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await resp.drain<void>();
        throw WebDavException(
          'WebDAV авторизация отклонена',
          statusCode: resp.statusCode,
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        await resp.drain<void>();
        throw WebDavException(
          'Ошибка скачивания файла (${resp.statusCode})',
          statusCode: resp.statusCode,
        );
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp.timeout(_transferTimeout)) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    });
  }

  Future<void> uploadBytes(
    String relPath,
    List<int> bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    await _withClient((client) async {
      final req = await client.openUrl('PUT', _buildUri(relPath)).timeout(_timeout);
      req.headers.set(HttpHeaders.authorizationHeader, _authHeader);
      req.headers.set(HttpHeaders.contentTypeHeader, contentType);
      req.headers.contentLength = bytes.length;
      req.add(bytes);
      final resp = await req.close().timeout(_transferTimeout);
      await resp.drain<void>();
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        throw WebDavException(
          'WebDAV авторизация отклонена',
          statusCode: resp.statusCode,
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw WebDavException(
          'Ошибка загрузки файла (${resp.statusCode})',
          statusCode: resp.statusCode,
        );
      }
    });
  }

  static List<WebDavEntry> _parsePropfindResponses({
    required String body,
    required String requestedRelPath,
    required String targetPathPrefix,
  }) {
    final responseRe = RegExp(
      r'<(?:\w+:)?response\b[^>]*>([\s\S]*?)</(?:\w+:)?response>',
      caseSensitive: false,
    );
    final hrefRe = RegExp(
      r'<(?:\w+:)?href\b[^>]*>([^<]+)</(?:\w+:)?href>',
      caseSensitive: false,
    );
    final collectionRe = RegExp(
      r'<(?:\w+:)?collection\b',
      caseSensitive: false,
    );
    final lengthRe = RegExp(
      r'<(?:\w+:)?getcontentlength\b[^>]*>\s*(\d+)\s*</(?:\w+:)?getcontentlength>',
      caseSensitive: false,
    );
    final etagRe = RegExp(
      r'<(?:\w+:)?getetag\b[^>]*>([^<]+)</(?:\w+:)?getetag>',
      caseSensitive: false,
    );

    final cleanRequestedRel = requestedRelPath
        .split('/')
        .where((s) => s.isNotEmpty)
        .join('/');
    final decodedTargetPrefix = _safeDecodePath(targetPathPrefix);
    final entries = <WebDavEntry>[];

    for (final match in responseRe.allMatches(body)) {
      final block = match.group(1) ?? '';
      final hrefRaw = hrefRe.firstMatch(block)?.group(1)?.trim();
      if (hrefRaw == null || hrefRaw.isEmpty) continue;

      final unescapedHref = hrefRaw
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&apos;', "'");
      final parsedHref = Uri.tryParse(unescapedHref);
      final hrefPath = _trimTrailingSlash(
        _safeDecodePath(parsedHref?.path ?? unescapedHref),
      );
      if (hrefPath == decodedTargetPrefix) {
        // Skip the directory itself.
        continue;
      }

      final segments = hrefPath.split('/').where((s) => s.isNotEmpty).toList();
      if (segments.isEmpty) continue;
      final name = segments.last;
      if (name.isEmpty) continue;

      final isCollection = collectionRe.hasMatch(block);
      final lengthStr = lengthRe.firstMatch(block)?.group(1);
      final contentLength = lengthStr != null ? int.tryParse(lengthStr) : null;
      final etag = etagRe.firstMatch(block)?.group(1)?.trim();
      final entryRelPath =
          cleanRequestedRel.isEmpty ? name : '$cleanRequestedRel/$name';

      entries.add(
        WebDavEntry(
          name: name,
          relativePath: entryRelPath,
          isCollection: isCollection,
          contentLength: contentLength,
          etag: (etag != null && etag.isNotEmpty) ? etag : null,
        ),
      );
    }
    return entries;
  }

  static String _safeDecodePath(String raw) {
    try {
      return Uri.decodeFull(raw);
    } catch (_) {
      return raw;
    }
  }

  static String _trimTrailingSlash(String path) {
    var out = path;
    while (out.length > 1 && out.endsWith('/')) {
      out = out.substring(0, out.length - 1);
    }
    return out;
  }
}
