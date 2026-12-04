import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/constants.dart';
import '../../domain/entities/note_template.dart';
import '../../domain/entities/sync_op.dart';
import '../../domain/repositories/note_repository.dart';

/// Client used by the Android device to talk to the local Windows host.
///
/// Primary transport is a WebSocket (`/ws?token=<token>`). If the WebSocket
/// cannot be established, the client transparently falls back to the REST API
/// (`POST /api/notes`, `GET /api/notes`) for pending operations and periodic
/// pulls. Auto-reconnect is provided by callers re-invoking [connect].
class LocalSyncClient {
  LocalSyncClient({
    required this.noteRepository,
    required this.onOpReceived,
  });

  final NoteRepository noteRepository;
  final void Function(SyncOp op, String sourceDeviceId) onOpReceived;

  final StreamController<SyncOp> _opsController = StreamController<SyncOp>.broadcast();
  bool _connected = false;
  String? _host;
  int _port = AppConstants.syncPort;
  String? _token;
  WebSocket? _socket;
  final http.Client _http = http.Client();

  bool get isConnected => _connected;

  Stream<SyncOp> get inboundOps => _opsController.stream;

  String get _origin => 'http://${_host ?? '127.0.0.1'}:$_port';

  String get _restUri => '$_origin${AppConstants.restBasePath}';

