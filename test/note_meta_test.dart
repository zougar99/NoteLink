import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/app_repository_impl.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/organization.dart';
import 'package:note_link/domain/entities/sync_status.dart';

void main() {
  late AppDatabase db;
  late NoteMetaDao meta;
  late NotesDao notes;
  late AppRepositoryImpl repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    meta = NoteMetaDao(db);
    notes = NotesDao(db);
    repository = AppRepositoryImpl(database: db, dao: notes, meta: meta);
  });

  tearDown(() async {
    await db.close();
  });

  Note note({
    String id = 'note-1',
    String title = 'Title',
    String content = 'Body',
    String? categoryId,
    bool isDeleted = false,
  }) {
    final DateTime now = DateTime.now();
    return Note(
      id: id,
      title: title,
      content: content,
      createdAt: now,
      updatedAt: now,
      deviceId: 'device',
      syncStatus: SyncStatus.pending,
      categoryId: categoryId,
      isDeleted: isDeleted,
    );
  }

  group('tags', () {
    test('create, assign and count', () async {
      final Tag tag = await meta.createTag('work', color: 0xFFE5484D);
      await notes.save(note());
      await meta.setTagsForNote('note-1', <String>[tag.id]);

      final List<Tag> tags = await meta.watchTagsWithCount().first;
      expect(tags, hasLength(1));
      expect(tags.first.name, 'work');
      expect(tags.first.color, 0xFFE5484D);
      expect(tags.first.noteCount, 1);

      final List<Tag> forNote = await meta.watchTagsForNote('note-1').first;
      expect(forNote.single.id, tag.id);
    });

    test('deleting a tag removes its links but keeps notes', () async {
      final Tag tag = await meta.createTag('temp');
      await notes.save(note());
      await meta.setTagsForNote('note-1', <String>[tag.id]);
      await meta.deleteTag(tag.id);

      expect(await meta.watchTagsForNote('note-1').first, isEmpty);
      expect(await meta.watchTagsWithCount().first, isEmpty);
      expect(await notes.getNote('note-1'), isNotNull);
    });

    test('rename keeps the link', () async {
      final Tag tag = await meta.createTag('old');
      await meta.renameTag(tag.id, 'new');
      final List<Tag> tags = await meta.watchTagsWithCount().first;
      expect(tags.single.name, 'new');
    });

    test('setTagNamesForNote creates missing tags and links them by name', () async {
      await notes.save(note());
      await meta.setTagNamesForNote('note-1', <String>['work', 'urgent', 'Work']);
      final List<Tag> forNote = await meta.watchTagsForNote('note-1').first;
      expect(forNote.map((Tag tag) => tag.name).toSet(), <String>{'work', 'urgent'});
      final List<Tag> all = await meta.getTags();
      expect(all.map((Tag tag) => tag.name).toSet(), <String>{'work', 'urgent'});

      // Applying again with one name keeps the existing tag rows (case-insensitive).
      await meta.setTagNamesForNote('note-1', <String>['work']);
      expect(await meta.getTags(), hasLength(2));
      expect((await meta.watchTagsForNote('note-1').first).single.name, 'work');
    });
  });

  group('categories', () {
    test('create, assign and count notes', () async {
      final Category category = await meta.createCategory('Projects', color: 0xFF4C8DFF);
      await notes.save(note(categoryId: category.id));

      final List<Category> categories = await meta.watchCategoriesWithCount().first;
      expect(categories.single.name, 'Projects');
      expect(categories.single.noteCount, 1);
    });

    test('deleting a category clears the note reference', () async {
      final Category category = await meta.createCategory('Projects');
      await notes.save(note(categoryId: category.id));
      await meta.deleteCategory(category.id);

      final Note? stored = await notes.getNote('note-1');
      expect(stored?.categoryId, isNull);
      expect(await meta.watchCategoriesWithCount().first, isEmpty);
    });
  });

  group('revisions', () {
    test('identical content is never stored twice', () async {
      await meta.recordRevision(noteId: 'n', title: 't', content: 'same', occurredAt: DateTime.now());
      await meta.recordRevision(noteId: 'n', title: 't', content: 'same', occurredAt: DateTime.now());
      expect(await meta.getRevisions('n'), hasLength(1));
    });

    test('non-forced revisions are throttled, forced ones are kept', () async {
      final DateTime now = DateTime.now();
      await meta.recordRevision(noteId: 'n', title: 't', content: 'v1', occurredAt: now);
      await meta.recordRevision(noteId: 'n', title: 't', content: 'v2', occurredAt: now.add(const Duration(seconds: 30)));
      expect(await meta.getRevisions('n'), hasLength(1));

      await meta.recordRevision(
        noteId: 'n',
        title: 't',
        content: 'v3',
        occurredAt: now.add(const Duration(seconds: 45)),
        force: true,
      );
      expect(await meta.getRevisions('n'), hasLength(2));
    });

    test('repository keeps the previous version when a note changes', () async {
      await repository.save(note(content: 'first'));
      await repository.save(note(content: 'second'));

      final List<NoteRevision> revisions = await meta.getRevisions('note-1');
      expect(revisions, hasLength(1));
      expect(revisions.single.content, 'first');
    });
  });

  group('activity', () {
    test('records note creation and edits', () async {
      await repository.save(note());
      List<ActivityEvent> events = await meta.watchActivities().first;
      expect(events, hasLength(1));
      expect(events.single.type, ActivityType.noteCreated);

      await repository.save(note(content: 'changed'));
      events = await meta.watchActivities().first;
      expect(events.first.type, ActivityType.noteEdited);
      expect(events, hasLength(2));
    });

    test('different actions append events, clearing empties the log', () async {
      await repository.save(note());
      await repository.setArchived('note-1', true);
      await repository.softDelete('note-1');
      final List<ActivityEvent> events = await meta.watchActivities().first;
      expect(events.length, greaterThanOrEqualTo(3));
      expect(events.map((ActivityEvent e) => e.type), contains(ActivityType.noteDeleted));

      await meta.clearActivities();
      expect(await meta.watchActivities().first, isEmpty);
    });
  });
}
