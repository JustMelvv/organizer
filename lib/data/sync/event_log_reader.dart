import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'sync_event.dart';

/// Incremental read result for one JSONL file inside `<syncDir>/events/`.
class FileReadChunk {
  final String relativePath;
  final List<SyncEvent> events;
  final int newByteOffset;
  final int lastModifiedMs;

  const FileReadChunk({
    required this.relativePath,
    required this.events,
    required this.newByteOffset,
    required this.lastModifiedMs,
  });
}

/// Reads complete `\n`-terminated lines from all `.jsonl` files in `events/`,
/// including `.sync-conflict-*` files, without losing incomplete trailing writes.
class EventLogReader {
  const EventLogReader();

  Future<List<FileReadChunk>> readIncremental(
    Directory syncDir,
    Map<String, int> existingOffsets,
  ) async {
    final eventsRoot = Directory(p.join(syncDir.path, 'events'));
    if (!await eventsRoot.exists()) {
      return const <FileReadChunk>[];
    }

    final files = <File>[];
    await for (final entity in eventsRoot.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is File && entity.path.toLowerCase().endsWith('.jsonl')) {
        files.add(entity);
      }
    }

    final chunks = <FileReadChunk>[];
    for (final file in files) {
      final relPath = p.posix.normalize(
        p
            .relative(file.path, from: syncDir.path)
            .replaceAll(r'\', '/'),
      );
      final stat = await file.stat();
      final length = stat.size;
      if (length <= 0) continue;

      var offset = existingOffsets[relPath] ?? 0;
      if (offset < 0 || offset > length) {
        offset = 0;
      }
      if (offset == length) {
        continue;
      }

      final raf = await file.open(mode: FileMode.read);
      final List<int> bytes;
      try {
        await raf.setPosition(offset);
        bytes = await raf.read(length - offset);
      } finally {
        await raf.close();
      }

      var lastNewline = -1;
      for (var i = bytes.length - 1; i >= 0; i--) {
        if (bytes[i] == 0x0A) {
          lastNewline = i;
          break;
        }
      }

      if (lastNewline < 0) {
        // Incomplete tail without terminating '\n'; keep existing offset until finished.
        continue;
      }

      final completeBytes = bytes.sublist(0, lastNewline + 1);
      final decoded = utf8.decode(completeBytes, allowMalformed: true);
      final parsedEvents = <SyncEvent>[];
      for (final line in const LineSplitter().convert(decoded)) {
        final event = SyncEvent.tryFromJsonLine(line);
        if (event != null) {
          parsedEvents.add(event);
        }
      }

      chunks.add(
        FileReadChunk(
          relativePath: relPath,
          events: parsedEvents,
          newByteOffset: offset + lastNewline + 1,
          lastModifiedMs: stat.modified.millisecondsSinceEpoch,
        ),
      );
    }

    chunks.sort((a, b) => a.relativePath.compareTo(b.relativePath));
    return chunks;
  }
}
