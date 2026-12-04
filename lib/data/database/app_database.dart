import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Local SQLite database for NoteLink.
///
/// Schema history:
/// - v1: notes (id, title, content, created_at, updated_at).
/// - v2: synchronization metadata (device_id, sync_status, deleted_at).
/// - v3: organization metadata (is_pinned, is_favorite, is_archived, color).
/// - v4: categories, tags, note/tag links, note revisions and the activity log.
/// - v5: media attachments (images, audio, files) with content hashes.
/// - v6: in-app notification centre.
/// - v7: custom note templates.
/// - v8: links between notes.
/// - v9: optional note reminders.
@DriftDatabase(
  tables: <Type>[
    Notes,
    Categories,
    Tags,
    NoteTags,
    NoteRevisions,
    Activities,
    Attachments,
    Notifications,
    NoteTemplates,
    NoteLinks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        LazyDatabase(() async {
          final Directory directory = await getApplicationSupportDirectory();
          return NativeDatabase(
            File('${directory.path}${Platform.pathSeparator}note_link.sqlite'),
          );
        }),
      );

  /// Creates a database around an existing executor (used by tests).
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 9;

  @override
  DriftDatabaseOptions get options => const DriftDatabaseOptions(storeDateTimeAsText: true);

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
      },
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          // Version 2 introduced synchronization metadata columns.
          await m.issueCustomQuery('ALTER TABLE notes ADD COLUMN device_id TEXT');
          await m.issueCustomQuery('ALTER TABLE notes ADD COLUMN sync_status INTEGER');
          await m.issueCustomQuery('ALTER TABLE notes ADD COLUMN deleted_at TEXT');
        }
        if (from < 3) {
          // Version 3 introduced organization metadata.
          await m.addColumn(notes, notes.isPinned);
          await m.addColumn(notes, notes.isFavorite);
          await m.addColumn(notes, notes.isArchived);
          await m.addColumn(notes, notes.color);
        }
        if (from < 4) {
          // Version 4 introduced taxonomy, revisions and the activity log.
          await m.createTable(categories);
          await m.createTable(tags);
          await m.createTable(noteTags);
          await m.createTable(noteRevisions);
          await m.createTable(activities);
          await m.addColumn(notes, notes.categoryId);
        }
        if (from < 5) {
          // Version 5 introduced media attachments.
          await m.createTable(attachments);
        }
        if (from < 6) {
          // Version 6 introduced the in-app notification centre.
          await m.createTable(notifications);
        }
        if (from < 7) {
          // Version 7 introduced custom note templates.
          await m.createTable(noteTemplates);
        }
        if (from < 8) {
          // Version 8 introduced links between notes.
          await m.createTable(noteLinks);
        }
        if (from < 9) {
          // Version 9 introduced lightweight note reminders.
          await m.addColumn(notes, notes.reminderAt);
          await m.addColumn(notes, notes.reminderNotified);
        }
      },
    );
  }
}

@DataClassName('NoteRow')
class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  TextColumn get deviceId => text().nullable()();
  IntColumn get syncStatus => integer().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Pinned notes are shown in the sidebar quick access and on the dashboard.
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();

  /// Favorites are user-starred notes shown in the Favorites section.
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  /// Archived notes are hidden from the main lists but keep their content.
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Optional user-chosen card color as 0xAARRGGBB.
  IntColumn get color => integer().nullable()();

  /// Optional category (folder-like grouping) id.
  TextColumn get categoryId => text().nullable()();

  /// Optional reminder time for this note.
  DateTimeColumn get reminderAt => dateTime().nullable()();

  /// Whether the reminder notification was already shown.
  BoolColumn get reminderNotified => boolean().withDefault(const Constant(false))();

  @override
  String? get tableName => 'notes';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryRow')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get color => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'categories';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get color => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'tags';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('NoteTagRow')
class NoteTags extends Table {
  TextColumn get noteId => text()();
  TextColumn get tagId => text()();

  @override
  String? get tableName => 'note_tags';

  @override
  Set<Column> get primaryKey => {noteId, tagId};
}

@DataClassName('NoteRevisionRow')
class NoteRevisions extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime().nullable()();
  TextColumn get deviceId => text().nullable()();

  @override
  String? get tableName => 'note_revisions';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ActivityRow')
class Activities extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get entityId => text()();
  TextColumn get title => text()();
  TextColumn get detail => text().nullable()();
  TextColumn get deviceId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'activities';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AttachmentRow')
class Attachments extends Table {
  TextColumn get id => text()();

  /// image | audio | file
  TextColumn get kind => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();

  /// Size in bytes.
  IntColumn get byteSize => integer().withDefault(const Constant(0))();

  /// Content hash, used to avoid storing the same bytes twice.
  TextColumn get sha256 => text()();

  /// Path relative to the media root (content addressed).
  TextColumn get relativePath => text()();

  /// Optional thumbnail path (relative), reserved for generated previews.
  TextColumn get thumbnailPath => text().nullable()();

  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  IntColumn get durationMs => integer().nullable()();

  /// Null while the item sits in the Smart Inbox.
  TextColumn get noteId => text().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get deviceId => text().nullable()();

  @override
  String? get tableName => 'attachments';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('NotificationRow')
class Notifications extends Table {  TextColumn get id => text()();

  /// media_received | note_created | transfer | sync | device | system
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();

  /// Optional related entity (note id, attachment id, device id...).
  TextColumn get entityId => text().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'notifications';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('NoteTemplateRow')
class NoteTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Initial note title when the template is applied.
  TextColumn get title => text()();

  /// Initial note body (Markdown) when the template is applied.
  TextColumn get content => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'note_templates';

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('NoteLinkRow')
class NoteLinks extends Table {
  TextColumn get noteId => text()();
  TextColumn get linkedNoteId => text()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  String? get tableName => 'note_links';

  @override
  Set<Column> get primaryKey => {noteId, linkedNoteId};
}
