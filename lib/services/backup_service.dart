import 'dart:convert';

import 'package:note_link/domain/entities/note.dart';

/// Versioned local backup format for NoteLink exports.
///
/// Version 1 stays readable: newer optional fields (pin/favorite/archive/color)
/// are simply absent in old files and default to false/null.
const int backupFormatVersion = 1;

class BackupService {
  BackupService();

  /// Exports notes to a versioned JSON document.
  String exportNotes(List<Note> notes) {
    final Map<String, dynamic> payload = <String, dynamic>{
      'format': 'note_link_backup',
      'version': backupFormatVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'notes': <Map<String, dynamic>>[
        for (final Note note in notes) note.toMap(),
      ],
    };
    return jsonEncode(payload);
  }

  /// Imports notes from a versioned backup, skipping entries without an id.
  List<Note> importNotes(String json) {
    final Map<String, dynamic> payload = jsonDecode(json) as Map<String, dynamic>;
    final int version = (payload['version'] as num?)?.toInt() ?? 0;
    if (version > backupFormatVersion) {
      throw FormatException('Unsupported backup version: $version');
    }
    final List<dynamic> notesJson = (payload['notes'] as List<dynamic>?) ?? const <dynamic>[];
    final List<Note> imported = <Note>[];
    for (final dynamic item in notesJson) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final Note note = Note.fromMap(item);
      if (note.id.isNotEmpty) {
        imported.add(note);
      }
    }
    return imported;
  }
}
