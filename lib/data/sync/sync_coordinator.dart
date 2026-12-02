import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/hlc/hlc_clock.dart';
import '../../core/utils/uuid_v7.dart';
import '../../platform/platform_info.dart';
import '../db/app_database.dart';
import 'event_log_reader.dart';
import 'event_log_writer.dart';
import 'field_lww_merge_engine.dart';
import 'sync_event.dart';
import 'sync_exporter.dart';
import 'sync_status.dart';
import 'webdav_client.dart';

/// Single entry point for all business mutations and synchronization (WebDAV / local folder).
///
/// Every user write generates a [SyncEvent] with a monotonic [HlcTimestamp],
/// appends it to `events/<deviceId>/<YYYY-MM>.jsonl`, and applies it to Drift via [FieldLwwMergeEngine].
class SyncCoordinator {
  final AppDatabase db;
  final EventLogWriter writer;
  final EventLogReader reader;
  final void Function(SyncStatusSnapshot)? onStatusChanged;
  final Future<Directory> Function()? defaultExportDirProvider;
  final Future<Directory> Function()? spoolDirProvider;

  late final FieldLwwMergeEngine _mergeEngine;
  late final SyncExporter _exporter;

  HlcClock? _clock;
  String? _deviceId;
  String? _syncFolderPath;
  WebDavConfig? _webDavConfig;

  StreamSubscription<FileSystemEvent>? _watchSub;
  Timer? _debounceTimer;
  Timer? _pollTimer;
  Future<void> _serialQueue = Future<void>.value();
  Future<void>? _activeWebDavSync;
  bool _webDavResyncRequested = false;
  int _webDavGeneration = 0;
  DateTime? _lastSyncAttemptAt;
  final StreamController<void> _dataChangedController =
      StreamController<void>.broadcast();
  bool _initialized = false;
  bool _disposed = false;

  SyncCoordinator({
    required this.db,
    this.writer = const EventLogWriter(),
    this.reader = const EventLogReader(),
    this.onStatusChanged,
    this.defaultExportDirProvider,
    this.spoolDirProvider,
  }) {
    _mergeEngine = FieldLwwMergeEngine(
      db,
      fallbackDeviceId: () => _deviceId ?? _generateDeviceId(),
    );
    _exporter = SyncExporter(db: db, writer: writer);
  }

  String? get deviceId => _deviceId;
  String? get syncFolderPath => _syncFolderPath;
  WebDavConfig? get webDavConfig => _webDavConfig;
  HlcClock? get clock => _clock;
  Stream<void> get onDataChanged => _dataChangedController.stream;

  /// Ensures local settings + HLC clock are hydrated and starts folder sync if configured.
  Future<void> initialize() async {
    WebDavConfig? davToSync;
    await _enqueue(() async {
      await _ensureInitialized();
      final dav = _webDavConfig;
      final path = _syncFolderPath;
      if (dav != null && dav.isValid) {
        await _startWebDavPolling();
        davToSync = dav;
      } else if (path != null && path.isNotEmpty) {
        await _startWatching(path);
        await _syncFolderInternal(path);
      } else {
        _emitStatus(const SyncStatusSnapshot(
          state: SyncConnectionState.localOnly,
        ));
      }
    });
    if (davToSync != null && !_disposed) {
      await _runWebDavSync(davToSync!, exportExistingIfNeeded: true);
    }
  }

  /// Configures WebDAV synchronization (or disables it when [config] is null).
  Future<void> configureWebDav(
    WebDavConfig? config, {
    bool syncImmediately = true,
  }) async {
    WebDavConfig? davToSync;
    await _enqueue(() async {
      await _ensureInitialized();
      await _stopWatching();
      _webDavGeneration++;
      _lastSyncAttemptAt = null;

      _webDavConfig = (config != null && config.isValid) ? config : null;
      if (_webDavConfig == null) {
        final path = _syncFolderPath;
        if (path != null && path.isNotEmpty) {
          await _startWatching(path);
          if (syncImmediately) {
            await _syncFolderInternal(path);
          }
        } else {
          _emitStatus(const SyncStatusSnapshot(
            state: SyncConnectionState.localOnly,
          ));
        }
        return;
      }

      await _startWebDavPolling();
      if (syncImmediately) {
        davToSync = _webDavConfig;
      }
    });
    if (davToSync != null && !_disposed) {
      await _runWebDavSync(davToSync!, exportExistingIfNeeded: true);
    }
  }

