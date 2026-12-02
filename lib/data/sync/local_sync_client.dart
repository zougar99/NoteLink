import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/constants.dart';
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

  String get _restUri =>
      'http://${_host ?? '127.0.0.1'}:$_port${AppConstants.restBasePath}';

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
    );
  }

  Future<void> dispose() async {
    await disconnect();
    await _opsController.close();
    _http.close();
  }
}
