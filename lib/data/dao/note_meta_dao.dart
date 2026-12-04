import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/organization.dart';
import '../database/app_database.dart';

/// Persistence for categories, tags, note revisions and the activity timeline.
///
/// Counts are computed with SQL joins so the UI can show live numbers without
/// loading every note. Revisions are deduplicated and trimmed; activity events
/// are throttled so autosave does not flood the timeline.
class NoteMetaDao {
  NoteMetaDao(this.database);

  final AppDatabase database;

  static const Uuid _uuid = Uuid();

  // ---------------------------------------------------------------------------
  // Tags
  // ---------------------------------------------------------------------------

  Stream<List<Tag>> watchTagsWithCount() {
    return database
        .customSelect(
          'SELECT t.id AS id, t.name AS name, t.color AS color, t.created_at AS created_at, '
          'COUNT(n.id) AS note_count '
          'FROM tags t '
          'LEFT JOIN note_tags nt ON nt.tag_id = t.id '
          'LEFT JOIN notes n ON n.id = nt.note_id AND n.deleted_at IS NULL '
          'GROUP BY t.id '
          'ORDER BY t.name COLLATE NOCASE ASC',
          readsFrom: <ResultSetImplementation<dynamic, dynamic>>{
            database.tags,
            database.noteTags,
            database.notes,
          },
        )
        .watch()
        .map((List<QueryRow> rows) => rows.map(_tagFromRow).toList(growable: false));
  }

  Tag _tagFromRow(QueryRow row) {
    final String? created = row.readNullable<String>('created_at');
    return Tag(
      id: row.read<String>('id'),
      name: row.read<String>('name'),
      color: row.readNullable<int>('color'),
      createdAt: created == null ? DateTime.now() : (DateTime.tryParse(created) ?? DateTime.now()),
      noteCount: row.read<int>('note_count'),
    );
  }

