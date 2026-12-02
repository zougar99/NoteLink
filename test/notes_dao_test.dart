import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';

void main() {
  late AppDatabase db;
  late NotesDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = NotesDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  Note makeNote(String id, {String title = 'Title', String content = 'Content', int updatedAt = 1000}) {
    return Note(
      id: id,
      title: title,
      content: content,
      createdAt: DateTime.fromMillisecondsSinceEpoch(500),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
      deviceId: 'test-device',
      syncStatus: SyncStatus.pending,
    );
  }

  group('NotesDao CRUD', () {
    test('save inserts and getNote reads back', () async {
      await dao.save(makeNote('a', title: 'Hello'));
      final Note? note = await dao.getNote('a');
      expect(note, isNotNull);
      expect(note!.title, 'Hello');
      expect(note.content, 'Content');
      expect(note.createdAt, DateTime.fromMillisecondsSinceEpoch(500));
      expect(note.updatedAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(note.syncStatus, SyncStatus.pending);
    });

    test('save upserts on duplicate id (no duplicates)', () async {
      await dao.save(makeNote('a', title: 'First'));
      await dao.save(makeNote('a', title: 'Second', updatedAt: 2000));
      final List<Note> all = await dao.watchAllNotes().first;
      expect(all.where((n) => n.id == 'a').length, 1);
      expect((await dao.getNote('a'))!.title, 'Second');
    });

    test('watchActiveNotes hides soft-deleted', () async {
      await dao.save(makeNote('a'));
      await dao.save(makeNote('b'));
      await dao.softDelete('a');
      final List<Note> active = await dao.watchActiveNotes().first;
      expect(active.map((n) => n.id), <String>['b']);
    });

    test('watchAllNotes includes tombstones', () async {
      await dao.save(makeNote('a'));
      await dao.softDelete('a');
      final List<Note> all = await dao.watchAllNotes().first;
      expect(all.length, 1);
      expect(all.first.isDeleted, isTrue);
    });

    test('watchActiveNotes sorts by updatedAt descending', () async {
      await dao.save(makeNote('a', updatedAt: 1000));
      await dao.save(makeNote('b', updatedAt: 3000));
      await dao.save(makeNote('c', updatedAt: 2000));
      final List<Note> active = await dao.watchActiveNotes().first;
      expect(active.map((n) => n.id).toList(), <String>['b', 'c', 'a']);
    });

    test('purge removes note permanently', () async {
      await dao.save(makeNote('a'));
      await dao.softDelete('a');
      await dao.purge('a');
      expect(await dao.getNote('a'), isNull);
    });
  });

  group('pending queue', () {
    test('getPendingNotes returns pending + failed + deleted', () async {
      await dao.save(makeNote('pending', title: 'p'));
      await dao.save(makeNote('synced', title: 's').copyWith(syncStatus: SyncStatus.synced));
      await dao.save(makeNote('failed', title: 'f'));
      await dao.markSyncFailed('failed');
      await dao.save(makeNote('deleted', title: 'd').copyWith(syncStatus: SyncStatus.synced));
      await dao.softDelete('deleted');

      final List<Note> pending = await dao.getPendingNotes();
      final Set<String> ids = pending.map((n) => n.id).toSet();
      expect(ids.contains('pending'), isTrue);
      expect(ids.contains('failed'), isTrue);
      expect(ids.contains('deleted'), isTrue);
      expect(ids.contains('synced'), isFalse);
    });

    test('markSynced clears pending', () async {
      await dao.save(makeNote('a'));
      await dao.markSynced('a');
      expect((await dao.getNote('a'))!.syncStatus, SyncStatus.synced);
      expect((await dao.getPendingNotes()).where((n) => n.id == 'a'), isEmpty);
    });

    test('markSyncFailed marks failed but keeps content', () async {
      await dao.save(makeNote('a', title: 'Keep'));
      await dao.markSyncFailed('a');
      final Note? n = await dao.getNote('a');
      expect(n!.syncStatus, SyncStatus.failed);
      expect(n.title, 'Keep');
    });

    test('offline writes are safe: failed note stays queued', () async {
      await dao.save(makeNote('a'));
      await dao.markSyncFailed('a');
      expect((await dao.getPendingNotes()).map((n) => n.id), contains('a'));
    });
  });

  test('transactions keep data consistent', () async {
    await db.transaction(() async {
      await dao.save(makeNote('a'));
      await dao.save(makeNote('b'));
    });
    expect((await dao.watchAllNotes().first).length, 2);
  });
}