  /// Applies one domain mutation through the CRDT pipeline.
  Future<SyncEvent> mutate({
    required String module,
    required String entityType,
    required String entityId,
    required String op,
    required Map<String, Object?> fields,
  }) async {
    final events = await mutateBatch(<MutationSpec>[
      MutationSpec(
        module: module,
        entityType: entityType,
        entityId: entityId,
        op: op,
        fields: fields,
      ),
    ]);
    return events.single;
  }

  /// Atomically generates, logs, and merges a batch of domain mutations.
  Future<List<SyncEvent>> mutateBatch(List<MutationSpec> specs) {
    if (specs.isEmpty) return Future<List<SyncEvent>>.value(const <SyncEvent>[]);

    return _enqueue(() async {
      await _ensureInitialized();
      final clock = _clock!;
      final devId = _deviceId!;

      final events = <SyncEvent>[
        for (final spec in specs)
          SyncEvent(
            id: UuidV7.generate(),
            hlc: clock.now().toString(),
            deviceId: devId,
            module: spec.module,
            entityType: spec.entityType,
            entityId: spec.entityId,
            op: spec.op,
            fields: Map<String, Object?>.unmodifiable(spec.fields),
          ),
      ];

      final syncPath = _syncFolderPath;
      if (syncPath != null && syncPath.isNotEmpty) {
        try {
          await writer.appendEventsBatch(Directory(syncPath), events);
        } catch (err) {
          _emitStatus(SyncStatusSnapshot(
            state: SyncConnectionState.error,
            errorMessage: 'Не удалось записать журнал: $err',
          ));
        }
      }

      final dav = _webDavConfig;
      if (dav != null && dav.isValid) {
        try {
          final spoolDir = await _resolveSpoolDirectory();
          await writer.appendEventsBatch(spoolDir, events);
          _scheduleDebouncedSync(delay: const Duration(seconds: 30));
        } catch (_) {}
      }

      await _mergeEngine.applyEvents(events, clock: clock);
      if (!_disposed) {
        _dataChangedController.add(null);
      }
      return events;
    });
  }

  /// Updates local-only Windows tray minimization preference.
  Future<void> setMinimizeToTray(bool value) {
    return _enqueue(() async {
      await _ensureInitialized();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .write(
        AppSettingsCompanion(
          minimizeToTray: Value(value),
          updatedAt: Value(nowMs),
        ),
      );
    });
  }

  /// Updates local-only Windows global quick-capture hotkey preference.
  Future<void> setGlobalHotkey(String hotkey) {
    return _enqueue(() async {
      await _ensureInitialized();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .write(
        AppSettingsCompanion(
          globalHotkey: Value(hotkey),
          updatedAt: Value(nowMs),
        ),
      );
    });
  }

