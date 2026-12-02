import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/data/sync/sync_engine.dart';

Note note({
  String id = 'n1',
  String title = 'Title',
  String content = 'Content',
  DateTime? createdAt,
  DateTime? updatedAt,
  String deviceId = 'device-a',
  SyncStatus syncStatus = SyncStatus.synced,
  bool isDeleted = false,
}) {
  return Note(
    id: id,
    title: title,
    content: content,
    createdAt: createdAt ?? DateTime.fromMillisecondsSinceEpoch(1000),
    updatedAt: updatedAt ?? DateTime.fromMillisecondsSinceEpoch(1000),
    deviceId: deviceId,
    syncStatus: syncStatus,
    isDeleted: isDeleted,
  );
}

SyncOp op({
  String id = 'n1',
  SyncOpType type = SyncOpType.upsert,
  String title = 'Title',
  String content = 'Content',
  int createdAt = 1000,
  int updatedAt = 1000,
  String deviceId = 'device-a',
}) {
  return SyncOp(
    id: id,
    type: type,
    title: title,
    content: content,
    createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
    deviceId: deviceId,
  );
}

void main() {
  group('SyncConflictResolver', () {
    test('applies incoming note when no local copy exists', () {
      final SyncApplyResult result = SyncConflictResolver.resolve(null, op(title: 'Remote'));
      expect(result.applied, isTrue);
      expect(result.note.title, 'Remote');
      expect(result.note.syncStatus, SyncStatus.synced);
    });

    test('newer incoming overwrites older local (last writer wins)', () {
      final Note local = note(updatedAt: DateTime.fromMillisecondsSinceEpoch(1000));
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(content: 'Newer', updatedAt: 2000),
      );
      expect(result.applied, isTrue);
      expect(result.note.content, 'Newer');
      expect(result.note.updatedAt, DateTime.fromMillisecondsSinceEpoch(2000));
    });

    test('older incoming never overwrites newer local', () {
      final Note local = note(content: 'Keep', updatedAt: DateTime.fromMillisecondsSinceEpoch(3000));
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(content: 'Stale', updatedAt: 1000),
      );
      expect(result.note.content, 'Keep');
      expect(result.note.updatedAt, DateTime.fromMillisecondsSinceEpoch(3000));
    });

    test('equal timestamps are idempotent and do not clobber', () {
      final Note local = note(content: 'A', updatedAt: DateTime.fromMillisecondsSinceEpoch(1000));
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(content: 'B', updatedAt: 1000),
      );
      expect(result.note.content, 'A');
    });

    test('remove tombstone marks deleted', () {
      final Note local = note();
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(type: SyncOpType.remove, updatedAt: 2000),
      );
      expect(result.applied, isTrue);
      expect(result.note.isDeleted, isTrue);
    });

    test('duplicate remove when already deleted is a no-op', () {
      final Note local = note(isDeleted: true);
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(type: SyncOpType.remove, updatedAt: 2000),
      );
      expect(result.applied, isFalse);
    });

    test('offline pending local with newer timestamp wins over stale remote', () {
      final Note local = note(
        content: 'Offline edit',
        updatedAt: DateTime.fromMillisecondsSinceEpoch(5000),
        syncStatus: SyncStatus.pending,
      );
      final SyncApplyResult result = SyncConflictResolver.resolve(
        local,
        op(content: 'Old remote', updatedAt: 1000),
      );
      expect(result.note.content, 'Offline edit');
    });
  });
}
