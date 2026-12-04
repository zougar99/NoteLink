import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/attachments_dao.dart';
import 'package:note_link/data/dao/note_meta_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/data/repositories/media_repository.dart';
import 'package:note_link/data/storage/media_store.dart';
import 'package:note_link/domain/entities/media.dart';
import 'package:note_link/domain/entities/organization.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late AppDatabase db;
  late MediaStore store;
  late AttachmentsDao dao;
  late NoteMetaDao meta;
  late MediaRepository repository;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('notelink_media_test');
    db = AppDatabase.forTesting(NativeDatabase.memory());
    store = MediaStore(root: temp);
    dao = AttachmentsDao(db, store);
    meta = NoteMetaDao(db);
    repository = MediaRepository(dao: dao, store: store, meta: meta);
  });

  tearDown(() async {
    await db.close();
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  Future<File> sourceFile(String name, String content) async {
    final File file = File(p.join(temp.path, 'incoming', name));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
    return file;
  }

  test('import copies bytes into the store and records the item', () async {
    final File a = await sourceFile('note.txt', 'hello world');
    final MediaItem item = await repository.importFile(a);

    expect(item.kind, MediaKind.file);
    expect(item.fileName, 'note.txt');
    expect(item.byteSize, greaterThan(0));
    expect(File(item.absolutePath).existsSync(), isTrue);
    expect(item.relativePath.startsWith('file/'), isTrue);

    final List<MediaItem> all = await dao.watch().first;
    expect(all, hasLength(1));
    expect(all.single.id, item.id);
  });

  test('identical content is stored once', () async {
    final File a = await sourceFile('a.txt', 'same bytes');
    final File b = await sourceFile('b.txt', 'same bytes');
    final MediaItem first = await repository.importFile(a);
    final MediaItem second = await repository.importFile(b);

    expect(second.id, first.id);
    expect(await dao.watch().first, hasLength(1));
    expect(File(first.absolutePath).existsSync(), isTrue);
  });

  test('images are classified by extension', () async {
    final File png = File(p.join(temp.path, 'incoming', 'pixel.png'));
    await png.parent.create(recursive: true);
    // Minimal valid 1x1 PNG bytes.
    await png.writeAsBytes(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);
    final MediaItem item = await repository.importFile(png);
    expect(item.kind, MediaKind.image);
    expect(item.mimeType, 'image/png');
    expect(item.relativePath.startsWith('image/'), isTrue);
  });

  test('items start in the inbox and can be filed into a note', () async {
    final File a = await sourceFile('a.txt', 'content');
    final MediaItem item = await repository.importFile(a);

    expect((await dao.watch(unfiled: true).first).single.id, item.id);

    await repository.setNote(item, 'note-1');
    expect(await dao.watch(unfiled: true).first, isEmpty);
    expect((await dao.watchForNote('note-1').first).single.id, item.id);
  });

  test('removing keeps the bytes until purge', () async {
    final File a = await sourceFile('a.txt', 'content');
    final MediaItem item = await repository.importFile(a);
    final File stored = File(item.absolutePath);
    expect(stored.existsSync(), isTrue);

    await repository.delete(item);
    expect(await dao.watch().first, isEmpty);
    expect(stored.existsSync(), isTrue);

    await repository.restore(item);
    expect(await dao.watch().first, hasLength(1));

    await repository.delete(item);
    await repository.deletePermanently(item);
    expect(await dao.watch().first, isEmpty);
    expect(stored.existsSync(), isFalse);
  });

  test('imports are recorded in the activity timeline', () async {
    final File a = await sourceFile('a.txt', 'content');
    await repository.importFile(a);
    final List<ActivityEvent> events = await meta.watchActivities().first;
    expect(events.single.type, ActivityType.mediaImported);
  });
}
