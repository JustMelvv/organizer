import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/date/local_date.dart';
import '../db/app_database.dart';
import 'sync_exporter.dart';

/// Metadata for an on-device daily automatic backup slot.
class LocalBackupEntry {
  final int slot;
  final File file;
  final DateTime modifiedAt;
  final int sizeBytes;

  const LocalBackupEntry({
    required this.slot,
    required this.file,
    required this.modifiedAt,
    required this.sizeBytes,
  });
}

/// Manages daily rotating local JSON backups on device (maximum 2 files
/// overwriting each other in turn once per day).
class LocalBackupService {
  final AppDatabase db;
  final Future<Directory> Function()? backupDirProvider;
  final Future<Directory> Function()? exportsDirProvider;

  const LocalBackupService({
    required this.db,
    this.backupDirProvider,
    this.exportsDirProvider,
  });

  static const int maxSlots = 2;

  Future<Directory> resolveBackupDirectory() async {
    if (backupDirProvider != null) {
      return backupDirProvider!();
    }
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'local_backups'));
  }

  Future<Directory> resolveExportsDirectory({String? syncFolderPath}) async {
    if (exportsDirProvider != null) {
      return exportsDirProvider!();
    }
    if (syncFolderPath != null && syncFolderPath.isNotEmpty) {
      return Directory(p.join(syncFolderPath, 'exports'));
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'PersonalOS_Exports'));
  }

  /// Writes one daily automatic backup into the alternating slot (`1 <-> 2`)
  /// if no automatic backup was created for [today] yet.
  Future<bool> runDailyBackupIfNeeded({LocalDate? today}) async {
    final dir = await resolveBackupDirectory();
    await dir.create(recursive: true);

    final todayKey = (today ?? LocalDate.today()).toIsoString();
    final metaFile = File(p.join(dir.path, 'backup_meta.json'));

    String? lastDate;
    var lastSlot = 0;
    if (await metaFile.exists()) {
      try {
        final raw = jsonDecode(await metaFile.readAsString());
        if (raw is Map<String, dynamic>) {
          lastDate = raw['lastDate'] as String?;
          final slotRaw = raw['lastSlot'];
          if (slotRaw is num) lastSlot = slotRaw.toInt();
        }
      } catch (_) {}
    }

    if (lastDate == todayKey && (lastSlot == 1 || lastSlot == 2)) {
      final currentSlotFile = File(p.join(dir.path, 'backup_slot_$lastSlot.json'));
      if (await currentSlotFile.exists()) {
        return false;
      }
    }

    final nextSlot = lastSlot == 1 ? 2 : 1;
    final targetFile = File(p.join(dir.path, 'backup_slot_$nextSlot.json'));
    final payload = await SyncExporter(db: db).buildBackupPayload();

    await targetFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
    await metaFile.writeAsString(
      jsonEncode(<String, Object?>{
        'lastDate': todayKey,
        'lastSlot': nextSlot,
      }),
      flush: true,
    );

    // Ensure at most the 2 rotating slot files remain in local_backups/.
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name != 'backup_slot_1.json' &&
          name != 'backup_slot_2.json' &&
          name != 'backup_meta.json') {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
    return true;
  }

  /// Lists up to 2 automatic daily backups present on disk, newest first.
  Future<List<LocalBackupEntry>> listBackups() async {
    final dir = await resolveBackupDirectory();
    if (!await dir.exists()) return const <LocalBackupEntry>[];
    final entries = <LocalBackupEntry>[];
    for (var slot = 1; slot <= maxSlots; slot++) {
      final file = File(p.join(dir.path, 'backup_slot_$slot.json'));
      if (!await file.exists()) continue;
      final stat = await file.stat();
      entries.add(
        LocalBackupEntry(
          slot: slot,
          file: file,
          modifiedAt: stat.modified,
          sizeBytes: stat.size,
        ),
      );
    }
    entries.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return entries;
  }

  /// Lists manual JSON export files from `exports/`, newest first.
  Future<List<File>> listExportedJsonFiles({String? syncFolderPath}) async {
    final dir = await resolveExportsDirectory(syncFolderPath: syncFolderPath);
    if (!await dir.exists()) return const <File>[];
    final files = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.json')) {
        files.add(entity);
      }
    }
    files.sort(
      (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
    );
    return files;
  }
}
