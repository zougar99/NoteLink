import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/entities/media.dart';
import '../../domain/entities/organization.dart';
import '../dao/attachments_dao.dart';
import '../dao/note_meta_dao.dart';
import '../storage/media_store.dart';

/// Imports files into the managed media store and keeps the database in sync.
///
/// Identical bytes are stored once (content hash); the database row is reused so
/// the same picture can be referenced again without duplicating disk usage.
class MediaRepository {
  MediaRepository({
    required this.dao,
    required this.store,
    required this.meta,
  });

  final AttachmentsDao dao;
  final MediaStore store;
  final NoteMetaDao meta;

  static const Uuid _uuid = Uuid();

  Future<MediaItem> importFile(
    File file, {
    String? noteId,
    MediaKind? kind,
    int? durationMs,
    int? width,
    int? height,
  }) async {
    final String mime = mimeTypeForPath(file.path);
    final MediaKind resolved = kind ?? kindForMime(mime);
    final ({String sha, String relativePath, int byteSize}) stored =
        await store.importFile(file, kind: resolved.key);

    final MediaItem? existing = await dao.findBySha(stored.sha);
    if (existing != null) {
      if (noteId != null && existing.noteId != noteId) {
        await dao.setNoteId(existing.id, noteId);
        return (await dao.get(existing.id))!;
      }
      return existing;
    }

    final MediaItem item = await dao.insert(
      id: _uuid.v4(),
      kind: resolved,
      fileName: p.basename(file.path),
      mimeType: mime,
      byteSize: stored.byteSize,
      sha256: stored.sha,
      relativePath: stored.relativePath,
      noteId: noteId,
      durationMs: durationMs,
      width: width,
      height: height,
    );
    await meta.recordActivity(
      type: ActivityType.mediaImported,
      entityId: item.id,
      title: item.fileName,
      detail: resolved.label,
    );
    return item;
  }

  Future<List<MediaItem>> importFiles(Iterable<File> files, {String? noteId}) async {
    final List<MediaItem> imported = <MediaItem>[];
    for (final File file in files) {
      imported.add(await importFile(file, noteId: noteId));
    }
    return imported;
  }

  Stream<List<MediaItem>> watch({MediaKind? kind, bool unfiled = false}) {
    return dao.watch(kind: kind, unfiled: unfiled);
  }

  Future<void> setFavorite(MediaItem item, bool value) => dao.setFavorite(item.id, value);

  Future<void> rename(MediaItem item, String fileName) => dao.rename(item.id, fileName);

  /// Moves an item from the Smart Inbox into a note (or back to the inbox).
  Future<void> setNote(MediaItem item, String? noteId) => dao.setNoteId(item.id, noteId);

  Future<void> delete(MediaItem item) async {
    await dao.softDelete(item.id);
    await meta.recordActivity(
      type: ActivityType.mediaDeleted,
      entityId: item.id,
      title: item.fileName,
      detail: item.kind.label,
    );
  }

  Future<void> restore(MediaItem item) => dao.restore(item.id);

  Future<void> deletePermanently(MediaItem item) => dao.purge(item.id);
}
