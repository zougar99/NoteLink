import 'package:flutter/foundation.dart';

import 'sync_status.dart';

/// A user note owned by NoteLink.
///
/// Notes are identified by a client generated UUID and are synchronized by
/// full-state upsert operations keyed on that UUID. The modification timestamp
/// is the source of truth when two devices hold the same note (last-writer-wins
/// on strictly newer timestamps, see `SyncEngine`).
@immutable
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    required this.deviceId,
    required this.syncStatus,
    this.isDeleted = false,
  });

  factory Note.fromMap(Map<String, dynamic> map) {
    final int createdMillis =
        (map['created_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    final int updatedMillis =
        (map['updated_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    return Note(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      createdAt: createdMillis == 0 ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(createdMillis),
      updatedAt: updatedMillis == 0 ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(updatedMillis),
      deviceId: (map['device_id'] as String?) ?? '',
      syncStatus: SyncStatus.fromValue((map['sync_status'] as num?)?.toInt() ?? SyncStatus.synced.value),
      isDeleted: (map['deleted_at'] as num?) != null,
    );
  }

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String deviceId;
  final SyncStatus syncStatus;
  final bool isDeleted;

  bool get isActive => !isDeleted;

  String get preview {
    final String text = content.trim();
    if (text.isEmpty) {
      return title.trim();
    }
    if (title.trim().isEmpty) {
      return text;
    }
    return '$title — $text';
  }

  Note copyWith({
    String? id,
    String? title,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? deviceId,
    SyncStatus? syncStatus,
    bool? isDeleted,
  }) {
    return Note(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deviceId: deviceId ?? this.deviceId,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'content': content,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'device_id': deviceId,
      'sync_status': syncStatus.value,
      'deleted_at': isDeleted ? updatedAt.millisecondsSinceEpoch : null,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Note && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
