import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../core/constants.dart';
import '../../core/logger.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_op.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/repositories/note_repository.dart';

/// Lists the media items this host can share.
typedef MediaLister = Future<List<Map<String, dynamic>>> Function();

/// Resolves the stored file for one media id, or null when unknown.
typedef MediaFileResolver = Future<File?> Function(String id);

/// Receives uploaded media metadata and bytes from a client.
typedef MediaReceiver = Future<void> Function(Map<String, dynamic> metadata, List<int> bytes);

/// Receives a finished chunked upload as a temporary file.
typedef MediaFileReceiver = Future<void> Function(Map<String, dynamic> metadata, File file);

/// Applies tag names that arrived with a note operation.
typedef TagsReceiver = Future<void> Function(String noteId, List<String> tags);

/// Applies linked-note ids that arrived with a note operation.
typedef LinksReceiver = Future<void> Function(String noteId, List<String> linkedNoteIds);

/// Lists the custom note templates this host can share.
typedef TemplatesLister = Future<List<Map<String, dynamic>>> Function();

/// Receives custom note templates from a client.
typedef TemplatesReceiver = Future<void> Function(List<Map<String, dynamic>> templates);

/// In-flight chunked upload.
class _UploadSession {
  _UploadSession({
    required this.id,
    required this.metadata,
    required this.file,
    required this.totalBytes,
  });

  final String id;
  final Map<String, dynamic> metadata;
  final File file;
  final int totalBytes;
  int received = 0;
  DateTime lastTouched = DateTime.now();
}

/// Windows host for the local Wi-Fi synchronization layer.
///
/// Exposes:
/// - A WebSocket endpoint (`/ws?token=<pairingToken>`) for real-time sync.
/// - A small REST fallback (`POST /api/notes`, `GET /api/notes`) for polling.
/// - Media transfer (`GET /api/media`, `GET /api/media/<id>`, `POST /api/media`)
///   when the optional media callbacks are provided.
///
/// All endpoints require a valid pairing token. Communication is plain TCP on
/// the local network only (LAN IP), no external server, no internet required.
class LocalSyncServer {
  LocalSyncServer({
    required this.noteRepository,
    required this.isAuthorized,
    required this.onOpReceived,
    this.onListMedia,
    this.onMediaFile,
    this.onMediaUpload,
    this.onMediaFileComplete,
    this.onTagsReceived,
    this.onLinksReceived,
    this.onListTemplates,
    this.onTemplatesReceived,
    this.maxUploadBytes = AppConstants.maxUploadBytes,
    this.maxAuthFailures = AppConstants.maxAuthFailures,
    this.authFailureWindow = AppConstants.authFailureWindow,
  });

  final NoteRepository noteRepository;
  final Future<bool> Function(String token) isAuthorized;
  final void Function(SyncOp op, String sourceDeviceId) onOpReceived;
  final MediaLister? onListMedia;
  final MediaFileResolver? onMediaFile;
  final MediaReceiver? onMediaUpload;
  final MediaFileReceiver? onMediaFileComplete;
  final TagsReceiver? onTagsReceived;
  final LinksReceiver? onLinksReceived;
  final TemplatesLister? onListTemplates;
  final TemplatesReceiver? onTemplatesReceived;

  /// Rejects uploads larger than this with HTTP 413.
  final int maxUploadBytes;

  /// Failed authentications allowed inside [authFailureWindow] before 429.
  final int maxAuthFailures;
  final Duration authFailureWindow;

  int _authFailures = 0;
  DateTime? _authFailureWindowStart;
  final Map<String, _UploadSession> _sessions = <String, _UploadSession>{};

  static const String mediaBasePath = '/api/media';
  static const String mediaSessionPath = '/api/media/session';
  static const String templatesPath = '/api/templates';

  HttpServer? _server;
  bool _running = false;
  final Set<WebSocket> _sockets = <WebSocket>{};

  bool get isRunning => _running;

  /// Number of currently connected devices.
  int get connectedClients => _sockets.length;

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
        if (path == templatesPath) {
          await _handleTemplates(request);
          return;
        }
        if (path.startsWith(mediaBasePath)) {
          await _handleMedia(request);
          return;
        }
        if (path == AppConstants.restBasePath) {
          if (!await _authorize(request)) {
            return;
          }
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
    for (final _UploadSession session in _sessions.values) {
      if (await session.file.exists()) {
        await session.file.delete();
      }
    }
    _sessions.clear();
    await _server?.close(force: true);
    _server = null;
  }

  Future<bool> _isAuthorizedToken(String token) async => isAuthorized(token);

