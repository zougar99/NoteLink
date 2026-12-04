import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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
import 'package:path/path.dart' as p;

void main() {
  const int port = 8397;
  const String token = 'chunk-token';

  late Directory hostDir;
  late Directory clientDir;
  late AppDatabase hostDb;
  late AppDatabase clientDb;
  late MediaStore hostStore;
  late AttachmentsDao hostDao;
  late MediaRepository hostMedia;
  late LocalSyncServer server;
  late LocalSyncClient client;

  setUp(() async {
    hostDir = await Directory.systemTemp.createTemp('nl_chunk_host');
    clientDir = await Directory.systemTemp.createTemp('nl_chunk_client');
    hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    clientDb = AppDatabase.forTesting(NativeDatabase.memory());
    hostStore = MediaStore(root: hostDir);
    hostDao = AttachmentsDao(hostDb, hostStore);
    final NoteMetaDao hostMeta = NoteMetaDao(hostDb);
    hostMedia = MediaRepository(dao: hostDao, store: hostStore, meta: hostMeta);

    server = LocalSyncServer(
      noteRepository: AppRepositoryImpl(
        database: hostDb,
        dao: NotesDao(hostDb),
        meta: hostMeta,
      ),
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
      onListMedia: () async => <Map<String, dynamic>>[],
      onMediaFile: (String id) async => null,
      onMediaFileComplete: (Map<String, dynamic> metadata, File file) async {
        await hostMedia.importFile(
          file,
          kind: MediaKind.fromKey(metadata['kind'] as String? ?? 'file'),
        );
      },
    );
    await server.start(port: port);
    client = LocalSyncClient(
      noteRepository: AppRepositoryImpl(
        database: clientDb,
        dao: NotesDao(clientDb),
        meta: NoteMetaDao(clientDb),
      ),
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port, token: token);
  });

  tearDown(() async {
    await client.disconnect();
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

  Future<File> makeFile(String name, int size) async {
    final File file = File(p.join(clientDir.path, name));
    final List<int> bytes = List<int>.generate(size, (int index) => index % 251);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  test('large files upload in chunks with progress', () async {
    final File file = await makeFile('big.bin', 600 * 1024);
    final MediaStore clientStore = MediaStore(root: clientDir);
    final String sha = await clientStore.hashOf(file);
    final List<int> progress = <int>[];
    await client.uploadMediaChunked(
      file,
      <String, String>{
        'id': 'chunk-1',
        'sha256': sha,
        'fileName': 'big.bin',
        'mimeType': 'application/octet-stream',
        'kind': 'file',
      },
      onProgress: (int sent, int total) {
        progress.add(sent);
        expect(total, 600 * 1024);
      },
      chunkSize: 128 * 1024,
    );

    final List<MediaItem> stored = await hostDao.watch().first;
    expect(stored.any((MediaItem item) => item.sha256 == sha), isTrue);
    expect(progress.first, 0);
    expect(progress.last, 600 * 1024);
    // Progress must never move backwards.
    for (int index = 1; index < progress.length; index++) {
      expect(progress[index], greaterThanOrEqualTo(progress[index - 1]));
    }
    expect(progress.length, greaterThan(3));
  });

  test('an interrupted chunked upload resumes from the stored offset', () async {
    final File file = await makeFile('resume.bin', 400 * 1024);
    final MediaStore clientStore = MediaStore(root: clientDir);
    final String sha = await clientStore.hashOf(file);
    final int total = await file.length();

    // Start a session manually and send the first 128 KB only.
    final Uri startUri = Uri.parse(
      'http://127.0.0.1:$port/api/media/session?${Uri(queryParameters: <String, String>{
        'id': 'resume-1',
        'sha256': sha,
        'fileName': 'resume.bin',
        'mimeType': 'application/octet-stream',
        'kind': 'file',
        'totalBytes': '$total',
      }).query}',
    );
    final http.Response started = await http.post(
      startUri,
      headers: <String, String>{'Authorization': 'Bearer $token'},
    );
    expect(started.statusCode, 200);
    final Map<String, dynamic> session = jsonDecode(started.body) as Map<String, dynamic>;
    final String sessionId = session['id'] as String;

    final List<int> firstChunk = (await file.readAsBytes()).sublist(0, 128 * 1024);
    final http.Response chunk = await http.patch(
      Uri.parse('http://127.0.0.1:$port/api/media/session/$sessionId?offset=0'),
      headers: <String, String>{
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/octet-stream',
      },
      body: firstChunk,
    );
    expect(chunk.statusCode, 200);
    expect((jsonDecode(chunk.body) as Map<String, dynamic>)['received'], 128 * 1024);

    // The normal client call resumes instead of restarting.
    final List<int> progress = <int>[];
    await client.uploadMediaChunked(
      file,
      <String, String>{
        'id': 'resume-1',
        'sha256': sha,
        'fileName': 'resume.bin',
        'mimeType': 'application/octet-stream',
        'kind': 'file',
      },
      onProgress: (int sent, int totalBytes) => progress.add(sent),
      chunkSize: 128 * 1024,
    );

    expect(progress.first, 128 * 1024, reason: 'must resume from the stored offset');
    expect(progress.last, total);
    final List<MediaItem> stored = await hostDao.watch().first;
    expect(stored.any((MediaItem item) => item.sha256 == sha), isTrue);
  });
}
