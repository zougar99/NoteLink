import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/entities/sync_status.dart';

import 'support/fake_note_repository.dart';

void main() {
  late FakeNoteRepository repo;
  late LocalSyncServer server;

  LocalSyncServer buildServer({Future<bool> Function(String token)? isAuthorized}) {
    return LocalSyncServer(
      noteRepository: repo,
      isAuthorized: isAuthorized ?? ((String token) async => token == 'secret-token'),
      onOpReceived: (SyncOp op, String sourceDeviceId) {},
    );
  }

  setUp(() {
    repo = FakeNoteRepository();
    server = buildServer();
  });

  group('LocalSyncServer.applyOp', () {
    test('applies upsert for unknown note', () async {
      final bool applied = await server.applyOp(
        SyncOp(
          id: 'x',
          type: SyncOpType.upsert,
          title: 'T',
          content: 'C',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
          deviceId: 'dev',
        ),
      );
      expect(applied, isTrue);
      expect(repo.note('x')!.syncStatus, SyncStatus.synced);
    });

    test('rejects stale upsert (older than existing)', () async {
      await server.applyOp(
        SyncOp(
          id: 'x',
          type: SyncOpType.upsert,
          title: 'New',
          content: 'C',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(3000),
          deviceId: 'dev',
        ),
      );
      final bool applied = await server.applyOp(
        SyncOp(
          id: 'x',
          type: SyncOpType.upsert,
          title: 'Old',
          content: 'C',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
          deviceId: 'dev',
        ),
      );
      expect(applied, isFalse);
      expect(repo.note('x')!.title, 'New');
    });

    test('duplicate upsert with identical timestamp is accepted idempotently', () async {
      final SyncOp op = SyncOp(
        id: 'x',
        type: SyncOpType.upsert,
        title: 'Same',
        content: 'C',
        createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
        deviceId: 'dev',
      );
      await server.applyOp(op);
      final bool second = await server.applyOp(op);
      expect(second, isTrue);
      expect(repo.activeNotes.length, 1);
    });

    test('remove soft-deletes existing note', () async {
      await server.applyOp(
        SyncOp(
          id: 'x',
          type: SyncOpType.upsert,
          title: 'T',
          content: 'C',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
          deviceId: 'dev',
        ),
      );
      final bool removed = await server.applyOp(
        SyncOp(
          id: 'x',
          type: SyncOpType.remove,
          title: 'T',
          content: 'C',
          createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(2000),
          deviceId: 'dev',
        ),
      );
      expect(removed, isTrue);
      expect(repo.note('x')!.isDeleted, isTrue);
    });

    test('remove unknown note is a no-op', () async {
      final bool removed = await server.applyOp(
        SyncOp(
          id: 'nope',
          type: SyncOpType.remove,
          title: '',
          content: '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          deviceId: 'dev',
        ),
      );
      expect(removed, isFalse);
    });
  });

  group('auth', () {
    test('isAuthorized rejects invalid token', () async {
      final LocalSyncServer s = buildServer();
      expect(await s.isAuthorized('wrong'), isFalse);
      expect(await s.isAuthorized('secret-token'), isTrue);
    });
  });
}
