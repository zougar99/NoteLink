import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/repositories/note_repository.dart';

/// Security behaviour of the local sync host.
void main() {
  NoteRepository repositoryFor(AppDatabase db) {
    return AppRepositoryImpl(database: db, dao: NotesDao(db), meta: NoteMetaDao(db));
  }

  test('bad tokens are rejected and repeated failures lock the host', () async {
    const int port = 8395;
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    final Directory temp = await Directory.systemTemp.createTemp('nl_sec_auth');
    final LocalSyncServer server = LocalSyncServer(
      noteRepository: repositoryFor(db),
      isAuthorized: (String token) async => token == 'secret-token',
      onOpReceived: (SyncOp op, String source) {},
      onListMedia: () async => <Map<String, dynamic>>[],
      onMediaFile: (String id) async => null,
      onMediaUpload: (Map<String, dynamic> metadata, List<int> bytes) async {},
      maxAuthFailures: 3,
      authFailureWindow: const Duration(minutes: 1),
    );
    await server.start(port: port);

    for (int attempt = 0; attempt < 3; attempt++) {
      final http.Response response = await http.get(
        Uri.parse('http://127.0.0.1:$port/api/notes'),
        headers: <String, String>{'Authorization': 'Bearer wrong-token'},
      );
      expect(response.statusCode, 401);
    }

    // Even the correct token is refused while the window is locked.
    final http.Response locked = await http.get(
      Uri.parse('http://127.0.0.1:$port/api/notes'),
      headers: <String, String>{'Authorization': 'Bearer secret-token'},
    );
    expect(locked.statusCode, 429);

    await server.stop();
    await db.close();
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  test('media uploads larger than the configured cap are rejected', () async {
    const int port = 8396;
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    final Directory temp = await Directory.systemTemp.createTemp('nl_sec_upload');
    final LocalSyncServer server = LocalSyncServer(
      noteRepository: repositoryFor(db),
      isAuthorized: (String token) async => token == 'secret-token',
      onOpReceived: (SyncOp op, String source) {},
      onListMedia: () async => <Map<String, dynamic>>[],
      onMediaFile: (String id) async => null,
      onMediaUpload: (Map<String, dynamic> metadata, List<int> bytes) async {},
      maxUploadBytes: 1024,
    );
    await server.start(port: port);

    final List<int> body = List<int>.filled(4096, 7);
    final http.Response response = await http.post(
      Uri.parse('http://127.0.0.1:$port/api/media?sha256=abcdef&fileName=big.bin'),
      headers: <String, String>{
        'Authorization': 'Bearer secret-token',
        'Content-Type': 'application/octet-stream',
      },
      body: body,
    );
    expect(response.statusCode, 413);

    await server.stop();
    await db.close();
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });
}
