import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../core/device.dart';
import '../data/dao/templates_dao.dart';
import '../data/sync/lan_discovery.dart';
import '../data/sync/local_sync_client.dart';
import '../data/sync/local_sync_server.dart';
import '../data/sync/sync_engine.dart';
import '../domain/entities/media.dart';
import '../domain/entities/note.dart';
import '../domain/entities/note_template.dart';
import '../domain/entities/notification.dart';
import '../domain/entities/organization.dart';
import '../domain/entities/sync_op.dart';
import '../domain/entities/sync_status.dart';
import '../domain/entities/transfer.dart';
import '../domain/repositories/note_repository.dart';
import '../providers/app_providers.dart';

/// Observable synchronization status for the Devices screen.
@immutable
class SyncState {
  const SyncState({
    this.hostRunning = false,
    this.clients = 0,
    this.connected = false,
    this.token = '',
    this.host = '',
    this.port = AppConstants.syncPort,
    this.addresses = const <String>[],
    this.error,
    this.lastEvent,
    this.busy = false,
    this.syncedNotes = 0,
    this.transfers = const <TransferEntry>[],
    this.discovered = const <DiscoveredDevice>[],
    this.scanning = false,
  });

  final bool hostRunning;
  final int clients;
  final bool connected;
  final String token;
  final String host;
  final int port;
  final List<String> addresses;
  final String? error;
  final String? lastEvent;
  final bool busy;
  final int syncedNotes;
  final List<TransferEntry> transfers;
  final List<DiscoveredDevice> discovered;
  final bool scanning;

  bool get isDesktop => Platform.isWindows;

  SyncState copyWith({
    bool? hostRunning,
    int? clients,
    bool? connected,
    String? token,
    String? host,
    int? port,
    List<String>? addresses,
    String? error,
    bool clearError = false,
    String? lastEvent,
    bool? busy,
    int? syncedNotes,
    List<TransferEntry>? transfers,
    List<DiscoveredDevice>? discovered,
    bool? scanning,
  }) {
    return SyncState(
      hostRunning: hostRunning ?? this.hostRunning,
      clients: clients ?? this.clients,
      connected: connected ?? this.connected,
      token: token ?? this.token,
      host: host ?? this.host,
      port: port ?? this.port,
      addresses: addresses ?? this.addresses,
      error: clearError ? null : (error ?? this.error),
      lastEvent: lastEvent ?? this.lastEvent,
      busy: busy ?? this.busy,
      syncedNotes: syncedNotes ?? this.syncedNotes,
      transfers: transfers ?? this.transfers,
      discovered: discovered ?? this.discovered,
      scanning: scanning ?? this.scanning,
    );
  }
}

/// Owns the local sync host (Windows) and client (Android/other devices).
///
/// - Host: starts the authenticated HTTP + WebSocket server on port 8080.
/// - Client: connects to a host with IP + pairing token, pulls the existing
///   notes, then keeps both sides in sync.
/// - Local edits are pushed automatically: pending notes are broadcast/sent and
///   marked synced once the peer acknowledged the operation.
class SyncController extends StateNotifier<SyncState> {
  SyncController(this._ref) : super(const SyncState()) {
    _bootstrap();
  }

  final Ref _ref;

  LocalSyncServer? _server;
  LocalSyncClient? _client;
  final LanDiscovery _hostDiscovery = LanDiscovery();
  final LanDiscovery _scanDiscovery = LanDiscovery();
  StreamSubscription<SyncOp>? _inbound;
  StreamSubscription<dynamic>? _localChanges;
  Timer? _pulse;
  bool _disposed = false;

  NoteRepository get _repo => _ref.read(noteRepositoryProvider);

  static bool get _isTestRunner =>
      Platform.resolvedExecutable.toLowerCase().contains('flutter_tester');

  void _bootstrap() {
    final prefs = _ref.read(sharedPreferencesProvider);
    String token = prefs.getString('sync.token') ?? '';
    if (token.isEmpty) {
      token = const Uuid().v4();
      unawaited(prefs.setString('sync.token', token));
    }
    state = state.copyWith(token: token);
    unawaited(_refreshAddresses());
    _watchLocalChanges();
    if (Platform.isWindows && !_isTestRunner) {
      unawaited(startHost());
    }
  }

