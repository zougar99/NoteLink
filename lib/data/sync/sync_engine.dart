import 'dart:async';

import '../../domain/entities/note.dart';
import '../../domain/entities/sync_op.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/repositories/note_repository.dart';
import 'local_sync_client.dart';
import 'local_sync_server.dart';

/// Outcome of applying a synchronization operation.
class SyncApplyResult {
  const SyncApplyResult({required this.applied, required this.note});

  final bool applied;
  final Note note;
}

/// Resolves synchronization conflicts with last-writer-wins semantics:
/// only strictly newer modification timestamps overwrite older content.
class SyncConflictResolver {
  static SyncApplyResult resolve(Note? local, SyncOp incoming) {
    if (incoming.type == SyncOpType.remove) {
      if (local == null || local.isDeleted) {
        return SyncApplyResult(applied: false, note: local ?? _emptyNote(incoming));
      }
      // A stale delete must never overwrite a newer local edit.
      if (incoming.updatedAt.isBefore(local.updatedAt)) {
        return SyncApplyResult(applied: false, note: local);
      }
      return SyncApplyResult(
        applied: true,
        note: local.copyWith(
          isDeleted: true,
          updatedAt: incoming.updatedAt,
          syncStatus: SyncStatus.synced,
        ),
      );
    }
    final Note resolved = local == null
        ? Note(
            id: incoming.id,
            title: incoming.title,
            content: incoming.content,
            createdAt: incoming.createdAt,
            updatedAt: incoming.updatedAt,
            deviceId: incoming.deviceId,
            syncStatus: SyncStatus.synced,
            isPinned: incoming.isPinned,
            isFavorite: incoming.isFavorite,
            isArchived: incoming.isArchived,
            color: incoming.color,
            categoryId: incoming.categoryId,
            reminderAt: incoming.reminderAt,
            reminderNotified: incoming.reminderNotified,
          )
        : (incoming.updatedAt.isAfter(local.updatedAt)
            ? local.copyWith(
                title: incoming.title,
                content: incoming.content,
                createdAt: incoming.createdAt,
                updatedAt: incoming.updatedAt,
                deviceId: incoming.deviceId,
                isDeleted: false,
                syncStatus: SyncStatus.synced,
                isPinned: incoming.isPinned,
                isFavorite: incoming.isFavorite,
                isArchived: incoming.isArchived,
                color: incoming.color,
                clearColor: incoming.color == null,
                categoryId: incoming.categoryId,
                clearCategory: incoming.categoryId == null,
                reminderAt: incoming.reminderAt,
                clearReminder: incoming.reminderAt == null,
                reminderNotified: incoming.reminderNotified,
              )
            : local);
    return SyncApplyResult(applied: true, note: resolved);
  }

  static Note _emptyNote(SyncOp op) {
    return Note(
      id: op.id,
      title: op.title,
      content: op.content,
      createdAt: op.createdAt,
      updatedAt: op.updatedAt,
      deviceId: op.deviceId,
      syncStatus: SyncStatus.synced,
    );
  }
}

/// Synchronizes notes between a local device and its paired peer.
///
/// The Windows device runs the host engine (local WebSocket/REST server).
/// The Android device runs the client engine (WebSocket with REST fallback).
class LocalSyncEngine {
  LocalSyncEngine({
    required this.noteRepository,
    required this.isHost,
    LocalSyncClient? client,
    LocalSyncServer? server,
  })  : _client = client,
        _server = server,
        assert(isHost || client != null, 'Client engine requires a client'),
        assert(!isHost || server != null, 'Host engine requires a server');

  final NoteRepository noteRepository;
  final bool isHost;

  final LocalSyncClient? _client;
  final LocalSyncServer? _server;
  StreamSubscription<SyncOp>? _inboundSub;

  bool _connected = false;

  bool get connected => _connected;

  /// Host: starts the authenticated local network server.
  Future<void> start() async {
    if (isHost) {
      await _server!.start();
      _connected = true;
      return;
    }
    // Client-only: nothing to start until connect().
  }

  /// Client: connects to a host discovered on the local network, then applies
  /// inbound operations and flushes pending local writes.
  Future<void> connect({required String host, required int port, required String token}) async {
    final LocalSyncClient activeClient = _client!;
    await activeClient.connect(host: host, port: port, token: token);
    _connected = activeClient.isConnected;
    await _inboundSub?.cancel();
    _inboundSub = activeClient.inboundOps.listen((SyncOp op) {
      // ignore: unawaited_futures
      handleIncomingOp(op, sourceDeviceId: op.deviceId);
    });
    if (_connected) {
      // ignore: unawaited_futures
      pushPending();
    }
  }

  Future<void> disconnect() async {
    await _inboundSub?.cancel();
    _inboundSub = null;
    await _client?.disconnect();
    _connected = false;
  }

  Future<void> stop() async {
    await _inboundSub?.cancel();
    _inboundSub = null;
    if (isHost) {
      await _server?.stop();
    } else {
      await _client?.disconnect();
    }
    _connected = false;
  }

  /// Handles an incoming operation with conflict resolution. The Windows host
  /// already applies + rebroadcasts server-side; clients apply rebroadcasts.
  Future<void> handleIncomingOp(SyncOp op, {required String sourceDeviceId}) async {
    final SyncApplyResult result = SyncConflictResolver.resolve(
      await noteRepository.getNote(op.id),
      op,
    );
    if (result.applied) {
      await noteRepository.save(result.note);
    }
  }

  /// Client: pushes pending local operations to the host; requeues on failure.
  Future<void> pushPending() async {
    if (isHost) {
      return;
    }
    final LocalSyncClient? activeClient = _client;
    if (activeClient == null || !activeClient.isConnected) {
      return;
    }
    final List<Note> pending = await noteRepository.getPendingNotes();
    for (final Note note in pending) {
      final SyncOp op = SyncOp(
        id: note.id,
        type: note.isDeleted ? SyncOpType.remove : SyncOpType.upsert,
        title: note.title,
        content: note.content,
        createdAt: note.createdAt,
        updatedAt: note.updatedAt,
        deviceId: note.deviceId,
      );
      try {
        await activeClient.sendOp(op);
        await noteRepository.markSynced(note.id);
      } catch (_) {
        await noteRepository.markSyncFailed(note.id);
      }
    }
  }

  Future<List<SyncOp>> fetchRemoteOps() async {
    final LocalSyncClient? activeClient = _client;
    if (activeClient == null) {
      throw StateError('Client engine requires a local sync client');
    }
    return activeClient.fetchRemoteOps();
  }
}

