import 'package:flutter/foundation.dart';

/// A category groups notes the way a folder would, without forcing a tree.
@immutable
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.createdAt,
    this.color,
    this.sortOrder = 0,
    this.noteCount = 0,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final int? color;
  final int sortOrder;
  final int noteCount;

  Category copyWith({String? name, int? color, int? noteCount, bool clearColor = false}) {
    return Category(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      color: clearColor ? null : (color ?? this.color),
      sortOrder: sortOrder,
      noteCount: noteCount ?? this.noteCount,
    );
  }
}

/// A label that can be attached to any number of notes.
@immutable
class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.createdAt,
    this.color,
    this.noteCount = 0,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final int? color;
  final int noteCount;

  Tag copyWith({String? name, int? color, int? noteCount, bool clearColor = false}) {
    return Tag(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      color: clearColor ? null : (color ?? this.color),
      noteCount: noteCount ?? this.noteCount,
    );
  }
}

/// A previous version of a note, kept for recovery.
@immutable
class NoteRevision {
  const NoteRevision({
    required this.id,
    required this.noteId,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String noteId;
  final String title;
  final String content;
  final DateTime createdAt;

  String get preview {
    final String text = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) {
      return 'Empty note';
    }
    return text.length <= 120 ? text : '${text.substring(0, 120)}…';
  }
}

/// Kinds of events recorded in the activity timeline.
enum ActivityType {
  noteCreated('note_created', 'Note created'),
  noteEdited('note_edited', 'Note edited'),
  noteDeleted('note_deleted', 'Note deleted'),
  noteRestored('note_restored', 'Note restored'),
  noteArchived('note_archived', 'Note archived'),
  noteUnarchived('note_unarchived', 'Note unarchived'),
  mediaImported('media_imported', 'Media imported'),
  mediaDeleted('media_deleted', 'Media deleted'),
  other('other', 'Activity');

  const ActivityType(this.key, this.label);

  final String key;
  final String label;

  static ActivityType fromKey(String value) {
    for (final ActivityType type in ActivityType.values) {
      if (type.key == value) {
        return type;
      }
    }
    return ActivityType.other;
  }

  bool get isNoteEvent => key.startsWith('note_');
}

/// One entry in the activity timeline.
@immutable
class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.type,
    required this.entityId,
    required this.title,
    required this.createdAt,
    this.detail,
  });

  final String id;
  final ActivityType type;
  final String entityId;
  final String title;
  final DateTime createdAt;
  final String? detail;
}
