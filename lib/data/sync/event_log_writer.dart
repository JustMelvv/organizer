import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/hlc/hlc_clock.dart';
import 'sync_event.dart';

/// Append-only per-device JSONL writer for the Syncthing shared directory.
class EventLogWriter {
  const EventLogWriter();

  /// Ensures `meta.json`, `devices/<deviceId>.json`, `events/<deviceId>/`,
  /// `snapshots/`, and `exports/` exist inside [syncDir].
  Future<void> ensureFolderStructure(
    Directory syncDir, {
    required String deviceId,
    required String deviceName,
    required String os,
    String? lastHlc,
  }) async {
    await syncDir.create(recursive: true);

    final metaFile = File(p.join(syncDir.path, 'meta.json'));
    if (!await metaFile.exists()) {
      await metaFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, Object?>{
          'schemaVersion': 1,
          'app': 'personal-os',
        }),
        flush: true,
      );
    }

    await Directory(p.join(syncDir.path, 'devices')).create(recursive: true);
    await Directory(p.join(syncDir.path, 'events', deviceId))
        .create(recursive: true);
    await Directory(p.join(syncDir.path, 'snapshots')).create(recursive: true);
    await Directory(p.join(syncDir.path, 'exports')).create(recursive: true);

    final deviceFile = File(p.join(syncDir.path, 'devices', '$deviceId.json'));
    final devicePayload = <String, Object?>{
      'deviceId': deviceId,
      'name': deviceName,
      'os': os,
      'lastHlc': lastHlc,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    await deviceFile.writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(devicePayload)}\n',
      flush: true,
    );
  }

  /// Appends a single [event] atomically to `events/<deviceId>/<YYYY-MM>.jsonl`.
  Future<void> appendEvent(Directory syncDir, SyncEvent event) {
    return appendEventsBatch(syncDir, <SyncEvent>[event]);
  }

  /// Appends [events] grouped by `(deviceId, YYYY-MM)` and flushes each file.
  Future<void> appendEventsBatch(
    Directory syncDir,
    List<SyncEvent> events,
  ) async {
    if (events.isEmpty) return;

    final grouped = <String, StringBuffer>{};
    for (final event in events) {
      final ts = HlcTimestamp.parse(event.hlc);
      final monthKey = _monthKeyFromEpochMs(ts.epochMs);
      final fileKey = '${event.deviceId}|$monthKey';
      final buffer = grouped.putIfAbsent(fileKey, StringBuffer.new);
      buffer.write(event.toJsonLine());
    }

    for (final entry in grouped.entries) {
      final sep = entry.key.indexOf('|');
      final deviceId = entry.key.substring(0, sep);
      final monthKey = entry.key.substring(sep + 1);
      final dir = Directory(p.join(syncDir.path, 'events', deviceId));
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, '$monthKey.jsonl'));
      final raf = await file.open(mode: FileMode.append);
      try {
        final bytes = utf8.encode(entry.value.toString());
        await raf.writeFrom(bytes);
        await raf.flush();
      } finally {
        await raf.close();
      }
    }
  }

  static String _monthKeyFromEpochMs(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$y-$m';
  }
}
