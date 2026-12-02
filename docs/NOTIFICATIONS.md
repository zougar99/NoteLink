# Notifications

`LocalNotificationService` wraps `flutter_local_notifications`.

- **Android**: `AndroidNotificationDetails` channels. Default channel `notelink_default`,
  sync channel `notelink_sync`. `POST_NOTIFICATIONS` permission on Android 13+.
- **Windows**: C++/WinRT toasts (`WindowsInitializationSettings`, app name `NoteLink`,
  appUserModelId, GUID). 

## Categories (toggleable in Settings)

- Sync notifications (`notifications.sync`)
- Note notifications (`notifications.notes`)

Notifications are local; nothing is sent to a server. Notifications degrade
gracefully if unsupported. 
