import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/note_links_dao.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';

void main() {
  late AppDatabase db;
  late NotesDao notes;
  late NoteLinksDao links;
  late AppRepositoryImpl repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    notes = NotesDao(db);
    links = NoteLinksDao(db, notes);
    repository = AppRepositoryImpl(
      database: db,
      dao: notes,
      meta: NoteMetaDao(db),
      links: links,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Note note(String id) {
    final DateTime now = DateTime.now();
    return Note(
      id: id,
      title: 'Note $id',
      content: 'Body $id',
      createdAt: now,
      updatedAt: now,
      deviceId: 'device',
      syncStatus: SyncStatus.synced,
    );
  }

  test('linking notes shows up in both directions', () async {
    await notes.save(note('a'));
    await notes.save(note('b'));
    await links.addLink('a', 'b');

    expect((await links.watchLinkedNotes('a').first).single.id, 'b');
    expect((await links.watchLinkedNotes('b').first), isEmpty);
    expect((await links.watchBacklinks('b').first).single.id, 'a');
  });

  test('duplicate and self links are ignored', () async {
    await notes.save(note('a'));
    await notes.save(note('b'));
    await links.addLink('a', 'b');
    await links.addLink('a', 'b');
    await links.addLink('a', 'a');

    expect(await links.watchLinkedNotes('a').first, hasLength(1));
    expect((await links.watchLinkedNotes('a').first).single.id, 'b');
  });

  test('removing a link detaches the notes', () async {
    await notes.save(note('a'));
    await notes.save(note('b'));
    await links.addLink('a', 'b');
    await links.removeLink('a', 'b');

    expect(await links.watchLinkedNotes('a').first, isEmpty);
    expect(await links.watchBacklinks('b').first, isEmpty);
  });

  test('deleting a note removes links in both directions', () async {
    await notes.save(note('a'));
    await notes.save(note('b'));
    await notes.save(note('c'));
    await links.addLink('a', 'b');
    await links.addLink('c', 'a');

    await links.deleteForNote('a');

    expect(await links.watchLinkedNotes('a').first, isEmpty);
    expect(await links.watchBacklinks('a').first, isEmpty);
  });

  test('purging through the repository cleans links', () async {
    await repository.save(note('a'));
    await repository.save(note('b'));
    await links.addLink('a', 'b');

    await repository.softDelete('a');
    await repository.purge('a');

    expect(await notes.getNote('a'), isNull);
    expect(await links.watchBacklinks('b').first, isEmpty);
  });
}
