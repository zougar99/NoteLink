import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/media.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/features/search/search_screen.dart';

void main() {
  Note note(String id, String title, String content, {bool deleted = false}) {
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

  test('searchNotes matches titles and bodies, ignoring deleted notes', () {
    final List<Note> notes = <Note>[
      note('a', 'Shopping', 'milk and eggs'),
      note('b', 'Meeting', 'discuss the shopping budget'),
      note('c', 'Other', 'nothing here'),
      note('d', 'Shopping', 'deleted copy', deleted: true),
    ];
    final List<Note> matches = searchNotes(notes, 'SHOPPING');
    expect(matches.map((Note n) => n.id).toSet(), <String>{'a', 'b'});
    expect(searchNotes(notes, 'milk').single.id, 'a');
    expect(searchNotes(notes, ''), isEmpty);
  });

  test('searchMedia matches filenames', () {
    MediaItem item(String id, String name) => MediaItem(
          id: id,
          kind: MediaKind.file,
          fileName: name,
          mimeType: 'application/pdf',
          byteSize: 10,
          sha256: 'sha-$id',
          relativePath: 'file/$id',
          absolutePath: '/tmp/$id',
          createdAt: DateTime.now(),
        );
    final List<MediaItem> items = <MediaItem>[
      item('1', 'Invoice-2026.pdf'),
      item('2', 'notes.txt'),
    ];
    expect(searchMedia(items, 'invoice').single.id, '1');
    expect(searchMedia(items, 'nope'), isEmpty);
  });
}