  /// Connects or disconnects the Syncthing shared directory.
  Future<void> setSyncFolder(String? folderPath) {
    return _enqueue(() async {
      await _ensureInitialized();
      await _stopWatching();

      final normalized =
          (folderPath == null || folderPath.trim().isEmpty) ? null : folderPath.trim();
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      await (db.update(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .write(
        AppSettingsCompanion(
          syncFolderPath: Value(normalized),
          updatedAt: Value(nowMs),
        ),
      );
      _syncFolderPath = normalized;

      if (normalized == null) {
        _emitStatus(const SyncStatusSnapshot(
          state: SyncConnectionState.localOnly,
        ));
        return;
      }

      await _syncFolderInternal(normalized, exportExistingIfNeeded: true);
      await _startWatching(normalized);
    });
  }

  /// Triggers an immediate incremental sync via WebDAV (if enabled) or folder.
  Future<void> syncNow() async {
    final dav = await _enqueue<WebDavConfig?>(() async {
      await _ensureInitialized();
      final currentDav = _webDavConfig;
      if (currentDav != null && currentDav.isValid) {
        return currentDav;
      }
      final path = _syncFolderPath;
      if (path == null || path.isEmpty) {
        _emitStatus(const SyncStatusSnapshot(
          state: SyncConnectionState.localOnly,
        ));
        return null;
      }
      await _syncFolderInternal(path);
      return null;
    });
    if (dav != null && !_disposed) {
      await _runWebDavSync(dav, exportExistingIfNeeded: true);
    }
  }

  /// Called when the app returns to foreground (throttled to avoid spamming on window switches).
  Future<void> handleAppResumed() {
    final last = _lastSyncAttemptAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 2)) {
      return Future<void>.value();
    }
    return syncNow();
  }

  /// Completely wipes all local data and sync state, preserving the device ID
  /// and active accent color token.
  Future<void> resetAllData() {
    return _enqueue(() async {
      await _ensureInitialized();
      await _stopWatching();
      _webDavGeneration++;
      _lastSyncAttemptAt = null;

      final existingSettings = await (db.select(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .getSingleOrNull();
      final devId = existingSettings?.deviceId ?? _deviceId ?? _generateDeviceId();
      final accent = existingSettings?.accentColorToken ?? 'purple';
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      await db.transaction(() async {
        await db.delete(db.subtasks).go();
        await db.delete(db.taskTags).go();
        await db.delete(db.tasks).go();
        await db.delete(db.sections).go();
        await db.delete(db.projects).go();
        await db.delete(db.savedFilters).go();
        await db.delete(db.habitLogs).go();
        await db.delete(db.habits).go();
        await db.delete(db.goals).go();
        await db.delete(db.reviews).go();
        await db.delete(db.healthDailyLogs).go();
        await db.delete(db.entityLinks).go();
        await db.delete(db.tags).go();
        await db.delete(db.areas).go();
        await db.delete(db.appliedEvents).go();
        await db.delete(db.fieldClocks).go();
        await db.delete(db.syncCursors).go();
        await db.delete(db.appSettings).go();
        await db.into(db.appSettings).insert(
              AppSettingsCompanion.insert(
                deviceId: devId,
                accentColorToken: Value(accent),
                updatedAt: nowMs,
              ),
            );
      });

      _deviceId = devId;
      _syncFolderPath = null;
      _webDavConfig = null;
      _clock = HlcClock(deviceId: devId);
      if (spoolDirProvider == null) {
        try {
          final spool = await _resolveSpoolDirectory();
          if (await spool.exists()) {
            await spool.delete(recursive: true);
          }
        } catch (_) {}
      }
      _emitStatus(
        const SyncStatusSnapshot(state: SyncConnectionState.localOnly),
      );
      if (!_disposed) {
        _dataChangedController.add(null);
      }
    });
  }

  /// Writes a full JSON backup to `<syncFolder>/exports` or Documents.
  Future<File> exportJson() async {
    await _ensureInitialized();
    final dir = await _resolveExportDirectory();
    return _exporter.exportBackupJson(dir);
  }

  /// Imports a full JSON backup file into SQLite and emits data-change event.
  Future<BackupImportResult> importBackupFile(File file) {
    return _enqueue(() async {
      await _ensureInitialized();
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Неверный формат файла JSON');
      }
      final result = await _exporter.importBackupMap(decoded);

      final syncPath = _syncFolderPath;
      if (syncPath != null && syncPath.isNotEmpty && _clock != null) {
        try {
          await _exporter.exportLocalDatabaseToLog(
            Directory(syncPath),
            ownDeviceId: _deviceId!,
            clock: _clock!,
          );
        } catch (_) {}
      }
      final dav = _webDavConfig;
      if (dav != null && dav.isValid && _clock != null) {
        try {
          final spoolDir = await _resolveSpoolDirectory();
          await _exporter.exportLocalDatabaseToLog(
            spoolDir,
            ownDeviceId: _deviceId!,
            clock: _clock!,
          );
          _scheduleDebouncedSync(delay: const Duration(seconds: 5));
        } catch (_) {}
      }

      if (!_disposed) {
        _dataChangedController.add(null);
      }
      return result;
    });
  }

  /// Writes a readable Markdown archive to `<syncFolder>/exports` or Documents.
  Future<File> exportMarkdown() async {
    await _ensureInitialized();
    final dir = await _resolveExportDirectory();
    return _exporter.exportBackupMarkdown(dir);
  }

  Future<void> dispose() async {
    _disposed = true;
    _webDavGeneration++;
    await _stopWatching();
    await _dataChangedController.close();
  }

  Future<T> _enqueue<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final result = await task();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;

    var settings = await (db.select(db.appSettings)
          ..where((s) => s.id.equals('singleton')))
        .getSingleOrNull();
    if (settings == null) {
      final generatedId = _generateDeviceId();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await db.into(db.appSettings).insert(
            AppSettingsCompanion.insert(
              deviceId: generatedId,
              accentColorToken: const Value('purple'),
              updatedAt: nowMs,
            ),
          );
      settings = await (db.select(db.appSettings)
            ..where((s) => s.id.equals('singleton')))
          .getSingle();
    }

    _deviceId = settings.deviceId;
    _syncFolderPath = settings.syncFolderPath;

    // Hydrate HLC clock from the latest stored field clock so restarts stay monotonic.
    final clocks = await db.select(db.fieldClocks).get();
    HlcTimestamp? maxTs;
    for (final fc in clocks) {
      final ts = HlcTimestamp.tryParse(fc.hlc);
      if (ts != null && (maxTs == null || ts > maxTs)) {
        maxTs = ts;
      }
    }

    _clock = HlcClock(deviceId: _deviceId!, initial: maxTs);
    _initialized = true;
  }

