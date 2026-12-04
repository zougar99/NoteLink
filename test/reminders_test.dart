import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/dao/notes_dao.dart';
import 'package:note_link/data/database/app_database.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';

void main() {
  late AppDatabase db;
  late NotesDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = NotesDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  Note note(String id) {
    final DateTime now = DateTime.now();
    return Note(
      id: id,
      title: 'Reminder $id',
      content: 'body',
      createdAt: now,
      updatedAt: now,
      deviceId: 'device',
      syncStatus: SyncStatus.synced,
    );
  }

  test('setting and clearing a reminder is persisted', () async {
    await dao.save(note('a'));
    final DateTime at = DateTime.now().add(const Duration(hours: 2));
    await dao.setReminder('a', at);

    Note? stored = await dao.getNote('a');
    expect(stored?.reminderAt, isNotNull);
    expect(stored!.reminderAt!.difference(at).inSeconds.abs(), lessThan(2));
    expect(stored.reminderNotified, isFalse);

    await dao.setReminder('a', null);
    stored = await dao.getNote('a');
    expect(stored?.reminderAt, isNull);
  });

  test('only past, unnotified reminders are due', () async {
    await dao.save(note('past'));
    await dao.save(note('future'));
    await dao.save(note('notified'));
    final DateTime now = DateTime.now();
    await dao.setReminder('past', now.subtract(const Duration(minutes: 5)));
    await dao.setReminder('future', now.add(const Duration(hours: 1)));
    await dao.setReminder('notified', now.subtract(const Duration(minutes: 5)));
    await dao.markReminderNotified('notified');

    final List<Note> due = await dao.getDueReminders(now);
    expect(due.map((Note n) => n.id), <String>['past']);
  });

  test('upcoming reminders are ordered by time', () async {
    await dao.save(note('late'));
    await dao.save(note('soon'));
    final DateTime now = DateTime.now();
    await dao.setReminder('late', now.add(const Duration(hours: 5)));
    await dao.setReminder('soon', now.add(const Duration(hours: 1)));

    final List<Note> upcoming = await dao.watchUpcomingReminders().first;
    expect(upcoming.map((Note n) => n.id), <String>['soon', 'late']);
  });
}
