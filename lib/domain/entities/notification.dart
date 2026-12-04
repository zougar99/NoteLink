import 'package:flutter/foundation.dart';

/// Kinds of in-app notifications.
enum AppNotificationType {
  mediaReceived('media_received', 'New media'),
  noteCreated('note_created', 'New note'),
  transfer('transfer', 'Transfer'),
  sync('sync', 'Synchronization'),
  device('device', 'Device'),
  system('system', 'NoteLink');

  const AppNotificationType(this.key, this.label);

  final String key;
  final String label;

  static AppNotificationType fromKey(String value) {
    for (final AppNotificationType type in AppNotificationType.values) {
      if (type.key == value) {
        return type;
      }
    }
    return AppNotificationType.system;
  }
}

/// One entry in the notification centre.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.entityId,
    this.isRead = false,
  });

  final String id;
  final AppNotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? entityId;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: createdAt,
      entityId: entityId,
      isRead: isRead ?? this.isRead,
    );
  }
}
