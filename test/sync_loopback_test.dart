import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/data/sync/local_sync_client.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/domain/repositories/note_repository.dart';

/// Real socket test: a host server and a client exchange notes over loopback.
void main() {
  const int port = 8391;
  const String token = 'loopback-token';

  NoteRepository repositoryFor(AppDatabase db) {
    return AppRepositoryImpl(database: db, dao: NotesDao(db), meta: NoteMetaDao(db));
  }

  Note note(String id, String content) {
    final DateTime now = DateTime.now();
    return Note(
      id: id,
      title: 'Title $id',
      content: content,
      createdAt: now,
      updatedAt: now,
      deviceId: 'device-a',
      syncStatus: SyncStatus.pending,
    );
  }

  test('host and client exchange notes over the loopback socket', () async {
    final AppDatabase hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase clientDb = AppDatabase.forTesting(NativeDatabase.memory());
    final NoteRepository hostRepo = repositoryFor(hostDb);
    final NoteRepository clientRepo = repositoryFor(clientDb);

    final LocalSyncServer server = LocalSyncServer(
      noteRepository: hostRepo,
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
    );
    await server.start(port: port);

    final LocalSyncClient client = LocalSyncClient(
      noteRepository: clientRepo,
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port, token: token);

    final Note created = note('loop-1', 'hello over the wire');
    await clientRepo.save(created);
    await client.sendOp(SyncOp.fromNote(created));

    // Push is acknowledged asynchronously by the server.
    Note? onHost;
    for (int attempt = 0; attempt < 40; attempt++) {
      onHost = await hostRepo.getNote('loop-1');
      if (onHost != null) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(onHost, isNotNull, reason: 'the host should receive the pushed note');
    expect(onHost!.content, 'hello over the wire');

    // Host -> client pull (REST fallback / initial sync).
    final List<SyncOp> remote = await client.fetchRemoteOps();
    expect(remote.map((SyncOp op) => op.id), contains('loop-1'));

    // Unauthenticated REST calls must be rejected.
    final http.Response unauthorized = await http.get(
      Uri.parse('http://127.0.0.1:$port/api/notes'),
    );
    expect(unauthorized.statusCode, 401);

    await client.disconnect();
    await server.stop();
    await hostDb.close();
    await clientDb.close();
  });
}
