import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/constants.dart';
import '../../core/logger.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_op.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/repositories/note_repository.dart';

/// Windows host for the local Wi-Fi synchronization layer.
///
/// Exposes:
/// - A WebSocket endpoint (`/ws?token=<pairingToken>`) for real-time sync.
/// - A small REST fallback (`POST /api/notes`, `GET /api/notes`) for polling.
///
/// All endpoints require a valid pairing token. Communication is plain TCP on
/// the local network only (LAN IP), no external server, no internet required.
class LocalSyncServer {
  LocalSyncServer({
    required this.noteRepository,
    required this.isAuthorized,
    required this.onOpReceived,
  });

  final NoteRepository noteRepository;
  final Future<bool> Function(String token) isAuthorized;
  final void Function(SyncOp op, String sourceDeviceId) onOpReceived;

  HttpServer? _server;
  bool _running = false;
  final Set<WebSocket> _sockets = <WebSocket>{};

  bool get isRunning => _running;

  Future<void> start({int port = AppConstants.syncPort}) async {
    if (_running) {
      return;
    }
    final HttpServer server = await HttpServer.bind(
      InternetAddress(AppConstants.syncBindAddress),
      port,
    );
    _server = server;
    _running = true;
    server.listen((HttpRequest request) async {
      try {
        final String path = request.uri.path;
        if (path == AppConstants.wsPath) {
          await _handleWebSocket(request);
          return;
        }
        if (path == AppConstants.restBasePath) {
          if (request.method == 'POST') {
            await _handleRestUpsert(request);
          } else if (request.method == 'GET') {
            await _handleRestList(request);
          } else {
            request.response.statusCode = HttpStatus.methodNotAllowed;
            await request.response.close();
          }
          return;
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      } catch (error) {
        AppLogger.error('Sync server error', error: error);
        try {
          request.response.statusCode = HttpStatus.internalServerError;
        } catch (_) {
          // response already closed
        }
        try {
          await request.response.close();
        } catch (_) {
          // ignore
        }
      }
    });
  }

  Future<void> stop() async {
    _running = false;
    await _server?.close(force: true);
    _server = null;
  }

  Future<bool> _isAuthorizedToken(String token) async => isAuthorized(token);

  Future<void> _handleWebSocket(HttpRequest request) async {
    final String? token = request.uri.queryParameters['token'];
    if (token == null) {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final bool authorized = await _isAuthorizedToken(token);
    if (!authorized) {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final WebSocket socket = await WebSocketTransformer.upgrade(request);
    _sockets.add(socket);
    socket.listen(
      (dynamic message) async {
        try {
          if (message is! String) {
            return;
          }
          final SyncOp op = _opFromJson(message);
          final bool applied = await applyOp(op, rebroadcast: true, source: socket);
          if (applied) {
            onOpReceived(op, op.deviceId);
          }
        } catch (error) {
          AppLogger.error('WebSocket op handling failed', error: error);
        }
      },
      onDone: () => _sockets.remove(socket),
      onError: (Object error) => _sockets.remove(socket),
    );
  }

  SyncOp _opFromJson(String message) {
    final Map<String, dynamic> map = jsonDecode(message) as Map<String, dynamic>;
    return SyncOp(
      id: (map['id'] as String?) ?? '',
      type: map['type'] == 'remove' ? SyncOpType.remove : SyncOpType.upsert,
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      ),
      deviceId: (map['device_id'] as String?) ?? '',
    );
  }

  Future<void> _handleRestUpsert(HttpRequest request) async {
    final String body = await utf8.decoder.bind(request).join();
    final SyncOp op = _opFromJson(body);
    final bool applied = await applyOp(op, rebroadcast: true);
    request.response.statusCode = applied ? HttpStatus.ok : HttpStatus.accepted;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(<String, dynamic>{'applied': applied, 'id': op.id}));
    await request.response.close();
  }

  Future<void> _handleRestList(HttpRequest request) async {
    final List<Note> notes = await noteRepository.watchAllNotes().first;
    final List<Map<String, dynamic>> ops = <Map<String, dynamic>>[];
    for (final Note note in notes) {
      ops.add(<String, dynamic>{
        'id': note.id,
        'type': note.isDeleted ? 'remove' : 'upsert',
        'title': note.title,
        'content': note.content,
        'created_at': note.createdAt.millisecondsSinceEpoch,
        'updated_at': note.updatedAt.millisecondsSinceEpoch,
        'device_id': note.deviceId,
      });
    }
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(ops));
    await request.response.close();
  }

  /// Applies a synchronization operation against the local database with
  /// last-writer-wins conflict resolution (newer modification timestamp wins).
  ///
  /// When [rebroadcast] is true and the op is applied, it is re-sent to every
  /// other connected WebSocket client (excluding [source]).
  Future<bool> applyOp(
    SyncOp op, {
    bool rebroadcast = false,
    WebSocket? source,
  }) async {
    final Note? existing = await noteRepository.getNote(op.id);
    bool applied = false;
    if (op.type == SyncOpType.upsert) {
      // Never let a stale op overwrite newer state, including a tombstone.
      if (existing != null && op.updatedAt.isBefore(existing.updatedAt)) {
        return false;
      }
      await noteRepository.save(
        Note(
          id: op.id,
          title: op.title,
          content: op.content,
          createdAt: op.createdAt,
          updatedAt: op.updatedAt,
          deviceId: op.deviceId,
          syncStatus: SyncStatus.synced,
          isDeleted: false,
        ),
      );
      applied = true;
    } else {
      if (existing == null || existing.isDeleted) {
        return false;
      }
      // A stale delete must not overwrite a newer local edit.
      if (op.updatedAt.isBefore(existing.updatedAt)) {
        return false;
      }
      // Tombstone carries the delete op's timestamp for last-writer-wins.
      await noteRepository.save(
        existing.copyWith(
          isDeleted: true,
          updatedAt: op.updatedAt,
          syncStatus: SyncStatus.synced,
        ),
      );
      applied = true;
    }
    if (applied && rebroadcast) {
      _broadcast(op, exclude: source);
    }
    return applied;
  }

  void _broadcast(SyncOp op, {WebSocket? exclude}) {
    final String encoded = jsonEncode(op.toMap());
    for (final WebSocket socket in _sockets.toList()) {
      if (socket == exclude) {
        continue;
      }
      try {
        socket.add(encoded);
      } catch (_) {
        _sockets.remove(socket);
      }
    }
  }

  /// Re-broadcasts a locally applied operation to all connected clients.
  void broadcast(SyncOp op) => _broadcast(op);
}
