import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/dao/templates_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/data/sync/local_sync_client.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/note_template.dart';
import 'package:note_link/domain/entities/sync_op.dart';

void main() {
  const int port = 8401;
  const String token = 'template-token';

  test('custom templates merge in both directions', () async {
    final AppDatabase hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase clientDb = AppDatabase.forTesting(NativeDatabase.memory());
    final TemplatesDao hostTemplates = TemplatesDao(hostDb);
    final TemplatesDao clientTemplates = TemplatesDao(clientDb);

    final LocalSyncServer server = LocalSyncServer(
      noteRepository: AppRepositoryImpl(
        database: hostDb,
        dao: NotesDao(hostDb),
        meta: NoteMetaDao(hostDb),
      ),
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
      onListTemplates: () async => (await hostTemplates.getAll())
          .map(LocalSyncClient.templateToMap)
          .toList(growable: false),
      onTemplatesReceived: (List<Map<String, dynamic>> incoming) async {
        await mergeTemplatesInto(
          hostTemplates,
          incoming.map(LocalSyncClient.templateFromMap).toList(growable: false),
        );
      },
    );
    await server.start(port: port);

    final LocalSyncClient client = LocalSyncClient(
      noteRepository: AppRepositoryImpl(
        database: clientDb,
        dao: NotesDao(clientDb),
        meta: NoteMetaDao(clientDb),
      ),
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port, token: token);

    await hostTemplates.add(name: 'Host template', title: 'H', content: 'host');
    final NoteTemplate clientTemplate =
        await clientTemplates.add(name: 'Client template', title: 'C', content: 'client');

    // Client pulls host templates and pushes its own (mirrors SyncController).
    final List<NoteTemplate> remote = await client.fetchTemplates();
    await mergeTemplatesInto(clientTemplates, remote);
    final List<NoteTemplate> local = await clientTemplates.getAll();
    final Set<String> remoteIds = remote.map((NoteTemplate t) => t.id).toSet();
    await client.pushTemplates(
      local.where((NoteTemplate t) => !remoteIds.contains(t.id)).toList(),
    );

    final List<String> hostNames = (await hostTemplates.getAll())
        .map((NoteTemplate t) => t.name)
        .toList()
      ..sort();
    expect(hostNames, <String>['Client template', 'Host template']);

    final List<String> clientNames = (await clientTemplates.getAll())
        .map((NoteTemplate t) => t.name)
        .toList()
      ..sort();
    expect(clientNames, <String>['Client template', 'Host template']);
    expect(clientTemplate.id.isNotEmpty, isTrue);

    // Re-merging is idempotent.
    await mergeTemplatesInto(hostTemplates, await clientTemplates.getAll());
    expect(await hostTemplates.getAll(), hasLength(2));

    await client.disconnect();
    await server.stop();
    await hostDb.close();
    await clientDb.close();
  });
}
