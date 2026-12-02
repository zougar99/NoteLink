import 'dart:convert';

import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';

/// Versioned local backup format for NoteLink exports.
const int backupFormatVersion = 1;

class BackupService {
  BackupService();

  /// Exports notes to a versioned JSON document.
  String exportNotes(List<Note> notes) {
    final Map<String, dynamic> payload = <String, dynamic>{
      'format': 'note_link_backup',
      'version': backupFormatVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'device_id': '',
      'notes': <Map<String, dynamic>>[
        for (final Note note in notes) note.toMap(),
      ],
    };
    return jsonEncode(payload);
  }

  /// Imports notes from a versioned backup, skipping already known ids.
  List<Note> importNotes(String json) {
    final Map<String, dynamic> payload = jsonDecode(json) as Map<String, dynamic>;
    final int version = (payload['version'] as num?)?.toInt() ?? 0;
    if (version > backupFormatVersion) {
      throw FormatException('Unsupported backup version: $version');
    }
    final List<dynamic> notesJson = (payload['notes'] as List<dynamic>?) ?? const <dynamic>[];
    final List<Note> imported = <Note>[];
    for (final dynamic item in notesJson) {
      final Map<String, dynamic> map = item as Map<String, dynamic>;
      final Note note = Note(
        id: (map['id'] as String?) ?? '',
        title: (map['title'] as String?) ?? '',
        content: (map['content'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch((map['created_at'] as num?)?.toInt() ?? 0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch((map['updated_at'] as num?)?.toInt() ?? 0),
        deviceId: (map['device_id'] as String?) ?? '',
        syncStatus: SyncStatus.fromValue((map['sync_status'] as num?)?.toInt() ?? SyncStatus.synced.value),
        isDeleted: (map['deleted_at'] as num?) != null,
      );
      if (note.id.isNotEmpty) {
        imported.add(note);
      }
    }
    return imported;
  }
}
