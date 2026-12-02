import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/core/constants.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/services/backup_service.dart';

void main() {
  late BackupService service;

  setUp(() => service = BackupService());

  Note makeNote(String id) {
    return Note(
      id: id,
      title: 'Note $id',
      content: 'Body $id',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(2000),
      deviceId: 'device',
      syncStatus: SyncStatus.synced,
    );
  }

  test('export/import roundtrip preserves notes', () {
    final List<Note> notes = <Note>[makeNote('a'), makeNote('b')];
    final String json = service.exportNotes(notes);
    final List<Note> restored = service.importNotes(json);
    expect(restored.length, 2);
    expect(restored.map((n) => n.id).toSet(), <String>{'a', 'b'});
    expect(restored.first.title, 'Note a');
    expect(restored.first.content, 'Body a');
    expect(restored.first.createdAt, DateTime.fromMillisecondsSinceEpoch(1000));
    expect(restored.first.updatedAt, DateTime.fromMillisecondsSinceEpoch(2000));
  });

  test('exported payload uses backup format version', () {
    final String json = service.exportNotes(<Note>[makeNote('a')]);
    expect(json.contains('"version":${AppConstants.backupFormatVersion}'), isTrue);
  });

  test('import skips notes without ids', () {
    final String json = '{"format":"note_link_backup","version":1,"notes":[{"id":"","title":"x","content":"y","created_at":0,"updated_at":0,"device_id":"","sync_status":1}]}';
    expect(service.importNotes(json), isEmpty);
  });

  test('import rejects newer backup versions', () {
    final String json = '{"format":"note_link_backup","version":999,"notes":[]}';
    expect(() => service.importNotes(json), throwsA(isA<FormatException>()));
  });

  test('restoring then re-exporting is stable', () {
    final String first = service.exportNotes(<Note>[makeNote('a')]);
    final List<Note> restored = service.importNotes(first);
    final String second = service.exportNotes(restored);
    expect(service.importNotes(second).length, 1);
  });
}
