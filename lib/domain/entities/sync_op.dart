import 'package:flutter/foundation.dart';

import 'note.dart';
import 'sync_status.dart';

/// The kind of mutation being synchronized.
enum SyncOpType { upsert, remove }

/// A normalized synchronization operation for a single note.
///
/// The operation is a full-state replacement for the note identified by
/// [id]. Conflicts are resolved on the receiving side by comparing
/// modification timestamps (last writer wins on newer values only).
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
  });

  factory SyncOp.fromNote(Note note, {SyncOpType type = SyncOpType.upsert}) {
    return SyncOp(
      id: note.id,
      type: type,
      title: note.title,
      content: note.content,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      deviceId: note.deviceId,
    );
  }

  final String id;
  final SyncOpType type;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String deviceId;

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
  String toString() {
    return 'SyncOp(${type.name}, $id)';
  }
}
