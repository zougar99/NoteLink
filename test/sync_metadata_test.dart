import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/note_links_dao.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/data/sync/local_sync_client.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/organization.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/domain/repositories/note_repository.dart';

/// Note metadata (pin/favorite/archive/color/category/reminder) must travel with
/// the sync operation, otherwise organization changes never reach the other side.
void main() {
  const int port = 8398;
  const String token = 'metadata-token';

  NoteRepository repositoryFor(AppDatabase db) {
    return AppRepositoryImpl(database: db, dao: NotesDao(db), meta: NoteMetaDao(db));
  }

  test('organization metadata survives a real sync round trip', () async {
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

    final DateTime now = DateTime.now();
    final DateTime reminder = now.add(const Duration(hours: 3));
    final Note note = Note(
      id: 'meta-1',
      title: 'Pinned idea',
      content: 'Body',
      createdAt: now,
      updatedAt: now,
      deviceId: 'client',
      syncStatus: SyncStatus.pending,
      isPinned: true,
      isFavorite: true,
      isArchived: true,
      color: 0xFF4C8DFF,
      categoryId: 'cat-1',
      reminderAt: reminder,
    );
    await clientRepo.save(note);
    await client.sendOp(SyncOp.fromNote(note));

    Note? stored;
    for (int attempt = 0; attempt < 40; attempt++) {
      stored = await hostRepo.getNote('meta-1');
      if (stored != null) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(stored, isNotNull);
    expect(stored!.isPinned, isTrue);
    expect(stored.isFavorite, isTrue);
    expect(stored.isArchived, isTrue);
    expect(stored.color, 0xFF4C8DFF);
    expect(stored.categoryId, 'cat-1');
    expect(stored.reminderAt, isNotNull);
    expect(
      stored.reminderAt!.difference(reminder).inSeconds.abs(),
      lessThan(2),
      reason: 'the reminder timestamp should survive the JSON round trip',
    );

    // The REST manifest used for the initial pull must carry the same metadata.
    final List<SyncOp> remote = await client.fetchRemoteOps();
    final SyncOp op = remote.firstWhere((SyncOp item) => item.id == 'meta-1');
    expect(op.isPinned, isTrue);
    expect(op.color, 0xFF4C8DFF);
    expect(op.categoryId, 'cat-1');
    expect(op.reminderAt, isNotNull);

    await client.disconnect();
    await server.stop();
    await hostDb.close();
    await clientDb.close();
  });

  test('tag names travel with the note and are created on the host', () async {
    final AppDatabase hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase clientDb = AppDatabase.forTesting(NativeDatabase.memory());
    final NoteMetaDao hostMeta = NoteMetaDao(hostDb);
    final NoteMetaDao clientMeta = NoteMetaDao(clientDb);
    final NoteRepository hostRepo = AppRepositoryImpl(
      database: hostDb,
      dao: NotesDao(hostDb),
      meta: hostMeta,
    );
    final NoteRepository clientRepo = AppRepositoryImpl(
      database: clientDb,
      dao: NotesDao(clientDb),
      meta: clientMeta,
    );

    final LocalSyncServer server = LocalSyncServer(
      noteRepository: hostRepo,
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
      onTagsReceived: hostMeta.setTagNamesForNote,
    );
    await server.start(port: port + 1);
    final LocalSyncClient client = LocalSyncClient(
      noteRepository: clientRepo,
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port + 1, token: token);

    final DateTime now = DateTime.now();
    final Note note = Note(
      id: 'tag-note-1',
      title: 'Tagged',
      content: 'Body',
      createdAt: now,
      updatedAt: now,
      deviceId: 'client',
      syncStatus: SyncStatus.pending,
    );
    await clientRepo.save(note);
    await client.sendOp(
      SyncOp.fromNote(note, tags: <String>['work', 'urgent']),
    );

    List<String> hostTags = <String>[];
    for (int attempt = 0; attempt < 40; attempt++) {
      final List<Tag> tags = await hostMeta.watchTagsForNote('tag-note-1').first;
      hostTags = tags.map((Tag tag) => tag.name).toList()..sort();
      if (hostTags.length == 2) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(hostTags, <String>['urgent', 'work']);
    // The tags were created on the host, not only linked.
    final List<Tag> allTags = await hostMeta.watchTagsWithCount().first;
    expect(allTags.map((Tag tag) => tag.name).toSet(), <String>{'work', 'urgent'});

    await client.disconnect();
    await server.stop();
    await hostDb.close();
    await clientDb.close();
  });

  test('linked note ids travel with the note', () async {
    final AppDatabase hostDb = AppDatabase.forTesting(NativeDatabase.memory());
    final AppDatabase clientDb = AppDatabase.forTesting(NativeDatabase.memory());
    final NoteMetaDao hostMeta = NoteMetaDao(hostDb);
    final NoteLinksDao hostLinks = NoteLinksDao(hostDb, NotesDao(hostDb));
    final NoteRepository hostRepo2 = AppRepositoryImpl(
      database: hostDb,
      dao: NotesDao(hostDb),
      meta: hostMeta,
      links: hostLinks,
    );
    final NoteRepository clientRepo = AppRepositoryImpl(
      database: clientDb,
      dao: NotesDao(clientDb),
      meta: NoteMetaDao(clientDb),
    );

    final LocalSyncServer server = LocalSyncServer(
      noteRepository: hostRepo2,
      isAuthorized: (String value) async => value == token,
      onOpReceived: (SyncOp op, String source) {},
      onLinksReceived: hostLinks.replaceLinks,
    );
    await server.start(port: port + 2);
    final LocalSyncClient client = LocalSyncClient(
      noteRepository: clientRepo,
      onOpReceived: (SyncOp op, String source) {},
    );
    await client.connect(host: '127.0.0.1', port: port + 2, token: token);

    final DateTime now = DateTime.now();
    Note make(String id) => Note(
          id: id,
          title: id,
          content: 'body $id',
          createdAt: now,
          updatedAt: now,
          deviceId: 'client',
          syncStatus: SyncStatus.pending,
        );
    await clientRepo.save(make('link-a'));
    await clientRepo.save(make('link-b'));
    // The target note must exist on the host too, because the link list joins notes.
    await client.sendOp(SyncOp.fromNote(make('link-b')));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await client.sendOp(
      SyncOp.fromNote(make('link-a'), linkedNoteIds: <String>['link-b']),
    );

    List<String> hostLinked = <String>[];
    for (int attempt = 0; attempt < 40; attempt++) {
      final List<Note> linked = await hostLinks.watchLinkedNotes('link-a').first;
      hostLinked = linked.map((Note note) => note.id).toList();
      if (hostLinked.isNotEmpty) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(hostLinked, <String>['link-b']);

    await client.disconnect();
    await server.stop();
    await hostDb.close();
    await clientDb.close();
  });
}
