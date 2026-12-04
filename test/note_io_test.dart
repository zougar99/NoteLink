import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/note.dart';
import 'package:note_link/domain/entities/sync_status.dart';
import 'package:note_link/services/note_io_service.dart';

void main() {
  Note note(String title, String content) {
    final DateTime now = DateTime.now();
    return Note(
      id: 'n',
      title: title,
      content: content,
      createdAt: now,
      updatedAt: now,
      deviceId: 'device',
      syncStatus: SyncStatus.synced,
    );
  }

  test('noteToMarkdown writes a heading and trims trailing space', () {
    final String markdown = noteToMarkdown(note('My note', 'Body\n\n'));
    expect(markdown, startsWith('# My note'));
    expect(markdown, contains('Body'));
    expect(markdown.endsWith('\n'), isTrue);
  });

  test('noteToPlainText handles empty content', () {
    expect(noteToPlainText(note('Title', '')), 'Title\n');
    expect(noteToPlainText(note('Title', 'Body')), 'Title\n\nBody\n');
  });

  test('parseNoteFile takes the heading as title and keeps the body', () {
    final ({String content, String title}) parsed = parseNoteFile(
      '\n# Shared note\n\nFirst line\n- item\n',
      fallbackTitle: 'file',
    );
    expect(parsed.title, 'Shared note');
    expect(parsed.content, 'First line\n- item');
  });

  test('parseNoteFile falls back to the filename when there is no heading', () {
    final ({String content, String title}) parsed = parseNoteFile(
      'Just some text\nmore',
      fallbackTitle: 'from-file',
    );
    expect(parsed.title, 'from-file');
    expect(parsed.content, 'Just some text\nmore');
  });

  test('notesToMarkdownBundle separates notes with a rule', () {
    final String bundle = notesToMarkdownBundle(<Note>[
      note('One', 'a'),
      note('Two', 'b'),
    ]);
    expect(bundle, contains('# One'));
    expect(bundle, contains('# Two'));
    expect(bundle, contains('\n---\n'));
  });

  test('safeFileName strips invalid characters and caps the length', () {
    expect(safeFileName('A/B: C?'), 'A_B_ C_.md');
    expect(safeFileName(''), 'note.md');
    expect(safeFileName('x' * 100).length, lessThanOrEqualTo(63));
  });
}
