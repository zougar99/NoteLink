import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:uuid/uuid.dart';

import '../app/sections.dart';
import '../core/device.dart';
import '../domain/entities/media.dart';
import '../domain/entities/note.dart';
import '../domain/entities/notification.dart';
import '../domain/entities/sync_status.dart';
import '../providers/app_providers.dart';

/// Receives content shared from other Android apps.
///
/// Shared text becomes a note; shared images/audio/files are imported into the
/// managed media store and land in the Smart Inbox. On Windows this service is
/// inert (the plugin is Android-only).
class ShareIntentService {
  ShareIntentService(this._ref);

  final Ref _ref;
  StreamSubscription<List<SharedMediaFile>>? _subscription;

  Future<void> start() async {
    if (!Platform.isAndroid) {
      return;
    }
    try {
      final List<SharedMediaFile> initial =
          await ReceiveSharingIntent.instance.getInitialMedia();
      if (initial.isNotEmpty) {
        await _handle(initial);
      }
      _subscription = ReceiveSharingIntent.instance.getMediaStream().listen(
        (List<SharedMediaFile> files) {
          if (files.isNotEmpty) {
            unawaited(_handle(files));
          }
        },
      );
    } catch (_) {
      // The share channel is optional; keep the app usable if it is unavailable.
    }
  }

  Future<void> _handle(List<SharedMediaFile> files) async {
    int notes = 0;
    int media = 0;
    for (final SharedMediaFile shared in files) {
      if (shared.type == SharedMediaType.text || shared.type == SharedMediaType.url) {
        await _createNote(shared.path);
        notes++;
        continue;
      }
      final File file = File(shared.path);
      if (!await file.exists()) {
        continue;
      }
      await _ref.read(mediaRepositoryProvider).importFile(file, kind: kindForShared(shared));
      media++;
    }
    await ReceiveSharingIntent.instance.reset();
    if (notes == 0 && media == 0) {
      return;
    }
    await _ref.read(notificationsDaoProvider).add(
          type: AppNotificationType.system,
          title: 'Shared with NoteLink',
          body: notes > 0
              ? 'A note was created from shared text.'
              : '$media item${media == 1 ? '' : 's'} added to the Smart Inbox.',
        );
    _ref.read(currentSectionProvider.notifier).state =
        media > 0 ? AppSection.inbox : AppSection.notes;
  }

  Future<void> _createNote(String text) async {
    final String content = text.trim();
    if (content.isEmpty) {
      return;
    }
    final DateTime now = DateTime.now();
    await _ref.read(noteRepositoryProvider).save(
          Note(
            id: const Uuid().v4(),
            title: sharedTitle(content),
            content: content,
            createdAt: now,
            updatedAt: now,
            deviceId: DeviceIdentity.id,
            syncStatus: SyncStatus.pending,
          ),
        );
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}

/// Maps a shared file to a NoteLink media kind.
MediaKind kindForShared(SharedMediaFile file) {
  final String mime = file.mimeType ?? '';
  if (file.type == SharedMediaType.image || mime.startsWith('image/')) {
    return MediaKind.image;
  }
  if (file.type == SharedMediaType.video || mime.startsWith('video/')) {
    return MediaKind.file;
  }
  if (mime.startsWith('audio/')) {
    return MediaKind.audio;
  }
  return MediaKind.file;
}

/// First line of shared text, trimmed for use as a note title.
String sharedTitle(String text) {
  final String firstLine = text.trim().split('\n').first.trim();
  if (firstLine.isEmpty) {
    return 'Shared note';
  }
  return firstLine.length > 60 ? '${firstLine.substring(0, 60)}…' : firstLine;
}

/// Android share-sheet receiver, started once from the app shell.
final Provider<ShareIntentService> shareIntentServiceProvider =
    Provider<ShareIntentService>((ref) {
  final ShareIntentService service = ShareIntentService(ref);
  ref.onDispose(service.dispose);
  return service;
});
