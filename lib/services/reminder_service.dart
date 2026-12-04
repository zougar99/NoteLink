import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/note.dart';
import '../domain/entities/notification.dart';
import '../providers/app_providers.dart';

/// Checks note reminders while the app is running and shows a local
/// notification when one is due.
///
/// This is intentionally lightweight: it is not a background scheduler, so a
/// reminder only fires while NoteLink is running. Due reminders are marked so
/// they are shown once.
class ReminderService {
  ReminderService(this._ref) {
    _timer = Timer.periodic(const Duration(seconds: 30), (Timer timer) {
      unawaited(_check());
    });
    unawaited(_check());
  }

  final Ref _ref;
  Timer? _timer;
  bool _busy = false;

  Future<void> _check() async {
    if (_busy) {
      return;
    }
    _busy = true;
    try {
      final List<Note> due = await _ref.read(notesDaoProvider).getDueReminders(DateTime.now());
      for (final Note note in due) {
        final String title = note.title.trim().isEmpty ? 'Untitled note' : note.title.trim();
        try {
          await _ref.read(localNotificationServiceProvider).show(
                id: note.id.hashCode & 0x7fffffff,
                title: 'NoteLink reminder',
                body: title,
              );
        } catch (_) {
          // Notifications are optional; the in-app entry below still records it.
        }
        await _ref.read(notesDaoProvider).markReminderNotified(note.id);
        await _ref.read(notificationsDaoProvider).add(
              type: AppNotificationType.system,
              title: 'Reminder',
              body: '“$title” is due',
              entityId: note.id,
            );
      }
    } catch (_) {
      // Never let a reminder failure break the app.
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

final Provider<ReminderService> reminderServiceProvider = Provider<ReminderService>((ref) {
  final ReminderService service = ReminderService(ref);
  ref.onDispose(service.dispose);
  return service;
});
