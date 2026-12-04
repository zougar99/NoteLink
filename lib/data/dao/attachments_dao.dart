import 'package:drift/drift.dart';

import '../../domain/entities/media.dart';
import '../database/app_database.dart';
import '../storage/media_store.dart';

/// Persistence for stored media (images, audio and files).
class AttachmentsDao {
  AttachmentsDao(this.database, this.store);

  final AppDatabase database;
  final MediaStore store;

  MediaItem _toItem(AttachmentRow row) {
    return MediaItem(
      id: row.id,
      kind: MediaKind.fromKey(row.kind),
      fileName: row.fileName,
      mimeType: row.mimeType,
      byteSize: row.byteSize,
      sha256: row.sha256,
      relativePath: row.relativePath,
      absolutePath: store.fileFor(row.relativePath).path,
      thumbnailPath: row.thumbnailPath,
      width: row.width,
      height: row.height,
      durationMs: row.durationMs,
      noteId: row.noteId,
      isFavorite: row.isFavorite,
      createdAt: row.createdAt ?? DateTime.now(),
      isDeleted: row.deletedAt != null,
    );
  }

  /// Emits stored media, newest first. [kind] limits the list to one type and
  /// [unfiled] limits it to items that are not attached to a note.
  Stream<List<MediaItem>> watch({MediaKind? kind, bool unfiled = false}) {
    final query = database.select(database.attachments)..where((a) => a.deletedAt.isNull());
    if (kind != null) {
      query.where((a) => a.kind.equals(kind.key));
    }
    if (unfiled) {
      query.where((a) => a.noteId.isNull());
    }
    query.orderBy([(a) => OrderingTerm.desc(a.createdAt)]);
    return query.watch().map((List<AttachmentRow> rows) => rows.map(_toItem).toList(growable: false));
  }

  /// Emits media attached to a single note.
  Stream<List<MediaItem>> watchForNote(String noteId) {
    final query = database.select(database.attachments)
      ..where((a) => a.deletedAt.isNull() & a.noteId.equals(noteId))
      ..orderBy([(a) => OrderingTerm.desc(a.createdAt)]);
    return query.watch().map((List<AttachmentRow> rows) => rows.map(_toItem).toList(growable: false));
  }

  Future<MediaItem?> get(String id) async {
    final AttachmentRow? row = await (database.select(database.attachments)
          ..where((a) => a.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toItem(row);
  }

  Future<MediaItem?> findBySha(String sha) async {
    final AttachmentRow? row = await (database.select(database.attachments)
          ..where((a) => a.sha256.equals(sha) & a.deletedAt.isNull())
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : _toItem(row);
  }

  Future<MediaItem> insert({
    required String id,
    required MediaKind kind,
    required String fileName,
    required String mimeType,
    required int byteSize,
    required String sha256,
    required String relativePath,
    String? noteId,
    int? width,
    int? height,
    int? durationMs,
    String? deviceId,
  }) async {
    final DateTime now = DateTime.now();
    await database.into(database.attachments).insert(
          AttachmentsCompanion.insert(
            id: id,
            kind: kind.key,
            fileName: fileName,
            mimeType: mimeType,
            byteSize: Value<int>(byteSize),
            sha256: sha256,
            relativePath: relativePath,
            noteId: Value<String?>(noteId),
            width: Value<int?>(width),
            height: Value<int?>(height),
            durationMs: Value<int?>(durationMs),
            createdAt: Value<DateTime?>(now),
            deviceId: Value<String?>(deviceId),
          ),
          mode: InsertMode.insertOrReplace,
        );
    final MediaItem? item = await get(id);
    return item!;
  }

  Future<void> setFavorite(String id, bool value) {
    return (database.update(database.attachments)..where((a) => a.id.equals(id)))
        .write(AttachmentsCompanion(isFavorite: Value<bool>(value)));
  }

  Future<void> setNoteId(String id, String? noteId) {
    return (database.update(database.attachments)..where((a) => a.id.equals(id)))
        .write(AttachmentsCompanion(noteId: Value<String?>(noteId)));
  }

  Future<void> rename(String id, String fileName) {
    return (database.update(database.attachments)..where((a) => a.id.equals(id)))
        .write(AttachmentsCompanion(fileName: Value<String>(fileName)));
  }

  Future<void> softDelete(String id) {
    return (database.update(database.attachments)..where((a) => a.id.equals(id)))
        .write(AttachmentsCompanion(deletedAt: Value<DateTime>(DateTime.now())));
  }

  Future<void> restore(String id) {
    return (database.update(database.attachments)..where((a) => a.id.equals(id)))
        .write(const AttachmentsCompanion(deletedAt: Value<DateTime?>(null)));
  }

  /// Deletes the row and (when no other row shares the file) the stored bytes.
  Future<void> purge(String id) async {
    final AttachmentRow? row = await (database.select(database.attachments)
          ..where((a) => a.id.equals(id)))
        .getSingleOrNull();
    if (row == null) {
      return;
    }
    await (database.delete(database.attachments)..where((a) => a.id.equals(id))).go();
    final int remaining = await (database.select(database.attachments)
          ..where((a) => a.relativePath.equals(row.relativePath)))
        .get()
        .then((List<AttachmentRow> rows) => rows.length);
    if (remaining == 0) {
      await store.deleteFile(row.relativePath);
    }
  }

  Future<int> totalBytes() async {
    final rows = await database.select(database.attachments).get();
    int total = 0;
    for (final AttachmentRow row in rows) {
      total += row.byteSize;
    }
    return total;
  }
}