  Future<void> connect({required String host, required int port, required String token}) async {
    await disconnect();
    _host = host;
    _port = port;
    _token = token;
    _connected = false;
    try {
      final WebSocket socket = await WebSocket.connect(
        'ws://$host:$port${AppConstants.wsPath}?token=$token',
      );
      _socket = socket;
      _connected = true;
      socket.listen(
        (dynamic message) {
          if (message is! String) {
            return;
          }
          try {
            final Map<String, dynamic> map = jsonDecode(message) as Map<String, dynamic>;
            final SyncOp op = _opFromMap(map);
            _opsController.add(op);
          } catch (_) {
            // ignore malformed frames
          }
        },
        onDone: () {
          _connected = false;
        },
        onError: (Object error) {
          _connected = false;
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Fall back to REST polling mode.
      _connected = false;
    }
  }

  Future<void> disconnect() async {
    try {
      await _socket?.close();
    } catch (_) {
      // ignore
    }
    _socket = null;
    _connected = false;
  }

  /// Sends a note operation over the connected transport.
  Future<void> sendOp(SyncOp op) async {
    if (_connected && _socket != null) {
      _socket!.add(jsonEncode(op.toMap()));
      return;
    }
    // REST fallback.
    final http.Response response = await _http.post(
      Uri.parse(_restUri),
      headers: <String, String>{
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer ${_token ?? ''}',
      },
      body: jsonEncode(op.toMap()),
    );
    if (response.statusCode != 200 && response.statusCode != 202) {
      throw Exception('Sync REST send failed: ${response.statusCode}');
    }
  }

  Future<List<SyncOp>> fetchRemoteOps() async {
    final http.Response response = await _http.get(
      Uri.parse(_restUri),
      headers: <String, String>{
        if (_token != null) 'Authorization': 'Bearer ${_token ?? ''}',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Sync REST fetch failed: ${response.statusCode}');
    }
    final List<dynamic> body = jsonDecode(response.body) as List<dynamic>;
    return body
        .whereType<Map<String, dynamic>>()
        .map(_opFromMap)
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Media transfer
  // ---------------------------------------------------------------------------

  /// Lists the media available on the host.
  Future<List<Map<String, dynamic>>> fetchMediaManifest() async {
    final http.Response response = await _http.get(
      Uri.parse('$_origin/api/media'),
      headers: <String, String>{
        if (_token != null) 'Authorization': 'Bearer ${_token ?? ''}',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Media manifest failed: ${response.statusCode}');
    }
    final List<dynamic> body = jsonDecode(response.body) as List<dynamic>;
    return body.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  /// Streams one media file from the host into [destination].
  ///
  /// Supports resuming: when [destination] already holds partial bytes the
  /// request asks for the remaining range (the host answers 206), so an
  /// interrupted transfer continues instead of starting over.
  Future<void> downloadMedia(
    String id,
    File destination, {
    void Function(int received, int total)? onProgress,
  }) async {
    final int existing = await destination.exists() ? await destination.length() : 0;
    final HttpClient httpClient = HttpClient();
    try {
      final HttpClientRequest request = await httpClient.getUrl(
        Uri.parse('$_origin/api/media/${Uri.encodeComponent(id)}'),
      );
      if (_token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${_token ?? ''}');
      }
      if (existing > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existing-');
      }
      final HttpClientResponse response = await request.close();
      if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
        await response.drain<void>();
        return;
      }
      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.drain<void>();
        throw Exception('Media download failed: ${response.statusCode}');
      }
      final bool append = response.statusCode == 206;
      final int contentLength = response.contentLength;
      final int total = append
          ? existing + (contentLength > 0 ? contentLength : 0)
          : (contentLength > 0 ? contentLength : 0);
      int received = append ? existing : 0;
      final IOSink sink = destination.openWrite(mode: append ? FileMode.append : FileMode.write);
      onProgress?.call(received, total);
      await for (final List<int> chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
      await sink.close();
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Uploads [file] with metadata to the host.
  Future<void> uploadMedia(
    File file,
    Map<String, String> metadata, {
    void Function(int sent, int total)? onProgress,
  }) async {
    final String query = Uri(queryParameters: metadata).query;
    final int total = await file.length();
    final HttpClient httpClient = HttpClient();
    int sent = 0;
    try {
      final HttpClientRequest request = await httpClient.postUrl(
        Uri.parse('$_origin/api/media?$query'),
      );
      if (_token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${_token ?? ''}');
      }
      request.headers.contentType = ContentType.binary;
      request.contentLength = total;
      final Stream<List<int>> progressStream = file.openRead().transform(
        StreamTransformer<List<int>, List<int>>.fromHandlers(
          handleData: (List<int> chunk, EventSink<List<int>> sink) {
            sent += chunk.length;
            onProgress?.call(sent, total);
            sink.add(chunk);
          },
        ),
      );
      await request.addStream(progressStream);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw Exception('Media upload failed: ${response.statusCode}');
      }
      await response.drain<void>();
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Uploads [file] in resumable chunks (256 KB by default).
  ///
  /// Starting a session with the same content hash resumes from the offset the
  /// host already stored, so an interrupted upload continues instead of
  /// restarting.
  Future<void> uploadMediaChunked(
    File file,
    Map<String, String> metadata, {
    void Function(int sent, int total)? onProgress,
    int chunkSize = 256 * 1024,
  }) async {
    final int total = await file.length();
    final HttpClient httpClient = HttpClient();
    try {
      final Map<String, String> startQuery = <String, String>{
        ...metadata,
        'totalBytes': '$total',
      };
      final Uri startUri = Uri.parse(
        '$_origin/api/media/session?${Uri(queryParameters: startQuery).query}',
      );
      final HttpClientRequest startRequest = await httpClient.postUrl(startUri);
      _authorize(startRequest);
      final HttpClientResponse startResponse = await startRequest.close();
      final String startBody = await utf8.decoder.bind(startResponse).join();
      if (startResponse.statusCode != 200) {
        throw Exception('Upload session failed: ${startResponse.statusCode} $startBody');
      }
      final Map<String, dynamic> start = jsonDecode(startBody) as Map<String, dynamic>;
      final String sessionId = start['id'] as String;
      int offset = (start['offset'] as num?)?.toInt() ?? 0;
      onProgress?.call(offset, total);

      final RandomAccessFile handle = await file.open();
      try {
        if (offset > 0) {
          await handle.setPosition(offset);
        }
        while (offset < total) {
          final int remaining = total - offset;
          final List<int> chunk = await handle.read(remaining < chunkSize ? remaining : chunkSize);
          if (chunk.isEmpty) {
            break;
          }
          final Uri chunkUri = Uri.parse(
            '$_origin/api/media/session/${Uri.encodeComponent(sessionId)}?offset=$offset',
          );
          final HttpClientRequest request = await httpClient.patchUrl(chunkUri);
          _authorize(request);
          request.headers.contentType = ContentType.binary;
          request.contentLength = chunk.length;
          request.add(chunk);
          final HttpClientResponse response = await request.close();
          final String body = await utf8.decoder.bind(response).join();
          if (response.statusCode != 200) {
            throw Exception('Chunk upload failed: ${response.statusCode} $body');
          }
          final Map<String, dynamic> json = jsonDecode(body) as Map<String, dynamic>;
          offset = (json['received'] as num).toInt();
          onProgress?.call(offset, total);
        }
      } finally {
        await handle.close();
      }

      final Uri finishUri = Uri.parse(
        '$_origin/api/media/session/${Uri.encodeComponent(sessionId)}/finish',
      );
      final HttpClientRequest finishRequest = await httpClient.postUrl(finishUri);
      _authorize(finishRequest);
      final HttpClientResponse finishResponse = await finishRequest.close();
      await finishResponse.drain<void>();
      if (finishResponse.statusCode != 200) {
        throw Exception('Finish upload failed: ${finishResponse.statusCode}');
      }
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Lists the host's custom note templates.
  Future<List<NoteTemplate>> fetchTemplates() async {
    final http.Response response = await _http.get(
      Uri.parse('$_origin/api/templates'),
      headers: <String, String>{
        if (_token != null) 'Authorization': 'Bearer ${_token ?? ''}',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Template fetch failed: ${response.statusCode}');
    }
    final List<dynamic> body = jsonDecode(response.body) as List<dynamic>;
    return body
        .whereType<Map<String, dynamic>>()
        .map(templateFromMap)
        .toList(growable: false);
  }

  /// Sends local templates to the host (merged by name/id on the other side).
  Future<void> pushTemplates(List<NoteTemplate> templates) async {
    if (templates.isEmpty) {
      return;
    }
    final http.Response response = await _http.post(
      Uri.parse('$_origin/api/templates'),
      headers: <String, String>{
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer ${_token ?? ''}',
      },
      body: jsonEncode(templates.map(templateToMap).toList(growable: false)),
    );
    if (response.statusCode != 200) {
      throw Exception('Template push failed: ${response.statusCode}');
    }
  }

  static NoteTemplate templateFromMap(Map<String, dynamic> map) {
    return NoteTemplate(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
    );
  }

  static Map<String, dynamic> templateToMap(NoteTemplate template) {
    return <String, dynamic>{
      'id': template.id,
      'name': template.name,
      'title': template.title,
      'content': template.content,
    };
  }

  void _authorize(HttpClientRequest request) {
    if (_token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${_token ?? ''}');
    }
  }

  SyncOp _opFromMap(Map<String, dynamic> map) {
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

  Future<void> dispose() async {
    await disconnect();
    await _opsController.close();
    _http.close();
  }
}
