import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/notification.dart';
import '../database/app_database.dart';

/// Persistence for the in-app notification centre.
///
/// Notifications are de-duplicated by (type, entity) so re-importing or
/// re-syncing the same item never spams the list.
class NotificationsDao {
  NotificationsDao(this.database);

  final AppDatabase database;

  static const Uuid _uuid = Uuid();

  AppNotification _toNotification(NotificationRow row) {
    return AppNotification(
      id: row.id,
      type: AppNotificationType.fromKey(row.type),
      title: row.title,
      body: row.body,
      entityId: row.entityId,
      isRead: row.isRead,
      createdAt: row.createdAt ?? DateTime.now(),
    );
  }

  Stream<List<AppNotification>> watchAll({int limit = 200}) {
    final query = database.select(database.notifications)
      ..orderBy([(n) => OrderingTerm.desc(n.createdAt)])
      ..limit(limit);
    return query.watch().map(
          (List<NotificationRow> rows) => rows.map(_toNotification).toList(growable: false),
        );
  }

  Stream<int> watchUnreadCount() {
    final query = database.selectOnly(database.notifications)
      ..addColumns(<Expression<Object>>[database.notifications.id.count()])
      ..where(database.notifications.isRead.equals(false));
    return query.watchSingle().map((TypedResult row) => row.read(database.notifications.id.count()) ?? 0);
  }

  /// Adds a notification unless the same (type, entity) is still unread.
  Future<void> add({
    required AppNotificationType type,
    required String title,
    required String body,
    String? entityId,
  }) async {
    if (entityId != null) {
      final NotificationRow? existing = await (database.select(database.notifications)
            ..where((n) => n.type.equals(type.key) & n.entityId.equals(entityId))
            ..orderBy([(n) => OrderingTerm.desc(n.createdAt)])
            ..limit(1))
          .getSingleOrNull();
      if (existing != null) {
        return;
      }
    }
    await database.into(database.notifications).insert(
          NotificationsCompanion.insert(
            id: _uuid.v4(),
            type: type.key,
            title: title,
            body: body,
            entityId: Value<String?>(entityId),
            createdAt: Value<DateTime?>(DateTime.now()),
          ),
        );
  }

  Future<void> markRead(String id) {
    return (database.update(database.notifications)..where((n) => n.id.equals(id)))
        .write(const NotificationsCompanion(isRead: Value<bool>(true)));
  }

  Future<void> markAllRead() {
    return (database.update(database.notifications)..where((n) => n.isRead.equals(false)))
        .write(const NotificationsCompanion(isRead: Value<bool>(true)));
  }

  Future<void> remove(String id) {
    return (database.delete(database.notifications)..where((n) => n.id.equals(id))).go();
  }

  Future<void> clear() async {
    await database.delete(database.notifications).go();
  }
}