  Future<List<Tag>> getTags() async {
    final List<TagRow> rows =
        await (database.select(database.tags)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    return rows
        .map((TagRow row) => Tag(
              id: row.id,
              name: row.name,
              color: row.color,
              createdAt: row.createdAt ?? DateTime.now(),
            ))
        .toList(growable: false);
  }

  Future<Tag> createTag(String name, {int? color}) async {
    final Tag tag = Tag(
      id: _uuid.v4(),
      name: name.trim(),
      color: color,
      createdAt: DateTime.now(),
    );
    await database.into(database.tags).insert(
          TagsCompanion.insert(
            id: tag.id,
            name: tag.name,
            color: Value<int?>(tag.color),
            createdAt: Value<DateTime?>(tag.createdAt),
          ),
        );
    return tag;
  }

  Future<void> renameTag(String id, String name) {
    return (database.update(database.tags)..where((t) => t.id.equals(id)))
        .write(TagsCompanion(name: Value<String>(name.trim())));
  }

  Future<void> setTagColor(String id, int? color) {
    return (database.update(database.tags)..where((t) => t.id.equals(id)))
        .write(TagsCompanion(color: Value<int?>(color)));
  }

  Future<void> deleteTag(String id) {
    return database.transaction(() async {
      await (database.delete(database.noteTags)..where((l) => l.tagId.equals(id))).go();
      await (database.delete(database.tags)..where((t) => t.id.equals(id))).go();
    });
  }

  Stream<List<Tag>> watchTagsForNote(String noteId) {
    final query = database.select(database.tags).join(<Join<HasResultSet, dynamic>>[
      innerJoin(database.noteTags, database.noteTags.tagId.equalsExp(database.tags.id)),
    ])
      ..where(database.noteTags.noteId.equals(noteId));
    return query.watch().map((List<TypedResult> rows) {
      return rows.map((row) {
        final TagRow tag = row.readTable(database.tags);
        return Tag(
          id: tag.id,
          name: tag.name,
          color: tag.color,
          createdAt: tag.createdAt ?? DateTime.now(),
        );
      }).toList(growable: false);
    });
  }

  Future<void> setTagsForNote(String noteId, Iterable<String> tagIds) {
    return database.transaction(() async {
      await (database.delete(database.noteTags)..where((l) => l.noteId.equals(noteId))).go();
      for (final String tagId in tagIds.toSet()) {
        await database.into(database.noteTags).insert(
              NoteTagsCompanion.insert(noteId: noteId, tagId: tagId),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });
  }

  /// Replaces the note's tags using tag *names*, creating missing tags.
  ///
  /// Used by synchronization, where tags travel as names so both devices end up
  /// with equivalent labels even if their ids differ.
  Future<void> setTagNamesForNote(String noteId, Iterable<String> names) async {
    final List<Tag> known = List<Tag>.of(await getTags());
    final List<String> wanted = names
        .map((String name) => name.trim())
        .where((String name) => name.isNotEmpty && name.length <= 50)
        .toSet()
        .take(30)
        .toList(growable: false);
    final List<String> ids = <String>[];
    for (final String name in wanted) {
      Tag? match;
      for (final Tag tag in known) {
        if (tag.name.toLowerCase() == name.toLowerCase()) {
          match = tag;
          break;
        }
      }
      if (match == null) {
        match = await createTag(name);
        known.add(match);
      }
      ids.add(match.id);
    }
    await setTagsForNote(noteId, ids);
  }

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------

  Stream<List<Category>> watchCategoriesWithCount() {
    return database
        .customSelect(
          'SELECT c.id AS id, c.name AS name, c.color AS color, c.sort_order AS sort_order, '
          'c.created_at AS created_at, COUNT(n.id) AS note_count '
          'FROM categories c '
          'LEFT JOIN notes n ON n.category_id = c.id AND n.deleted_at IS NULL '
          'GROUP BY c.id '
          'ORDER BY c.sort_order ASC, c.name COLLATE NOCASE ASC',
          readsFrom: <ResultSetImplementation<dynamic, dynamic>>{
            database.categories,
            database.notes,
          },
        )
        .watch()
        .map((List<QueryRow> rows) => rows.map(_categoryFromRow).toList(growable: false));
  }

  Category _categoryFromRow(QueryRow row) {
    final String? created = row.readNullable<String>('created_at');
    return Category(
      id: row.read<String>('id'),
      name: row.read<String>('name'),
      color: row.readNullable<int>('color'),
      sortOrder: row.read<int>('sort_order'),
      createdAt: created == null ? DateTime.now() : (DateTime.tryParse(created) ?? DateTime.now()),
      noteCount: row.read<int>('note_count'),
    );
  }

  Future<Category> createCategory(String name, {int? color}) async {
    final Category category = Category(
      id: _uuid.v4(),
      name: name.trim(),
      color: color,
      createdAt: DateTime.now(),
    );
    await database.into(database.categories).insert(
          CategoriesCompanion.insert(
            id: category.id,
            name: category.name,
            color: Value<int?>(category.color),
            createdAt: Value<DateTime?>(category.createdAt),
          ),
        );
    return category;
  }

  Future<void> renameCategory(String id, String name) {
    return (database.update(database.categories)..where((c) => c.id.equals(id)))
        .write(CategoriesCompanion(name: Value<String>(name.trim())));
  }

  Future<void> setCategoryColor(String id, int? color) {
    return (database.update(database.categories)..where((c) => c.id.equals(id)))
        .write(CategoriesCompanion(color: Value<int?>(color)));
  }

  Future<void> deleteCategory(String id) {
    return database.transaction(() async {
      await (database.update(database.notes)..where((n) => n.categoryId.equals(id)))
          .write(const NotesCompanion(categoryId: Value<String?>(null)));
      await (database.delete(database.categories)..where((c) => c.id.equals(id))).go();
    });
  }

  // ---------------------------------------------------------------------------
  // Revisions
  // ---------------------------------------------------------------------------

  Stream<List<NoteRevision>> watchRevisions(String noteId) {
    final query = database.select(database.noteRevisions)
      ..where((r) => r.noteId.equals(noteId))
      ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]);
    return query.watch().map(
          (List<NoteRevisionRow> rows) => rows.map(_revision).toList(growable: false),
        );
  }

  Future<List<NoteRevision>> getRevisions(String noteId) async {
    final List<NoteRevisionRow> rows = await (database.select(database.noteRevisions)
          ..where((r) => r.noteId.equals(noteId))
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
        .get();
    return rows.map(_revision).toList(growable: false);
  }

  NoteRevision _revision(NoteRevisionRow row) {
    return NoteRevision(
      id: row.id,
      noteId: row.noteId,
      title: row.title,
      content: row.content,
      createdAt: row.createdAt ?? DateTime.now(),
    );
  }

  /// Stores a revision of the given content. Identical content is never stored
  /// twice and non-forced revisions are throttled to one every two minutes.
  Future<void> recordRevision({
    required String noteId,
    required String title,
    required String content,
    required DateTime occurredAt,
    bool force = false,
  }) async {
    final NoteRevisionRow? last = await (database.select(database.noteRevisions)
          ..where((r) => r.noteId.equals(noteId))
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    if (last != null) {
      if (last.title == title && last.content == content) {
        return;
      }
      final DateTime lastAt = last.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      if (!force && occurredAt.difference(lastAt).inMinutes < 2) {
        return;
      }
    }
    await database.into(database.noteRevisions).insert(
          NoteRevisionsCompanion.insert(
            id: _uuid.v4(),
            noteId: noteId,
            title: title,
            content: content,
            createdAt: Value<DateTime?>(occurredAt),
          ),
        );
    await _trimRevisions(noteId);
  }

  Future<void> _trimRevisions(String noteId) async {
    final List<NoteRevisionRow> rows = await (database.select(database.noteRevisions)
          ..where((r) => r.noteId.equals(noteId))
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
        .get();
    if (rows.length <= 30) {
      return;
    }
    final List<String> stale = rows.skip(30).map((NoteRevisionRow row) => row.id).toList();
    await (database.delete(database.noteRevisions)..where((r) => r.id.isIn(stale))).go();
  }

  Future<void> deleteRevision(String id) {
    return (database.delete(database.noteRevisions)..where((r) => r.id.equals(id))).go();
  }

  // ---------------------------------------------------------------------------
  // Activity
  // ---------------------------------------------------------------------------

  Stream<List<ActivityEvent>> watchActivities({int limit = 300}) {
    final query = database.select(database.activities)
      ..orderBy([(a) => OrderingTerm.desc(a.createdAt)])
      ..limit(limit);
    return query.watch().map(
          (List<ActivityRow> rows) => rows.map(_activity).toList(growable: false),
        );
  }

  ActivityEvent _activity(ActivityRow row) {
    return ActivityEvent(
      id: row.id,
      type: ActivityType.fromKey(row.type),
      entityId: row.entityId,
      title: row.title,
      detail: row.detail,
      createdAt: row.createdAt ?? DateTime.now(),
    );
  }

  /// Records an activity event. Repeated "note edited" events for the same note
  /// are collapsed to one every five minutes.
  Future<void> recordActivity({
    required ActivityType type,
    required String entityId,
    required String title,
    String? detail,
    String? deviceId,
  }) async {
    final DateTime now = DateTime.now();
    if (type == ActivityType.noteEdited) {
      final ActivityRow? last = await (database.select(database.activities)
            ..where((a) => a.entityId.equals(entityId) & a.type.equals(type.key))
            ..orderBy([(a) => OrderingTerm.desc(a.createdAt)])
            ..limit(1))
          .getSingleOrNull();
      if (last != null && now.difference(last.createdAt ?? now).inMinutes < 5) {
        return;
      }
    }
    await database.into(database.activities).insert(
          ActivitiesCompanion.insert(
            id: _uuid.v4(),
            type: type.key,
            entityId: entityId,
            title: title,
            detail: Value<String?>(detail),
            deviceId: Value<String?>(deviceId),
            createdAt: Value<DateTime?>(now),
          ),
        );
  }

  Future<void> clearActivities() async {
    await database.delete(database.activities).go();
  }

  /// Removes every tag link and revision that belongs to a purged note.
  Future<void> deleteMetaForNote(String noteId) {
    return database.transaction(() async {
      await (database.delete(database.noteTags)..where((l) => l.noteId.equals(noteId))).go();
      await (database.delete(database.noteRevisions)..where((r) => r.noteId.equals(noteId))).go();
    });
  }
}
