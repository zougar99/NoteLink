import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper around the local notification plugin used by NoteLink.
///
/// Supports Android channels and Windows toasts through the same Dart API
/// (the plugin implements the native backends).
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static const String defaultChannelId = 'notelink_default';
  static const String syncChannelId = 'notelink_sync';

  Future<void> initialize() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwinSettings = DarwinInitializationSettings();
    const WindowsInitializationSettings windowsSettings = WindowsInitializationSettings(
      appName: 'NoteLink',
      appUserModelId: 'NoteLink.NoteLink.1.0.0',
      guid: 'a1b2c3d4-e5f6-4a5b-8c9d-0e1f2a3b4c5d',
    );
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      windows: windowsSettings,
    );
    await _plugin.initialize(settings: settings);
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? channelId,
  }) async {
    final String effectiveChannel = channelId ?? defaultChannelId;
    final NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        effectiveChannel,
        effectiveChannel == syncChannelId ? 'Sync' : 'NoteLink',
        channelDescription: 'NoteLink notifications',
        importance: Importance.defaultImportance,
      ),
    );
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  Future<void> cancel(int id) async {
    await _plugin.cancel(id: id);
  }
}
