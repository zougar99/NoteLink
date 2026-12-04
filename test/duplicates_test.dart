import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/features/notes/duplicate_notes.dart';

void main() {
  Note note(String id, String content, {bool deleted = false, String title = ''}) {
    final DateTime now = DateTime.now();
    return Note(
      id: id,
      title: title,
      content: content,
      createdAt: now,
      updatedAt: now,
      deviceId: 'device',
      syncStatus: SyncStatus.synced,
      isDeleted: deleted,
    );
  }

  test('groups notes with identical text ignoring case and whitespace', () {
    final List<List<Note>> groups = groupDuplicateNotes(<Note>[
      note('a', 'Hello   World'),
      note('b', 'hello world\n'),
      note('c', 'something else'),
      note('d', 'Hello World', deleted: true),
    ]);
    expect(groups, hasLength(1));
    expect(groups.single.map((Note n) => n.id).toSet(), <String>{'a', 'b'});
  });

  test('empty and single notes are not duplicates', () {
    expect(
      groupDuplicateNotes(<Note>[
        note('a', ''),
        note('b', '   '),
        note('c', 'unique text'),
      ]),
      isEmpty,
    );
  });

  test('largest duplicate groups come first', () {
    final List<List<Note>> groups = groupDuplicateNotes(<Note>[
      note('a', 'same one'),
      note('b', 'same one'),
      note('c', 'same two'),
      note('d', 'same two'),
      note('e', 'same two'),
    ]);
    expect(groups, hasLength(2));
    expect(groups.first, hasLength(3));
    expect(groups.last, hasLength(2));
  });
}