  Future<void> _syncFolderInternal(
    String folderPath, {
    bool exportExistingIfNeeded = false,
  }) async {
    _lastSyncAttemptAt = DateTime.now();
    _emitStatus(const SyncStatusSnapshot(state: SyncConnectionState.syncing));
    try {
      final dir = Directory(folderPath);
      await writer.ensureFolderStructure(
        dir,
        deviceId: _deviceId!,
        deviceName: _deviceName(),
        os: _osLabel(),
        lastHlc: _clock!.lastTimestamp?.toString(),
      );

      if (exportExistingIfNeeded) {
        final ownEventsDir = Directory(p.join(dir.path, 'events', _deviceId!));
        final hasOwnLog = await ownEventsDir.exists() &&
            await ownEventsDir
                .list()
                .any((e) => e is File && e.path.endsWith('.jsonl'));
        if (!hasOwnLog) {
          await _exporter.exportLocalDatabaseToLog(
            dir,
            ownDeviceId: _deviceId!,
            clock: _clock!,
          );
        }
      }

      final cursors = await db.select(db.syncCursors).get();
      final offsetMap = <String, int>{
        for (final c in cursors) c.filePath: c.byteOffset,
      };

      final chunks = await reader.readIncremental(dir, offsetMap);
      final incomingEvents = <SyncEvent>[];
      for (final chunk in chunks) {
        incomingEvents.addAll(chunk.events);
      }

      if (incomingEvents.isNotEmpty) {
        incomingEvents.sort((a, b) => a.hlc.compareTo(b.hlc));
        final result = await _mergeEngine.applyEvents(
          incomingEvents,
          clock: _clock,
        );
        if (result.appliedCount > 0 && !_disposed) {
          _dataChangedController.add(null);
        }
      }

      if (chunks.isNotEmpty) {
        await db.transaction(() async {
          for (final chunk in chunks) {
            await db.into(db.syncCursors).insertOnConflictUpdate(
                  SyncCursorsCompanion.insert(
                    filePath: chunk.relativePath,
                    byteOffset: Value(chunk.newByteOffset),
                    lastModifiedMs: Value(chunk.lastModifiedMs),
                  ),
                );
          }
        });
      }

      _emitStatus(SyncStatusSnapshot(
        state: SyncConnectionState.synced,
        lastSyncAt: DateTime.now(),
      ));
    } catch (err) {
      _emitStatus(const SyncStatusSnapshot(
        state: SyncConnectionState.error,
        errorMessage: 'Ошибка чтения локальной папки',
      ));
    }
  }

