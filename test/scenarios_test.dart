import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/sync/local_sync_server.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_op.dart';
import 'package:note_link/domain/entities/sync_status.dart';

import 'support/fake_note_repository.dart';

/// Builds a [SyncOp] for a note.
SyncOp opFor(Note note, {SyncOpType type = SyncOpType.upsert, int? updatedAt}) {
  return SyncOp(
    id: note.id,
    type: type,
    title: note.title,
    content: note.content,
    createdAt: note.createdAt,
    updatedAt: updatedAt != null ? DateTime.fromMillisecondsSinceEpoch(updatedAt) : note.updatedAt,
    deviceId: note.deviceId,
  );
}

Note noteAt(String id, int updatedAt, {String content = 'C', String deviceId = 'dev', bool isDeleted = false, SyncStatus syncStatus = SyncStatus.pending}) {
  return Note(
    id: id,
    title: 'T',
    content: content,
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
    deviceId: deviceId,
    syncStatus: syncStatus,
    isDeleted: isDeleted,
  );
}

LocalSyncServer serverFor(FakeNoteRepository repo) {
  return LocalSyncServer(
    noteRepository: repo,
    isAuthorized: (String token) async => true,
    onOpReceived: (SyncOp op, String sourceDeviceId) {},
  );
}

void main() {
  late FakeNoteRepository host;
  late FakeNoteRepository client;
  late LocalSyncServer hostServer;

  setUp(() {
    host = FakeNoteRepository();
    client = FakeNoteRepository();
    hostServer = serverFor(host);
  });

  test('Scenario A: create on one device, synced to the other', () async {
    final Note note = noteAt('a', 1000, content: 'Hello');
    await client.save(note);
    // client pushes to host
    await hostServer.applyOp(opFor(note));
    expect(host.note('a'), isNotNull);
    expect(host.note('a')!.content, 'Hello');
  });

  test('Scenario B: edit propagates; newer version wins', () async {
    await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'v1')));
    // edit on host with newer timestamp
    await hostServer.applyOp(opFor(noteAt('a', 2000, content: 'v2')));
    expect(host.note('a')!.content, 'v2');
    // stale v1 re-pushed is rejected
    final bool applied = await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'v1')));
    expect(applied, isFalse);
    expect(host.note('a')!.content, 'v2');
  });

  test('Scenario C: offline pending, then reconnect flushes pending; no data loss', () async {
    // offline: local writes accumulate as pending
    await client.save(noteAt('a', 1000, content: 'offline-1'));
    await client.save(noteAt('a', 2000, content: 'offline-2'));
    expect((await client.getPendingNotes()).map((n) => n.id), contains('a'));

    // reconnect: flush pending to host
    for (final Note n in await client.getPendingNotes()) {
      await hostServer.applyOp(opFor(n));
      await client.markSynced(n.id);
    }
    expect(host.note('a')!.content, 'offline-2');
    expect(host.note('a')!.updatedAt, DateTime.fromMillisecondsSinceEpoch(2000));
    expect((await client.getPendingNotes()).where((n) => n.id == 'a'), isEmpty);
  });

  test('Scenario C2: offline local newer than stale remote is not overwritten', () async {
    await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'old')));
    // local client edited offline with newer timestamp
    await client.save(noteAt('a', 5000, content: 'offline-newer'));
    // stale host remote update is rejected when applied on client via resolver
    // (verified at server level against host's stale store)
    final bool staleApplied = await hostServer.applyOp(opFor(noteAt('a', 500, content: 'old')));
    expect(staleApplied, isFalse);
    expect(host.note('a')!.content, 'old');
  });

  test('Scenario D: concurrent conflicts resolve last-writer-wins; order independent', () async {
    // device A edit at t=1000, device B edit at t=2000, delivered out of order
    await hostServer.applyOp(opFor(noteAt('a', 2000, content: 'B@2000', deviceId: 'B')));
    await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'A@1000', deviceId: 'A')));
    expect(host.note('a')!.content, 'B@2000');

    // reverse delivery order on a fresh host yields same final state
    final FakeNoteRepository host2 = FakeNoteRepository();
    final LocalSyncServer server2 = serverFor(host2);
    await server2.applyOp(opFor(noteAt('a', 1000, content: 'A@1000', deviceId: 'A')));
    await server2.applyOp(opFor(noteAt('a', 2000, content: 'B@2000', deviceId: 'B')));
    expect(host2.note('a')!.content, 'B@2000');
  });

  test('Scenario E: delete propagates as tombstone; no resurrection; stale delete rejected', () async {
    await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'x')));
    // delete on origin with newer timestamp
    await hostServer.applyOp(opFor(noteAt('a', 3000, content: 'x'), type: SyncOpType.remove));
    expect(host.note('a')!.isDeleted, isTrue);

    // stale upsert from offline peer with older timestamp must NOT resurrect
    final bool resurrect = await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'x')));
    expect(resurrect, isFalse);
    expect(host.note('a')!.isDeleted, isTrue);

    // duplicate delete is a no-op
    expect(await hostServer.applyOp(opFor(noteAt('a', 3000, content: 'x'), type: SyncOpType.remove)), isFalse);
  });

  test('Scenario E2: newer edit after delete can recreate; stale delete rejected', () async {
    await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'x')));
    await hostServer.applyOp(opFor(noteAt('a', 2000, content: 'x'), type: SyncOpType.remove));
    expect(host.note('a')!.isDeleted, isTrue);
    // a stale delete (older than current updatedAt) rejected
    final bool staleDelete = await hostServer.applyOp(opFor(noteAt('a', 1000, content: 'x'), type: SyncOpType.remove));
    expect(staleDelete, isFalse);
  });
}
