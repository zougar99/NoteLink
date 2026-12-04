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
    this.isPinned = false,
    this.isFavorite = false,
    this.isArchived = false,
    this.color,
    this.categoryId,
    this.reminderAt,
    this.reminderNotified = false,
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
      isPinned: _asBool(map['is_pinned']),
      isFavorite: _asBool(map['is_favorite']),
      isArchived: _asBool(map['is_archived']),
      color: (map['color'] as num?)?.toInt(),
      categoryId: map['category_id'] as String?,
      reminderAt: (map['reminder_at'] as num?) == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch((map['reminder_at'] as num).toInt()),
      reminderNotified: _asBool(map['reminder_notified']),
    );
  }

  static bool _asBool(Object? value) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    return false;
  }

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String deviceId;
  final SyncStatus syncStatus;
  final bool isDeleted;
  final bool isPinned;
  final bool isFavorite;
  final bool isArchived;

  /// Optional card color as 0xAARRGGBB; null means the theme default.
  final int? color;

  /// Optional category (folder-like grouping) id.
  final String? categoryId;

  /// Optional reminder time for this note.
  final DateTime? reminderAt;

  /// Whether the reminder notification was already shown.
  final bool reminderNotified;

  bool get isActive => !isDeleted;

  bool get isEmpty => title.trim().isEmpty && content.trim().isEmpty;

  /// Short plain-text preview used by cards, lists and search results.
  ///
  /// The title is rendered separately, so the preview never repeats it.
  String get preview {
    final String text = content
        .replaceAll(RegExp(r'[#>*_`~\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty) {
      return title.trim();
    }
    return text;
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
    bool? isPinned,
    bool? isFavorite,
    bool? isArchived,
    int? color,
    bool clearColor = false,
    String? categoryId,
    bool clearCategory = false,
    DateTime? reminderAt,
    bool clearReminder = false,
    bool? reminderNotified,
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
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      isArchived: isArchived ?? this.isArchived,
      color: clearColor ? null : (color ?? this.color),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      reminderAt: clearReminder ? null : (reminderAt ?? this.reminderAt),
      reminderNotified: reminderNotified ?? this.reminderNotified,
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
      'is_pinned': isPinned,
      'is_favorite': isFavorite,
      'is_archived': isArchived,
      'color': color,
      'category_id': categoryId,
      'reminder_at': reminderAt?.millisecondsSinceEpoch,
      'reminder_notified': reminderNotified,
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

  @override
  String toString() => 'Note($id, "$title")';
}
