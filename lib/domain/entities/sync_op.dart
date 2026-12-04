import 'package:flutter/foundation.dart';

import 'note.dart';
import 'sync_status.dart';

/// The kind of mutation being synchronized.
enum SyncOpType { upsert, remove }

/// A normalized synchronization operation for a single note.
///
/// The operation is a full-state replacement for the note identified by
/// [id], including its organization metadata (pin/favorite/archive, color,
/// category and reminder). Conflicts are resolved on the receiving side by
/// comparing modification timestamps (last writer wins on newer values only).
@immutable
class SyncOp {
  const SyncOp({
    required this.id,
    required this.type,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    required this.deviceId,
    this.isPinned = false,
    this.isFavorite = false,
    this.isArchived = false,
    this.color,
    this.categoryId,
    this.reminderAt,
    this.reminderNotified = false,
    this.tags = const <String>[],
    this.tagsProvided = false,
    this.linkedNoteIds = const <String>[],
    this.linksProvided = false,
  });

  factory SyncOp.fromNote(
    Note note, {
    SyncOpType type = SyncOpType.upsert,
    List<String> tags = const <String>[],
    List<String> linkedNoteIds = const <String>[],
  }) {
    return SyncOp(
      id: note.id,
      type: type,
      title: note.title,
      content: note.content,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      deviceId: note.deviceId,
      isPinned: note.isPinned,
      isFavorite: note.isFavorite,
      isArchived: note.isArchived,
      color: note.color,
      categoryId: note.categoryId,
      reminderAt: note.reminderAt,
      reminderNotified: note.reminderNotified,
      tags: tags,
      tagsProvided: true,
      linkedNoteIds: linkedNoteIds,
      linksProvided: true,
    );
  }

  final String id;
  final SyncOpType type;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String deviceId;
  final bool isPinned;
  final bool isFavorite;
  final bool isArchived;
  final int? color;
  final String? categoryId;
  final DateTime? reminderAt;
  final bool reminderNotified;

  /// Tag names attached to the note.
  final List<String> tags;

  /// True when [tags] was part of the payload (older peers may omit it).
  final bool tagsProvided;

  /// Ids of the notes this note links to.
  final List<String> linkedNoteIds;

  /// True when [linkedNoteIds] was part of the payload.
  final bool linksProvided;

  /// Builds a tombstone operation (soft delete) for the given note id.
  static SyncOp tombstone(Note note) {
    return SyncOp(
      id: note.id,
      type: SyncOpType.remove,
      title: note.title,
      content: note.content,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      deviceId: note.deviceId,
      isPinned: note.isPinned,
      isFavorite: note.isFavorite,
      isArchived: note.isArchived,
      color: note.color,
      categoryId: note.categoryId,
      reminderAt: note.reminderAt,
      reminderNotified: note.reminderNotified,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'type': type.name,
      'title': title,
      'content': content,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'device_id': deviceId,
      'status': SyncStatus.synced.value,
      'is_pinned': isPinned,
      'is_favorite': isFavorite,
      'is_archived': isArchived,
      'color': color,
      'category_id': categoryId,
      'reminder_at': reminderAt?.millisecondsSinceEpoch,
      'reminder_notified': reminderNotified,
      'tags': tags,
      'linked_note_ids': linkedNoteIds,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SyncOp && other.id == id && other.type == type;
  }

  @override
  int get hashCode => Object.hash(id, type);

  @override
  String toString() => 'SyncOp(${type.name}, $id)';
}