  /// Runs WebDAV sync with network I/O completely outside [_serialQueue] so local
  /// mutations never wait for slow HTTP roundtrips.
  Future<void> _runWebDavSync(
    WebDavConfig config, {
    bool exportExistingIfNeeded = false,
  }) {
    if (_activeWebDavSync != null) {
      _webDavResyncRequested = true;
      return _activeWebDavSync!;
    }
    final syncFuture = _performWebDavSync(
      config,
      exportExistingIfNeeded: exportExistingIfNeeded,
    );
    _activeWebDavSync = syncFuture;
    return syncFuture;
  }

  Future<void> _performWebDavSync(
    WebDavConfig config, {
    bool exportExistingIfNeeded = false,
  }) async {
    final gen = _webDavGeneration;
    _lastSyncAttemptAt = DateTime.now();
    _emitStatus(const SyncStatusSnapshot(state: SyncConnectionState.syncing));
    try {
      // Phase 1: fast local DB + spool read inside _serialQueue.
      final snapshot = await _enqueue<_WebDavSyncSnapshot?>(() async {
        await _ensureInitialized();
        if (_disposed || gen != _webDavGeneration || _webDavConfig != config) {
          return null;
        }
        final spoolDir = await _resolveSpoolDirectory();
        await writer.ensureFolderStructure(
          spoolDir,
          deviceId: _deviceId!,
          deviceName: _deviceName(),
          os: _osLabel(),
          lastHlc: _clock!.lastTimestamp?.toString(),
        );

        if (exportExistingIfNeeded) {
          final ownEventsDir =
              Directory(p.join(spoolDir.path, 'events', _deviceId!));
          final hasOwnLog = await ownEventsDir.exists() &&
              await ownEventsDir
                  .list()
                  .any((e) => e is File && e.path.endsWith('.jsonl'));
          if (!hasOwnLog) {
            await _exporter.exportLocalDatabaseToLog(
              spoolDir,
              ownDeviceId: _deviceId!,
              clock: _clock!,
            );
          }
        }

        final cursors = await db.select(db.syncCursors).get();
        final cursorMap = <String, int>{
          for (final c in cursors) c.filePath: c.byteOffset,
        };

        final filesToUpload = <String, List<int>>{};
        final pendingPushLengths = <String, int>{};
        final ownEventsDir =
            Directory(p.join(spoolDir.path, 'events', _deviceId!));
        if (await ownEventsDir.exists()) {
          await for (final entity in ownEventsDir.list(followLinks: false)) {
            if (entity is! File ||
                !entity.path.toLowerCase().endsWith('.jsonl')) {
              continue;
            }
            final bytes = await entity.readAsBytes();
            if (bytes.isEmpty) continue;
            final fileName = p.basename(entity.path);
            final relPath = 'events/$_deviceId/$fileName';
            final pushKey = 'webdav_push:$relPath';
            if (cursorMap[pushKey] == bytes.length) {
              continue;
            }
            filesToUpload[relPath] = bytes;
            pendingPushLengths[pushKey] = bytes.length;
          }
        }

        final deviceFile =
            File(p.join(spoolDir.path, 'devices', '$_deviceId.json'));
        final deviceManifestBytes =
            await deviceFile.exists() ? await deviceFile.readAsBytes() : null;

        return _WebDavSyncSnapshot(
          deviceId: _deviceId!,
          filesToUpload: filesToUpload,
          pendingPushLengths: pendingPushLengths,
          deviceManifestBytes: deviceManifestBytes,
          pullCursors: cursorMap,
        );
      });

      if (snapshot == null ||
          _disposed ||
          gen != _webDavGeneration ||
          _webDavConfig != config) {
        return;
      }

      // Phase 2: pure HTTP network I/O outside _serialQueue.
      final client = WebDavClient(config);
      await client.ensureDirectory('devices');
      await client.ensureDirectory('events/${snapshot.deviceId}');

      final updatedCursors = <String, int>{};
      for (final entry in snapshot.filesToUpload.entries) {
        if (_disposed || gen != _webDavGeneration) return;
        await client.uploadBytes(
          entry.key,
          entry.value,
          contentType: 'application/x-ndjson',
        );
        final pushKey = 'webdav_push:${entry.key}';
        final len = snapshot.pendingPushLengths[pushKey];
        if (len != null) {
          updatedCursors[pushKey] = len;
        }
      }

      if (snapshot.deviceManifestBytes != null &&
          !_disposed &&
          gen == _webDavGeneration) {
        await client.uploadBytes(
          'devices/${snapshot.deviceId}.json',
          snapshot.deviceManifestBytes!,
          contentType: 'application/json',
        );
      }

      final remoteDevices = await client.listDirectory('events');
      final incomingEvents = <SyncEvent>[];

      for (final devDir in remoteDevices) {
        if (_disposed || gen != _webDavGeneration) return;
        if (!devDir.isCollection) continue;
        final remoteFiles = await client.listDirectory(devDir.relativePath);
        for (final remoteFile in remoteFiles) {
          if (remoteFile.isCollection ||
              !remoteFile.name.toLowerCase().endsWith('.jsonl')) {
            continue;
          }
          final pullKey = 'webdav_pull:${remoteFile.relativePath}';
          final prevBytes = snapshot.pullCursors[pullKey] ?? -1;
          final remoteLen = remoteFile.contentLength;
          if (remoteLen != null && remoteLen == 0) continue;
          if (remoteLen != null && remoteLen == prevBytes) continue;

          final bytes = await client.downloadFile(remoteFile.relativePath);
          if (bytes == null || bytes.isEmpty) continue;
          if (bytes.length == prevBytes) continue;

          var lastNewline = -1;
          for (var i = bytes.length - 1; i >= 0; i--) {
            if (bytes[i] == 0x0A) {
              lastNewline = i;
              break;
            }
          }
          if (lastNewline < 0) continue;

          final offsetStart =
              (prevBytes >= 0 && prevBytes < lastNewline + 1) ? prevBytes : 0;
          final slice = bytes.sublist(offsetStart, lastNewline + 1);
          final decoded = utf8.decode(slice, allowMalformed: true);
          for (final line in const LineSplitter().convert(decoded)) {
            final ev = SyncEvent.tryFromJsonLine(line);
            if (ev != null) {
              incomingEvents.add(ev);
            }
          }
          updatedCursors[pullKey] = lastNewline + 1;
        }
      }

      // Phase 3: fast local merge & cursor persistence inside _serialQueue.
      await _enqueue(() async {
        if (_disposed || gen != _webDavGeneration || _webDavConfig != config) {
          return;
        }
        if (incomingEvents.isNotEmpty) {
          incomingEvents.sort((a, b) => a.hlc.compareTo(b.hlc));
          final result = await _mergeEngine.applyEvents(
            incomingEvents,
            clock: _clock,
          );
          if (result.appliedCount > 0 && !_disposed) {
            _dataChangedController.add(null);
          }
        }
        if (updatedCursors.isNotEmpty) {
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          await db.transaction(() async {
            for (final entry in updatedCursors.entries) {
              await db.into(db.syncCursors).insertOnConflictUpdate(
                    SyncCursorsCompanion.insert(
                      filePath: entry.key,
                      byteOffset: Value(entry.value),
                      lastModifiedMs: Value(nowMs),
                    ),
                  );
            }
          });
        }
        _emitStatus(SyncStatusSnapshot(
          state: SyncConnectionState.synced,
          lastSyncAt: DateTime.now(),
        ));
      });
    } on WebDavException catch (err) {
      if (!_disposed && gen == _webDavGeneration) {
        final msg = (err.statusCode == 401 || err.statusCode == 403)
            ? 'WebDAV: ошибка авторизации (${err.statusCode})'
            : 'WebDAV: ${err.message}';
        _emitStatus(SyncStatusSnapshot(
          state: SyncConnectionState.error,
          errorMessage: msg,
        ));
      }
    } catch (_) {
      if (!_disposed && gen == _webDavGeneration) {
        _emitStatus(const SyncStatusSnapshot(
          state: SyncConnectionState.error,
          errorMessage: 'WebDAV: нет подключения к серверу',
        ));
      }
    } finally {
      _activeWebDavSync = null;
      final resync = _webDavResyncRequested;
      _webDavResyncRequested = false;
      final activeDav = _webDavConfig;
      if (resync &&
          !_disposed &&
          gen == _webDavGeneration &&
          activeDav != null &&
          activeDav.isValid) {
        unawaited(_runWebDavSync(activeDav, exportExistingIfNeeded: true));
      }
    }
  }

