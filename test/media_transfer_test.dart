import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/attachments_dao.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/data/repositories/media_repository.dart';
import 'package:note_link/data/storage/media_store.dart';
import 'package:note_link/data/sync/local_sync_client.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/media.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/repositories/note_repository.dart';
import 'package:path/path.dart' as p;

void main() {
  const int port = 8393;
  const String token = 'media-token';

  test('media files upload and download over the loopback socket', () async {
    final Directory hostDir = await Directory.systemTemp.createTemp('nl_host_media');
    final Directory clientDir = await Directory.systemTemp.createTemp('nl_client_media');
    final AppDatabase hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase clientDb = AppDatabase.forTesting(NativeDatabase.memory());

    final MediaStore hostStore = MediaStore(root: hostDir);
    final MediaStore clientStore = MediaStore(root: clientDir);
    final AttachmentsDao hostDao = AttachmentsDao(hostDb, hostStore);
    final NoteMetaDao hostMeta = NoteMetaDao(hostDb);
    final MediaRepository hostMedia = MediaRepository(dao: hostDao, store: hostStore, meta: hostMeta);
    final NoteRepository hostNotes = AppRepositoryImpl(
      database: hostDb,
      dao: NotesDao(hostDb),
      meta: hostMeta,
    );
    final NoteRepository clientNotes = AppRepositoryImpl(
      database: clientDb,
      dao: NotesDao(clientDb),
      meta: NoteMetaDao(clientDb),
    );

    final LocalSyncServer server = LocalSyncServer(
      noteRepository: hostNotes,
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
      onListMedia: () async {
        final List<MediaItem> items = await hostDao.watch().first;
        return items
            .map((MediaItem item) => <String, dynamic>{
                  'id': item.id,
                  'sha256': item.sha256,
                  'fileName': item.fileName,
                  'mimeType': item.mimeType,
                  'kind': item.kind.key,
                  'byteSize': item.byteSize,
                  'noteId': item.noteId,
                })
            .toList();
      },
      onMediaFile: (String id) async {
        final MediaItem? item = await hostDao.get(id);
        if (item == null) {
          return null;
        }
        final File file = File(item.absolutePath);
        return await file.exists() ? file : null;
      },
      onMediaUpload: (Map<String, dynamic> metadata, List<int> bytes) async {
        final File temp = File(
          p.join(hostDir.path, 'upload_${DateTime.now().microsecondsSinceEpoch}.bin'),
        );
        await temp.writeAsBytes(bytes, flush: true);
        await hostMedia.importFile(
          temp,
          kind: MediaKind.fromKey(metadata['kind'] as String? ?? 'file'),
        );
        await temp.delete();
      },
    );
    await server.start(port: port);

    final LocalSyncClient client = LocalSyncClient(
      noteRepository: clientNotes,
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port, token: token);

    // Host -> client download.
    final File hostSource = File(p.join(hostDir.path, 'host_file.txt'));
    await hostSource.writeAsString('host bytes');
    final MediaItem hostItem = await hostMedia.importFile(hostSource);

    final List<Map<String, dynamic>> manifest = await client.fetchMediaManifest();
    expect(
      manifest.any((Map<String, dynamic> item) => item['sha256'] == hostItem.sha256),
      isTrue,
      reason: 'the host manifest should list the imported file',
    );

    final File destination = File(p.join(clientDir.path, 'downloaded.txt'));
    await client.downloadMedia(hostItem.id, destination);
    expect(await destination.readAsString(), 'host bytes');

    // Range request must return 206 with the remaining bytes.
    final HttpClient httpClient = HttpClient();
    final HttpClientRequest rangeRequest = await httpClient.getUrl(
      Uri.parse('http://127.0.0.1:$port/api/media/${hostItem.id}'),
    );
    rangeRequest.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    rangeRequest.headers.set(HttpHeaders.rangeHeader, 'bytes=5-');
    final HttpClientResponse rangeResponse = await rangeRequest.close();
    expect(rangeResponse.statusCode, 206);
    expect(rangeResponse.headers.value(HttpHeaders.contentRangeHeader), 'bytes 5-9/10');
    await rangeResponse.drain<void>();
    httpClient.close(force: true);

    // A partial file resumes instead of restarting.
    final File partial = File(p.join(clientDir.path, 'partial.txt'));
    await partial.writeAsString('host ');
    await client.downloadMedia(hostItem.id, partial);
    expect(await partial.readAsString(), 'host bytes');

    // Client -> host upload.
    final File clientSource = File(p.join(clientDir.path, 'client_file.txt'));
    await clientSource.writeAsString('client bytes');
    final String clientSha = await clientStore.hashOf(clientSource);
    await client.uploadMedia(clientSource, <String, String>{
      'id': 'client-media-1',
      'sha256': clientSha,
      'fileName': 'client_file.txt',
      'mimeType': 'text/plain',
      'kind': 'file',
    });

    List<MediaItem> hostItems = await hostDao.watch().first;
    for (int attempt = 0; attempt < 40; attempt++) {
      hostItems = await hostDao.watch().first;
      if (hostItems.any((MediaItem item) => item.sha256 == clientSha)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(
      hostItems.any((MediaItem item) => item.sha256 == clientSha),
      isTrue,
      reason: 'the uploaded file should be stored on the host',
    );

    // Unauthenticated media access must be rejected.
    await client.disconnect();
    final LocalSyncClient anonymous = LocalSyncClient(
      noteRepository: clientNotes,
      onOpReceived: (SyncOp op, String source) {},
    );
    await anonymous.connect(host: '127.0.0.1', port: port, token: 'wrong-token');
    await expectLater(anonymous.fetchMediaManifest(), throwsException);
    await anonymous.disconnect();

    await server.stop();
    await hostDb.close();
    await clientDb.close();
    if (await hostDir.exists()) {
      await hostDir.delete(recursive: true);
    }
    if (await clientDir.exists()) {
      await clientDir.delete(recursive: true);
    }
  });
}
