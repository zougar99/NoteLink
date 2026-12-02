import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Notes])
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
  int get schemaVersion => 2;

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

  @override
  String? get tableName => 'notes';

  @override
  Set<Column> get primaryKey => {id};
}