  Future<void> _refreshAddresses() async {
    final List<String> addresses = <String>[];
    try {
      for (final NetworkInterface interface in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      )) {
        for (final InternetAddress address in interface.addresses) {
          addresses.add(address.address);
        }
      }
    } catch (_) {
      // Interfaces can be unavailable in restricted environments.
    }
    if (!_disposed) {
      state = state.copyWith(addresses: addresses);
    }
  }

  // ---------------------------------------------------------------------------
  // Host
  // ---------------------------------------------------------------------------

  Future<void> startHost() async {
    if (_disposed || (_server?.isRunning ?? false)) {
      return;
    }
    state = state.copyWith(busy: true, clearError: true);
    // Port 8080 is the default, but other software may already use it. Try a
    // small range and report the port that actually opened.
    const List<int> candidates = <int>[
      AppConstants.syncPort,
      AppConstants.syncPort + 1,
      AppConstants.syncPort + 2,
      AppConstants.syncPort + 3,
      AppConstants.syncPort + 10,
    ];
    Object? lastError;
    for (final int port in candidates) {
      final LocalSyncServer server = LocalSyncServer(
        noteRepository: _repo,
        isAuthorized: (String token) async =>
            token.isNotEmpty && _secureEquals(token, state.token),
        onOpReceived: _onOpReceived,
        onListMedia: _listMedia,
        onMediaFile: _mediaFile,
        onMediaUpload: _receiveMedia,
        onMediaFileComplete: _receiveMediaFile,
        onTagsReceived: _applyIncomingTags,
        onLinksReceived: _applyIncomingLinks,
        onListTemplates: _listTemplates,
        onTemplatesReceived: _receiveTemplates,
      );
      try {
        await server.start(port: port);
        _server = server;
        _pulse?.cancel();
        _pulse = Timer.periodic(const Duration(seconds: 2), (Timer timer) {
          if (_disposed) {
            return;
          }
          state = state.copyWith(clients: server.connectedClients, hostRunning: true);
        });
        state = state.copyWith(
          hostRunning: true,
          busy: false,
          port: port,
          clients: 0,
          lastEvent: 'Listening on port $port',
        );
        unawaited(_startAdvertising(port));
        return;
      } catch (error) {
        lastError = error;
      }
    }
    state = state.copyWith(
      busy: false,
      hostRunning: false,
      error: 'Could not open a sync port (8080–8083, 8090): $lastError',
    );
  }

  /// Announces this host over UDP so phones can find it without typing an IP.
  Future<void> _startAdvertising(int port) async {
    try {
      await _hostDiscovery.advertise(name: DeviceIdentity.name, syncPort: port);
    } catch (_) {
      // Discovery is a convenience; manual IP still works.
    }
  }

  /// Listens for hosts for 20 seconds and fills [SyncState.discovered].
  Future<void> scanNetwork() async {
    if (_disposed || state.scanning) {
      return;
    }
    state = state.copyWith(
      scanning: true,
      discovered: const <DiscoveredDevice>[],
      clearError: true,
    );
    try {
      await _scanDiscovery.listen(onDiscovered: _onDeviceFound);
      if (!_disposed) {
        state = state.copyWith(lastEvent: 'Scanning the local network…');
      }
      Timer(const Duration(seconds: 20), () {
        if (!_disposed) {
          unawaited(stopScanNetwork());
        }
      });
    } catch (error) {
      if (!_disposed) {
        state = state.copyWith(
          scanning: false,
          error: 'Network scan failed: ${_friendly(error)}',
        );
      }
    }
  }

  void _onDeviceFound(DiscoveredDevice device) {
    if (_disposed) {
      return;
    }
    final List<DiscoveredDevice> list = List<DiscoveredDevice>.of(state.discovered)
      ..removeWhere((DiscoveredDevice item) =>
          item.address == device.address && item.port == device.port);
    list.add(device);
    state = state.copyWith(discovered: list);
  }

  Future<void> stopScanNetwork() async {
    await _scanDiscovery.stop();
    if (!_disposed) {
      state = state.copyWith(scanning: false);
    }
  }

  Future<void> stopHost() async {
    _pulse?.cancel();
    _pulse = null;
    await _hostDiscovery.stop();
    await _server?.stop();
    _server = null;
    if (!_disposed) {
      state = state.copyWith(hostRunning: false, clients: 0, lastEvent: 'Host stopped');
    }
  }

  /// Generates a new pairing token, disconnecting every device that used the old
  /// one. This is the pairing approval/revocation control on the host.
  Future<void> regenerateToken() async {
    final bool wasRunning = state.hostRunning;
    await stopHost();
    final String token = const Uuid().v4();
    await _ref.read(sharedPreferencesProvider).setString('sync.token', token);
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      token: token,
      lastEvent: 'New pairing token — reconnect your devices with it',
    );
    if (wasRunning) {
      await startHost();
    }
  }

  /// Length-independent comparison so a wrong token cannot be guessed by timing.
  static bool _secureEquals(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int difference = 0;
    for (int index = 0; index < a.length; index++) {
      difference |= a.codeUnitAt(index) ^ b.codeUnitAt(index);
    }
    return difference == 0;
  }

  void _onOpReceived(SyncOp op, String sourceDeviceId) {
    final String title = op.title.trim().isEmpty ? 'Untitled note' : op.title.trim();
    unawaited(
      _ref.read(notificationsDaoProvider).add(
            type: AppNotificationType.sync,
            title: op.type == SyncOpType.remove ? 'Note deleted remotely' : 'Note received',
            body: '“$title” ${op.type == SyncOpType.remove ? 'was removed' : 'arrived'} from '
                '${sourceDeviceId.isEmpty ? 'another device' : sourceDeviceId}',
            entityId: op.id,
          ),
    );
    if (!_disposed) {
      state = state.copyWith(
        lastEvent: 'Received “$title” from ${sourceDeviceId.isEmpty ? 'device' : sourceDeviceId}',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Client
  // ---------------------------------------------------------------------------

  Future<void> connect({required String host, required String token}) async {
    final String trimmedHost = host.trim();
    final String trimmedToken = token.trim();
    if (trimmedHost.isEmpty || trimmedToken.isEmpty) {
      state = state.copyWith(error: 'Enter the Windows IP address and the pairing token.');
      return;
    }
    // Accept "192.168.1.23" or "192.168.1.23:8081".
    final List<String> parts = trimmedHost.split(':');
    final String hostOnly = parts.first;
    final int port = parts.length > 1 ? (int.tryParse(parts[1]) ?? state.port) : state.port;
    state = state.copyWith(busy: true, clearError: true);
    await disconnect(keepError: true);
    try {
      final LocalSyncClient client = LocalSyncClient(
        noteRepository: _repo,
        onOpReceived: (SyncOp op, String source) {},
      );
      _client = client;
      await client.connect(host: hostOnly, port: port, token: trimmedToken);
      _inbound = client.inboundOps.listen((SyncOp op) {
        unawaited(_applyIncoming(op));
      });

      // Initial pull over REST (works even when the WebSocket upgrade failed).
      final List<SyncOp> remote = await client.fetchRemoteOps();
      for (final SyncOp op in remote) {
        await _applyIncoming(op);
      }
      await pushPending();

      state = state.copyWith(
        connected: true,
        busy: false,
        host: trimmedHost,
        lastEvent: 'Connected to $trimmedHost · ${remote.length} note(s) received',
      );
      // Media transfer is best-effort; a failure must not drop the connection.
      try {
        await syncMedia();
      } catch (_) {
        // Reported through state.error by syncMedia itself.
      }
      try {
        await syncTemplates();
      } catch (_) {
        // Templates are a convenience; ignore failures here.
      }
    } catch (error) {
      _client = null;
      state = state.copyWith(
        connected: false,
        busy: false,
        error: 'Could not connect to $trimmedHost: ${_friendly(error)}',
      );
    }
  }

  Future<void> disconnect({bool keepError = false}) async {
    await _inbound?.cancel();
    _inbound = null;
    await _client?.disconnect();
    _client = null;
    if (!_disposed) {
      state = state.copyWith(connected: false, lastEvent: 'Disconnected');
      if (!keepError) {
        state = state.copyWith(clearError: true);
      }
    }
  }

  Future<void> _applyIncoming(SyncOp op) async {
    final local = await _repo.getNote(op.id);
    final SyncApplyResult result = SyncConflictResolver.resolve(local, op);
    if (result.applied) {
      await _repo.save(result.note);
      if (op.tagsProvided) {
        await _ref.read(noteMetaDaoProvider).setTagNamesForNote(op.id, op.tags);
      }
      if (op.linksProvided) {
        await _ref.read(noteLinksDaoProvider).replaceLinks(op.id, op.linkedNoteIds);
      }
      if (!_disposed) {
        state = state.copyWith(syncedNotes: state.syncedNotes + 1);
      }
    }
  }

  /// Host side: applies tags that arrived with a note operation.
  Future<void> _applyIncomingTags(String noteId, List<String> tags) async {
    await _ref.read(noteMetaDaoProvider).setTagNamesForNote(noteId, tags);
  }

  /// Host side: applies linked-note ids that arrived with a note operation.
  Future<void> _applyIncomingLinks(String noteId, List<String> linkedNoteIds) async {
    await _ref.read(noteLinksDaoProvider).replaceLinks(noteId, linkedNoteIds);
  }

  /// Current outgoing link ids for a note, for outbound operations.
  Future<List<String>> _linkedIdsFor(String noteId) async {
    final List<Note> linked = await _ref.read(noteLinksDaoProvider).watchLinkedNotes(noteId).first;
    return linked.map((Note note) => note.id).toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _listTemplates() async {
    final List<NoteTemplate> templates = await _ref.read(templatesDaoProvider).getAll();
    return templates.map(LocalSyncClient.templateToMap).toList(growable: false);
  }

  Future<void> _receiveTemplates(List<Map<String, dynamic>> templates) async {
    await mergeTemplatesInto(
      _ref.read(templatesDaoProvider),
      templates.map(LocalSyncClient.templateFromMap).toList(growable: false),
    );
  }

  /// Exchanges custom templates with the connected host (best effort).
  Future<void> syncTemplates() async {
    final LocalSyncClient? client = _client;
    if (client == null || !state.connected) {
      return;
    }
    try {
      final List<NoteTemplate> remote = await client.fetchTemplates();
      final int merged = await mergeTemplatesInto(_ref.read(templatesDaoProvider), remote);
      final List<NoteTemplate> local = await _ref.read(templatesDaoProvider).getAll();
      final Set<String> remoteIds = remote.map((NoteTemplate t) => t.id).toSet();
      final List<NoteTemplate> toPush =
          local.where((NoteTemplate t) => !remoteIds.contains(t.id)).toList(growable: false);
      if (toPush.isNotEmpty) {
        await client.pushTemplates(toPush);
      }
      if (!_disposed) {
        state = state.copyWith(
          lastEvent: 'Templates synced · $merged merged · ${toPush.length} sent',
        );
      }
    } catch (_) {
      // Template sync is a convenience; notes/media sync must not fail with it.
    }
  }

  /// Current tag names for a note, for outbound operations.
  Future<List<String>> _tagNamesFor(String noteId) async {
    final List<Tag> tags = await _ref.read(noteMetaDaoProvider).watchTagsForNote(noteId).first;
    return tags.map((Tag tag) => tag.name).toList(growable: false);
  }

  Future<void> pushPending() async {
    final LocalSyncClient? client = _client;
    if (client == null || !state.connected) {
      state = state.copyWith(error: 'Connect to a Windows device first.');
      return;
    }
    int pushed = 0;
    final pending = await _repo.getPendingNotes();
    for (final note in pending) {
      if (note.isArchived && note.isDeleted) {
        continue;
      }
      final SyncOp op = SyncOp.fromNote(
        note,
        type: note.isDeleted ? SyncOpType.remove : SyncOpType.upsert,
        tags: await _tagNamesFor(note.id),
        linkedNoteIds: await _linkedIdsFor(note.id),
      );
      try {
        await client.sendOp(op);
        await _repo.markSynced(note.id);
        pushed++;
      } catch (_) {
        await _repo.markSyncFailed(note.id);
      }
    }
    if (!_disposed) {
      state = state.copyWith(lastEvent: 'Pushed $pushed pending note(s)');
    }
  }

  Future<void> pullNow() async {
    final LocalSyncClient? client = _client;
    if (client == null || !state.connected) {
      state = state.copyWith(error: 'Connect to a Windows device first.');
      return;
    }
    try {
      final List<SyncOp> remote = await client.fetchRemoteOps();
      for (final SyncOp op in remote) {
        await _applyIncoming(op);
      }
      if (!_disposed) {
        state = state.copyWith(lastEvent: 'Pulled ${remote.length} note(s)');
      }
    } catch (error) {
      if (!_disposed) {
        state = state.copyWith(error: 'Pull failed: ${_friendly(error)}');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Media transfer
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _listMedia() async {
    final items = await _ref.read(attachmentsDaoProvider).watch().first;
    return items
        .map((item) => <String, dynamic>{
              'id': item.id,
              'sha256': item.sha256,
              'fileName': item.fileName,
              'mimeType': item.mimeType,
              'kind': item.kind.key,
              'byteSize': item.byteSize,
              'noteId': item.noteId,
              'durationMs': item.durationMs,
              'width': item.width,
              'height': item.height,
              'createdAt': item.createdAt.millisecondsSinceEpoch,
            })
        .toList(growable: false);
  }

  Future<File?> _mediaFile(String id) async {
    final item = await _ref.read(attachmentsDaoProvider).get(id);
    if (item == null || item.isDeleted) {
      return null;
    }
    final File file = File(item.absolutePath);
    return await file.exists() ? file : null;
  }

  Future<void> _receiveMedia(Map<String, dynamic> metadata, List<int> bytes) async {
    final Directory tempDir = await getTemporaryDirectory();
    final String safeName = (metadata['fileName'] as String? ?? 'file')
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final File temp = File(
      p.join(tempDir.path, 'upload_${DateTime.now().microsecondsSinceEpoch}_$safeName'),
    );
    await temp.writeAsBytes(bytes, flush: true);
    try {
      final MediaItem item = await _ref.read(mediaRepositoryProvider).importFile(
            temp,
            kind: MediaKind.fromKey(metadata['kind'] as String? ?? 'file'),
            durationMs: metadata['durationMs'] as int?,
            width: metadata['width'] as int?,
            height: metadata['height'] as int?,
            noteId: metadata['noteId'] as String?,
          );
      await _ref.read(notificationsDaoProvider).add(
            type: AppNotificationType.mediaReceived,
            title: 'Media received',
            body: '“${item.fileName}” arrived from another device',
            entityId: item.id,
          );
      if (!_disposed) {
        state = state.copyWith(lastEvent: 'Received media “${item.fileName}”');
      }
    } finally {
      if (await temp.exists()) {
        await temp.delete();
      }
    }
  }

  /// Finishes a chunked upload: imports the received file without buffering it
  /// in memory again. The host deletes the temporary file afterwards.
  Future<void> _receiveMediaFile(Map<String, dynamic> metadata, File file) async {
    final MediaItem item = await _ref.read(mediaRepositoryProvider).importFile(
          file,
          kind: MediaKind.fromKey(metadata['kind'] as String? ?? 'file'),
          durationMs: metadata['durationMs'] as int?,
          width: metadata['width'] as int?,
          height: metadata['height'] as int?,
          noteId: metadata['noteId'] as String?,
        );
    await _ref.read(notificationsDaoProvider).add(
          type: AppNotificationType.mediaReceived,
          title: 'Media received',
          body: '“${item.fileName}” arrived from another device',
          entityId: item.id,
        );
    if (!_disposed) {
      state = state.copyWith(lastEvent: 'Received media “${item.fileName}”');
    }
  }

  /// Two-way media sync with the connected host, based on content hashes.
  ///
  /// Downloads resume from a `.part` file after an interruption; uploads stream
  /// with progress. Every transfer is reported to the Transfer Centre.
  Future<void> syncMedia() async {
    final LocalSyncClient? client = _client;
    if (client == null || !state.connected) {
      state = state.copyWith(error: 'Connect to a Windows device first.');
      return;
    }
    if (!_disposed) {
      state = state.copyWith(busy: true, clearError: true);
    }
    int pulled = 0;
    int pushed = 0;
    int failed = 0;
    try {
      final List<Map<String, dynamic>> remote = await client.fetchMediaManifest();
      final List<MediaItem> local = await _ref.read(attachmentsDaoProvider).watch().first;
      final Set<String> localShas = local.map((MediaItem item) => item.sha256).toSet();
      final Set<String> remoteShas = remote
          .map((Map<String, dynamic> item) => item['sha256'] as String? ?? '')
          .where((String sha) => sha.isNotEmpty)
          .toSet();
      final Directory tempDir = await getTemporaryDirectory();

      for (final Map<String, dynamic> meta in remote) {
        final String sha = meta['sha256'] as String? ?? '';
        final String? remoteId = meta['id'] as String?;
        if (sha.isEmpty || remoteId == null || localShas.contains(sha)) {
          continue;
        }
        final String fileName = meta['fileName'] as String? ?? 'file';
        final int expected = (meta['byteSize'] as num?)?.toInt() ?? 0;
        final String entryId = 'dl:$remoteId';
        final File part = File(p.join(tempDir.path, 'dl_$sha.part'));
        _upsertTransfer(TransferEntry(
          id: entryId,
          fileName: fileName,
          direction: TransferDirection.download,
          totalBytes: expected,
          startedAt: DateTime.now(),
        ));
        try {
          await client.downloadMedia(
            remoteId,
            part,
            onProgress: (int received, int total) =>
                _updateTransferProgress(entryId, received, total > 0 ? total : expected),
          );
          final String? noteId = meta['noteId'] as String?;
          final bool noteExists = noteId != null && await _repo.getNote(noteId) != null;
          await _ref.read(mediaRepositoryProvider).importFile(
                part,
                kind: MediaKind.fromKey(meta['kind'] as String? ?? 'file'),
                durationMs: meta['durationMs'] as int?,
                width: meta['width'] as int?,
                height: meta['height'] as int?,
                noteId: noteExists ? noteId : null,
              );
          if (await part.exists()) {
            await part.delete();
          }
          _finishTransfer(entryId, TransferStatus.completed);
          localShas.add(sha);
          pulled++;
        } catch (error) {
          // Keep the .part file so the next attempt resumes instead of restarting.
          _finishTransfer(entryId, TransferStatus.failed, error: _friendly(error));
          failed++;
        }
      }

      for (final MediaItem item in local) {
        if (remoteShas.contains(item.sha256)) {
          continue;
        }
        final File file = File(item.absolutePath);
        if (!await file.exists()) {
          continue;
        }
        final String entryId = 'up:${item.id}';
        _upsertTransfer(TransferEntry(
          id: entryId,
          fileName: item.fileName,
          direction: TransferDirection.upload,
          totalBytes: item.byteSize,
          startedAt: DateTime.now(),
        ));
        try {
          await client.uploadMediaChunked(
            file,
            <String, String>{
              'id': item.id,
              'sha256': item.sha256,
              'fileName': item.fileName,
              'mimeType': item.mimeType,
              'kind': item.kind.key,
              if (item.noteId != null) 'noteId': item.noteId!,
              if (item.durationMs != null) 'durationMs': '${item.durationMs}',
              if (item.width != null) 'width': '${item.width}',
              if (item.height != null) 'height': '${item.height}',
              'createdAt': '${item.createdAt.millisecondsSinceEpoch}',
            },
            onProgress: (int sent, int total) => _updateTransferProgress(entryId, sent, total),
          );
          _finishTransfer(entryId, TransferStatus.completed);
          pushed++;
        } catch (error) {
          _finishTransfer(entryId, TransferStatus.failed, error: _friendly(error));
          failed++;
        }
      }

      if (!_disposed) {
        state = state.copyWith(
          busy: false,
          lastEvent: 'Media synced · $pulled received · $pushed sent'
              '${failed > 0 ? ' · $failed failed' : ''}',
        );
      }
    } catch (error) {
      if (!_disposed) {
        state = state.copyWith(
          busy: false,
          error: 'Media sync failed: ${_friendly(error)}',
        );
      }
    }
  }

  void _upsertTransfer(TransferEntry entry) {
    if (_disposed) {
      return;
    }
    final List<TransferEntry> list = List<TransferEntry>.of(state.transfers)
      ..removeWhere((TransferEntry item) => item.id == entry.id);
    list.insert(0, entry);
    if (list.length > 40) {
      list.removeRange(40, list.length);
    }
    state = state.copyWith(transfers: list);
  }

  void _updateTransferProgress(String id, int transferred, int total) {
    if (_disposed) {
      return;
    }
    final int index = state.transfers.indexWhere((TransferEntry item) => item.id == id);
    if (index < 0) {
      return;
    }
    final TransferEntry current = state.transfers[index];
    if (current.status != TransferStatus.active) {
      return;
    }
    // Throttle rebuilds: update every ~32 KB, plus the final byte.
    final int delta = transferred - current.transferredBytes;
    if (delta < 32 * 1024 && transferred < total) {
      return;
    }
    final List<TransferEntry> list = List<TransferEntry>.of(state.transfers);
    list[index] = current.copyWith(
      transferredBytes: transferred,
      totalBytes: total > 0 ? total : current.totalBytes,
    );
    state = state.copyWith(transfers: list);
  }

  void _finishTransfer(String id, TransferStatus status, {String? error}) {
    if (_disposed) {
      return;
    }
    final int index = state.transfers.indexWhere((TransferEntry item) => item.id == id);
    if (index < 0) {
      return;
    }
    final TransferEntry current = state.transfers[index];
    final List<TransferEntry> list = List<TransferEntry>.of(state.transfers);
    list[index] = current.copyWith(
      status: status,
      error: error,
      clearError: error == null,
      transferredBytes: status == TransferStatus.completed
          ? (current.totalBytes > 0 ? current.totalBytes : current.transferredBytes)
          : current.transferredBytes,
    );
    state = state.copyWith(transfers: list);
  }

  /// Retries every failed transfer by running media sync again (resuming parts).
  Future<void> retryFailedTransfers() async {
    state = state.copyWith(
      transfers: state.transfers
          .where((TransferEntry item) => item.status != TransferStatus.failed)
          .toList(),
    );
    await syncMedia();
  }

  /// Removes completed and failed entries from the Transfer Centre.
  void clearFinishedTransfers() {
    state = state.copyWith(
      transfers: state.transfers
          .where((TransferEntry item) => item.status == TransferStatus.active)
          .toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Automatic local change propagation
  // ---------------------------------------------------------------------------

  void _watchLocalChanges() {
    _localChanges = _repo.watchAllNotes().listen((List<Note> notes) {
      for (final Note note in notes) {
        if (note.syncStatus == SyncStatus.synced) {
          continue;
        }
        unawaited(_propagate(note));
      }
    });
  }

  /// Sends one pending note (with its tags) to the peer and marks it synced.
  Future<void> _propagate(Note note) async {
    if (_disposed) {
      return;
    }
    final List<String> tags = await _tagNamesFor(note.id);
    if (_disposed) {
      return;
    }
    final SyncOp op = SyncOp.fromNote(
      note,
      type: note.isDeleted ? SyncOpType.remove : SyncOpType.upsert,
      tags: tags,
      linkedNoteIds: await _linkedIdsFor(note.id),
    );
    if (Platform.isWindows && state.hostRunning && state.clients > 0) {
      _server?.broadcast(op);
      await _repo.markSynced(note.id);
    } else if (!Platform.isWindows && state.connected) {
      final LocalSyncClient? client = _client;
      if (client == null) {
        return;
      }
      try {
        await client.sendOp(op);
        await _repo.markSynced(note.id);
      } catch (_) {
        await _repo.markSyncFailed(note.id);
      }
    }
  }

  static String _friendly(Object error) {
    final String text = error.toString();
    if (text.contains('SocketException')) {
      return 'the host is unreachable (same Wi-Fi? firewall? IP correct?)';
    }
    if (text.contains('401')) {
      return 'the pairing token was rejected';
    }
    return text.length > 140 ? '${text.substring(0, 140)}…' : text;
  }

  @override
  void dispose() {
    _disposed = true;
    _pulse?.cancel();
    unawaited(_hostDiscovery.stop());
    unawaited(_scanDiscovery.stop());
    unawaited(_localChanges?.cancel());
    unawaited(_inbound?.cancel());
    unawaited(_server?.stop());
    unawaited(_client?.disconnect());
    super.dispose();
  }
}