  Future<void> _startWebDavPolling() async {
    if (_disposed) return;
    await _stopWatching();
    _pollTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!_disposed) {
        syncNow();
      }
    });
  }

  Future<Directory> _resolveSpoolDirectory() async {
    if (spoolDirProvider != null) {
      return spoolDirProvider!();
    }
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'organizer_webdav_spool'));
  }

  Future<void> _startWatching(String folderPath) async {
    if (_disposed) return;
    await _stopWatching();

    final eventsDir = Directory(p.join(folderPath, 'events'));
    if (PlatformInfo.isDesktop && await eventsDir.exists()) {
      try {
        _watchSub = eventsDir
            .watch(recursive: true)
            .listen((_) => _scheduleDebouncedSync());
      } catch (_) {
        // Fallback polling timer remains active even if OS watcher fails.
      }
    }

    _pollTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (!_disposed) {
        syncNow();
      }
    });
  }

  void _scheduleDebouncedSync({
    Duration delay = const Duration(seconds: 5),
  }) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      if (!_disposed) {
        syncNow();
      }
    });
  }

  Future<void> _stopWatching() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    await _watchSub?.cancel();
    _watchSub = null;
  }

  Future<Directory> _resolveExportDirectory() async {
    final syncPath = _syncFolderPath;
    if (syncPath != null && syncPath.isNotEmpty) {
      return Directory(p.join(syncPath, 'exports'));
    }
    if (defaultExportDirProvider != null) {
      return defaultExportDirProvider!();
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'PersonalOS_Exports'));
  }

  void _emitStatus(SyncStatusSnapshot snapshot) {
    if (!_disposed) {
      onStatusChanged?.call(snapshot);
    }
  }

  static String _generateDeviceId() {
    final prefix = PlatformInfo.defaultDevicePrefix;
    final shortUuid = UuidV7.generate().replaceAll('-', '').substring(0, 8);
    return '$prefix-$shortUuid';
  }

  static String _deviceName() {
    try {
      return Platform.localHostname;
    } catch (_) {
      return 'device';
    }
  }

  static String _osLabel() {
    if (PlatformInfo.isWindows) return 'windows';
    if (PlatformInfo.isAndroid) return 'android';
    return 'desktop';
  }
}

class _WebDavSyncSnapshot {
  final String deviceId;
  final Map<String, List<int>> filesToUpload;
  final Map<String, int> pendingPushLengths;
  final List<int>? deviceManifestBytes;
  final Map<String, int> pullCursors;

  const _WebDavSyncSnapshot({
    required this.deviceId,
    required this.filesToUpload,
    required this.pendingPushLengths,
    required this.deviceManifestBytes,
    required this.pullCursors,
  });
}
