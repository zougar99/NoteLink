import 'package:flutter/foundation.dart';

/// Kinds of media NoteLink stores.
enum MediaKind {
  image('image', 'Image'),
  audio('audio', 'Audio'),
  file('file', 'File');

  const MediaKind(this.key, this.label);

  final String key;
  final String label;

  static MediaKind fromKey(String value) {
    for (final MediaKind kind in MediaKind.values) {
      if (kind.key == value) {
        return kind;
      }
    }
    return MediaKind.file;
  }
}

/// One stored media item (image, audio recording or file attachment).
///
/// The bytes live in the managed media folder; only metadata and a relative
/// path are stored in SQLite. [absolutePath] is resolved by the repository.
@immutable
class MediaItem {
  const MediaItem({
    required this.id,
    required this.kind,
    required this.fileName,
    required this.mimeType,
    required this.byteSize,
    required this.sha256,
    required this.relativePath,
    required this.absolutePath,
    required this.createdAt,
    this.isFavorite = false,
    this.noteId,
    this.width,
    this.height,
    this.durationMs,
    this.thumbnailPath,
    this.isDeleted = false,
  });

  final String id;
  final MediaKind kind;
  final String fileName;
  final String mimeType;
  final int byteSize;
  final String sha256;
  final String relativePath;
  final String absolutePath;
  final DateTime createdAt;
  final bool isFavorite;
  final String? noteId;
  final int? width;
  final int? height;
  final int? durationMs;
  final String? thumbnailPath;
  final bool isDeleted;

  bool get isInInbox => noteId == null && !isDeleted;

  String get sizeLabel {
    if (byteSize < 1024) {
      return '$byteSize B';
    }
    if (byteSize < 1024 * 1024) {
      return '${(byteSize / 1024).toStringAsFixed(1)} KB';
    }
    if (byteSize < 1024 * 1024 * 1024) {
      return '${(byteSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(byteSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  MediaItem copyWith({
    String? fileName,
    String? noteId,
    bool clearNote = false,
    bool? isFavorite,
    bool? isDeleted,
  }) {
    return MediaItem(
      id: id,
      kind: kind,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType,
      byteSize: byteSize,
      sha256: sha256,
      relativePath: relativePath,
      absolutePath: absolutePath,
      createdAt: createdAt,
      isFavorite: isFavorite ?? this.isFavorite,
      noteId: clearNote ? null : (noteId ?? this.noteId),
      width: width,
      height: height,
      durationMs: durationMs,
      thumbnailPath: thumbnailPath,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }
}
