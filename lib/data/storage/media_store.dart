import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/media.dart';

/// Managed, content-addressed storage for media files.
///
/// Files are written once per unique content hash:
/// `<media root>/<kind>/<first two hash chars>/<sha256><extension>`.
/// The database only stores the relative path, so the folder can be moved or
/// backed up as a unit.
class MediaStore {
  MediaStore({required this.root});

  final Directory root;

  static Future<MediaStore> open() async {
    final Directory support = await getApplicationSupportDirectory();
    final Directory media = Directory(p.join(support.path, 'media'));
    if (!await media.exists()) {
      await media.create(recursive: true);
    }
    return MediaStore(root: media);
  }

  /// Absolute file for a stored relative path.
  File fileFor(String relativePath) => File(p.join(root.path, relativePath));

  /// Computes the SHA-256 of a file by streaming it (safe for large files).
  Future<String> hashOf(File file) async {
    final Digest digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  /// Stores [source] and returns its content hash and relative path.
  ///
  /// Existing identical content is reused instead of copied again.
  Future<({String sha, String relativePath, int byteSize})> importFile(
    File source, {
    required String kind,
  }) async {
    final String sha = await hashOf(source);
    final String extension = p.extension(source.path).toLowerCase();
    final String relativePath = '$kind/${sha.substring(0, 2)}/$sha$extension';
    final File destination = fileFor(relativePath);
    if (!await destination.exists()) {
      await destination.parent.create(recursive: true);
      await source.copy(destination.path);
    }
    final int size = await destination.length();
    return (sha: sha, relativePath: relativePath, byteSize: size);
  }

  /// Removes a stored file if no other database row uses it.
  Future<void> deleteFile(String relativePath) async {
    final File file = fileFor(relativePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<int> totalBytes() async {
    int total = 0;
    if (!await root.exists()) {
      return 0;
    }
    await for (final FileSystemEntity entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }
}

/// Best-effort MIME type from a file extension (no network lookup).
String mimeTypeForPath(String path) {
  switch (p.extension(path).toLowerCase()) {
    case '.png':
      return 'image/png';
    case '.jpg':
    case '.jpeg':
      return 'image/jpeg';
    case '.gif':
      return 'image/gif';
    case '.webp':
      return 'image/webp';
    case '.bmp':
      return 'image/bmp';
    case '.heic':
      return 'image/heic';
    case '.mp3':
      return 'audio/mpeg';
    case '.wav':
      return 'audio/wav';
    case '.m4a':
      return 'audio/mp4';
    case '.ogg':
      return 'audio/ogg';
    case '.flac':
      return 'audio/flac';
    case '.pdf':
      return 'application/pdf';
    case '.txt':
      return 'text/plain';
    case '.md':
      return 'text/markdown';
    case '.json':
      return 'application/json';
    case '.zip':
      return 'application/zip';
    case '.doc':
      return 'application/msword';
    case '.docx':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case '.xls':
      return 'application/vnd.ms-excel';
    case '.xlsx':
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    case '.ppt':
      return 'application/vnd.ms-powerpoint';
    case '.pptx':
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    default:
      return 'application/octet-stream';
  }
}

/// Picks the media kind from a MIME type.
MediaKind kindForMime(String mime) {
  if (mime.startsWith('image/')) {
    return MediaKind.image;
  }
  if (mime.startsWith('audio/')) {
    return MediaKind.audio;
  }
  return MediaKind.file;
}