  Future<void> _handleTemplates(HttpRequest request) async {
    if (onListTemplates == null || onTemplatesReceived == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    if (!await _authorize(request)) {
      return;
    }
    if (request.method == 'GET') {
      final List<Map<String, dynamic>> templates = await onListTemplates!();
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(templates));
      await request.response.close();
      return;
    }
    if (request.method == 'POST') {
      final String body = await utf8.decoder.bind(request).join();
      if (body.length > 2 * 1024 * 1024) {
        request.response.statusCode = HttpStatus.requestEntityTooLarge;
        await request.response.close();
        return;
      }
      final Object? decoded = jsonDecode(body);
      if (decoded is! List) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }
      final List<Map<String, dynamic>> templates =
          decoded.whereType<Map<String, dynamic>>().toList(growable: false);
      await onTemplatesReceived!(templates);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(<String, dynamic>{'received': templates.length}));
      await request.response.close();
      return;
    }
    request.response.statusCode = HttpStatus.methodNotAllowed;
    await request.response.close();
  }

  Future<void> _handleMedia(HttpRequest request) async {
    final bool mediaEnabled = onListMedia != null &&
        onMediaFile != null &&
        (onMediaUpload != null || onMediaFileComplete != null);
    if (!mediaEnabled) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    if (!await _authorize(request)) {
      return;
    }
    final String path = request.uri.path;
    if (path == mediaSessionPath) {
      if (request.method == 'POST') {
        await _handleSessionStart(request);
      } else {
        request.response.statusCode = HttpStatus.methodNotAllowed;
        await request.response.close();
      }
      return;
    }
    if (path.startsWith('$mediaSessionPath/')) {
      await _handleSessionRequest(
        request,
        path.substring(mediaSessionPath.length + 1),
      );
      return;
    }
    if (path == mediaBasePath) {
      if (request.method == 'GET') {
        final List<Map<String, dynamic>> items = await onListMedia!();
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(items));
        await request.response.close();
        return;
      }
      if (request.method == 'POST') {
        await _handleMediaUpload(request);
        return;
      }
      request.response.statusCode = HttpStatus.methodNotAllowed;
      await request.response.close();
      return;
    }
    if (request.method != 'GET') {
      request.response.statusCode = HttpStatus.methodNotAllowed;
      await request.response.close();
      return;
    }
    final String id = Uri.decodeComponent(path.substring(mediaBasePath.length + 1));
    final File? file = await onMediaFile!(id);
    if (file == null || !await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    final int total = await file.length();
    final String? rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    int start = 0;
    int end = total - 1;
    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final List<String> spec = rangeHeader.substring(6).split('-');
      start = int.tryParse(spec.first) ?? 0;
      if (spec.length > 1 && spec[1].isNotEmpty) {
        end = int.tryParse(spec[1]) ?? end;
      }
      if (start >= total || start < 0 || end < start) {
        request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$total');
        await request.response.close();
        return;
      }
      end = end.clamp(start, total - 1);
      request.response.statusCode = HttpStatus.partialContent;
      request.response.headers
          .set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$total');
    } else {
      request.response.statusCode = HttpStatus.ok;
    }
    request.response.headers.contentType = ContentType.binary;
    request.response.contentLength = end - start + 1;
    await request.response.addStream(file.openRead(start, end + 1));
    await request.response.close();
  }

  Future<void> _handleSessionStart(HttpRequest request) async {
    if (onMediaFileComplete == null && onMediaUpload == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    final Map<String, String> query = request.uri.queryParameters;
    final String sha = query['sha256'] ?? '';
    final String fileName = query['fileName'] ?? '';
    final int total = int.tryParse(query['totalBytes'] ?? '') ?? -1;
    if (sha.isEmpty || fileName.isEmpty || total <= 0 || total > maxUploadBytes) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }
    // Resume an existing session for the same content when possible.
    _UploadSession? session;
    for (final _UploadSession candidate in _sessions.values) {
      if (candidate.metadata['sha256'] == sha &&
          await candidate.file.exists() &&
          candidate.totalBytes == total) {
        session = candidate;
        break;
      }
    }
    if (session == null) {
      final String id =
          '${sha.substring(0, sha.length >= 8 ? 8 : sha.length)}-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
      final File file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}notelink_up_$id.part',
      );
      await file.writeAsBytes(<int>[], flush: true);
      session = _UploadSession(
        id: id,
        metadata: <String, dynamic>{
          'id': query['id'] ?? '',
          'sha256': sha,
          'fileName': fileName,
          'mimeType': query['mimeType'] ?? 'application/octet-stream',
          'kind': query['kind'] ?? 'file',
          'noteId': query['noteId'],
          'durationMs': int.tryParse(query['durationMs'] ?? ''),
          'width': int.tryParse(query['width'] ?? ''),
          'height': int.tryParse(query['height'] ?? ''),
          'createdAt': int.tryParse(query['createdAt'] ?? ''),
        },
        file: file,
        totalBytes: total,
      );
      _sessions[session.id] = session;
    }
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode(<String, dynamic>{'id': session.id, 'offset': session.received}),
    );
    await request.response.close();
  }

  Future<void> _handleSessionRequest(HttpRequest request, String remainder) async {
    final List<String> parts = remainder.split('/');
    final String id = parts.first;
    final _UploadSession? session = _sessions[id];
    if (session == null) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    if (parts.length > 1 && parts[1] == 'finish') {
      if (request.method != 'POST') {
        request.response.statusCode = HttpStatus.methodNotAllowed;
        await request.response.close();
        return;
      }
      await _finishSession(request, session);
      return;
    }
    if (request.method == 'DELETE') {
      _sessions.remove(id);
      if (await session.file.exists()) {
        await session.file.delete();
      }
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
      return;
    }
    if (request.method != 'PATCH') {
      request.response.statusCode = HttpStatus.methodNotAllowed;
      await request.response.close();
      return;
    }
    final int offset = int.tryParse(request.uri.queryParameters['offset'] ?? '') ?? -1;
    if (offset != session.received) {
      request.response.statusCode = HttpStatus.conflict;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(<String, dynamic>{'received': session.received}),
      );
      await request.response.close();
      return;
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    int count = 0;
    await for (final List<int> chunk in request) {
      count += chunk.length;
      if (session.received + count > session.totalBytes) {
        request.response.statusCode = HttpStatus.requestEntityTooLarge;
        await request.response.close();
        return;
      }
      builder.add(chunk);
    }
    await session.file.writeAsBytes(builder.takeBytes(), mode: FileMode.append, flush: true);
    session.received += count;
    session.lastTouched = DateTime.now();
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(<String, dynamic>{'received': session.received}));
    await request.response.close();
  }

  Future<void> _finishSession(HttpRequest request, _UploadSession session) async {
    try {
      if (session.received != session.totalBytes) {
        request.response.statusCode = HttpStatus.badRequest;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode(<String, dynamic>{
            'error': 'incomplete',
            'received': session.received,
          }),
        );
        await request.response.close();
        return;
      }
      if (onMediaFileComplete != null) {
        await onMediaFileComplete!(session.metadata, session.file);
      } else {
        await onMediaUpload!(session.metadata, await session.file.readAsBytes());
      }
      _sessions.remove(session.id);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(<String, dynamic>{'stored': true, 'sha256': session.metadata['sha256']}),
      );
      await request.response.close();
    } finally {
      if (await session.file.exists()) {
        await session.file.delete();
      }
    }
  }

  Future<void> _handleMediaUpload(HttpRequest request) async {
    if (onMediaUpload == null) {
      request.response.statusCode = HttpStatus.notImplemented;
      await request.response.close();
      return;
    }
    final Map<String, String> query = request.uri.queryParameters;
    final String sha = query['sha256'] ?? '';
    final String fileName = query['fileName'] ?? '';
    if (sha.isEmpty || fileName.isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }
    if (request.contentLength > maxUploadBytes) {
      request.response.statusCode = HttpStatus.requestEntityTooLarge;
      await request.response.close();
      return;
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    int received = 0;
    await for (final List<int> chunk in request) {
      received += chunk.length;
      if (received > maxUploadBytes) {
        request.response.statusCode = HttpStatus.requestEntityTooLarge;
        await request.response.close();
        return;
      }
      builder.add(chunk);
    }
    final Map<String, dynamic> metadata = <String, dynamic>{
      'id': query['id'] ?? '',
      'sha256': sha,
      'fileName': fileName,
      'mimeType': query['mimeType'] ?? 'application/octet-stream',
      'kind': query['kind'] ?? 'file',
      'noteId': query['noteId'],
      'durationMs': int.tryParse(query['durationMs'] ?? ''),
      'width': int.tryParse(query['width'] ?? ''),
      'height': int.tryParse(query['height'] ?? ''),
      'createdAt': int.tryParse(query['createdAt'] ?? ''),
    };
    await onMediaUpload!(metadata, builder.takeBytes());
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(<String, dynamic>{'stored': true, 'sha256': sha}));
    await request.response.close();
  }

  /// Accepts either `Authorization: Bearer <token>` or `?token=<token>`.
  ///
  /// Rejects with 401 on a bad token and 429 after too many failures inside the
  /// configured window. Returns true only when the caller may continue.
  Future<bool> _authorize(HttpRequest request) async {
    if (_authLocked) {
      request.response.statusCode = HttpStatus.tooManyRequests;
      request.response.headers.set(HttpHeaders.retryAfterHeader, '30');
      await request.response.close();
      return false;
    }
    String? token;
    final String? header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header != null && header.toLowerCase().startsWith('bearer ')) {
      token = header.substring(7).trim();
    }
    token ??= request.uri.queryParameters['token'];
    final bool authorized = token != null && token.isNotEmpty && await _isAuthorizedToken(token);
    if (!authorized) {
      _recordAuthFailure();
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return false;
    }
    _resetAuthFailures();
    return true;
  }

  bool get _authLocked {
    if (_authFailures < maxAuthFailures) {
      return false;
    }
    final DateTime? start = _authFailureWindowStart;
    if (start == null || DateTime.now().difference(start) > authFailureWindow) {
      _authFailures = 0;
      _authFailureWindowStart = null;
      return false;
    }
    return true;
  }

  void _recordAuthFailure() {
    _authFailureWindowStart ??= DateTime.now();
    _authFailures++;
  }

  void _resetAuthFailures() {
    _authFailures = 0;
    _authFailureWindowStart = null;
  }

  Future<void> _handleWebSocket(HttpRequest request) async {
    if (!await _authorize(request)) {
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
          if (message.length > AppConstants.maxWebSocketMessageCharacters) {
            AppLogger.error('Rejected oversized WebSocket frame');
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
    final String id = (map['id'] as String?) ?? '';
    final String title = (map['title'] as String?) ?? '';
    final String content = (map['content'] as String?) ?? '';
    if (id.isEmpty || id.length > 64) {
      throw const FormatException('Invalid note id');
    }
    if (title.length > 500 || content.length > AppConstants.maxNoteCharacters) {
      throw const FormatException('Note payload too large');
    }
    return SyncOp(
      id: id,
      type: map['type'] == 'remove' ? SyncOpType.remove : SyncOpType.upsert,
      title: title,
      content: content,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      ),
      deviceId: (map['device_id'] as String?) ?? '',
      isPinned: _asBool(map['is_pinned']),
      isFavorite: _asBool(map['is_favorite']),
      isArchived: _asBool(map['is_archived']),
      color: (map['color'] as num?)?.toInt(),
      categoryId: map['category_id'] as String?,
      reminderAt: (map['reminder_at'] as num?) == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch((map['reminder_at'] as num).toInt()),
      reminderNotified: _asBool(map['reminder_notified']),
      tags: _tagsFrom(map['tags']),
      tagsProvided: map.containsKey('tags'),
      linkedNoteIds: _idsFrom(map['linked_note_ids']),
      linksProvided: map.containsKey('linked_note_ids'),
    );
  }

  static List<String> _idsFrom(Object? value) {
    if (value is! List<Object?>) {
      return const <String>[];
    }
    final List<String> ids = <String>[];
    for (final Object? item in value) {
      if (item is String) {
        final String id = item.trim();
        if (id.isNotEmpty && id.length <= 64 && ids.length < 100) {
          ids.add(id);
        }
      }
    }
    return ids;
  }

  static List<String> _tagsFrom(Object? value) {
    if (value is! List<Object?>) {
      return const <String>[];
    }
    final List<String> tags = <String>[];
    for (final Object? item in value) {
      if (item is String) {
        final String name = item.trim();
        if (name.isNotEmpty && name.length <= 50 && tags.length < 30) {
          tags.add(name);
        }
      }
    }
    return tags;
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
        'is_pinned': note.isPinned,
        'is_favorite': note.isFavorite,
        'is_archived': note.isArchived,
        'color': note.color,
        'category_id': note.categoryId,
        'reminder_at': note.reminderAt?.millisecondsSinceEpoch,
        'reminder_notified': note.reminderNotified,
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
          isPinned: op.isPinned,
          isFavorite: op.isFavorite,
          isArchived: op.isArchived,
          color: op.color,
          categoryId: op.categoryId,
          reminderAt: op.reminderAt,
          reminderNotified: op.reminderNotified,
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
    if (applied && op.tagsProvided && onTagsReceived != null) {
      await onTagsReceived!(op.id, op.tags);
    }
    if (applied && op.linksProvided && onLinksReceived != null) {
      await onLinksReceived!(op.id, op.linkedNoteIds);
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
