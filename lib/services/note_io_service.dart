import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/entities/note.dart';

/// Converts a note to Markdown with a level-1 heading.
String noteToMarkdown(Note note) {
  final String title = note.title.trim().isEmpty ? 'Untitled note' : note.title.trim();
  final String body = note.content.trimRight();
  return '# $title\n\n$body\n';
}

/// Converts a note to plain text (title line + body).
String noteToPlainText(Note note) {
  final String title = note.title.trim().isEmpty ? 'Untitled note' : note.title.trim();
  final String body = note.content.trimRight();
  return body.isEmpty ? '$title\n' : '$title\n\n$body\n';
}

/// Parses a Markdown or text file into a note title/content pair.
///
/// A leading `# Heading` becomes the title (and is removed from the body); a
/// leading `Title` line followed by a blank line is treated the same way.
({String title, String content}) parseNoteFile(String text, {required String fallbackTitle}) {
  final List<String> lines = text.replaceAll('\r\n', '\n').split('\n');
  int index = 0;
  while (index < lines.length && lines[index].trim().isEmpty) {
    index++;
  }
  if (index >= lines.length) {
    return (title: fallbackTitle, content: '');
  }
  final String first = lines[index].trimRight();
  final RegExp heading = RegExp(r'^#{1,3}\s+(.*)$');
  final RegExpMatch? match = heading.firstMatch(first.trim());
  if (match != null) {
    final String title = match.group(1)!.trim();
    final String content = lines.sublist(index + 1).join('\n').trim();
    return (title: title.isEmpty ? fallbackTitle : title, content: content);
  }
  // No heading: the whole file is the body and the filename is the title.
  return (title: fallbackTitle, content: lines.sublist(index).join('\n').trim());
}

/// Joins several notes into one Markdown document, separated by rules.
String notesToMarkdownBundle(List<Note> notes) {
  final StringBuffer buffer = StringBuffer();
  for (int index = 0; index < notes.length; index++) {
    buffer.write(noteToMarkdown(notes[index]));
    if (index != notes.length - 1) {
      buffer.write('\n---\n\n');
    }
  }
  return buffer.toString();
}

/// A filesystem-safe file name derived from a note title.
String safeFileName(String title, {String extension = 'md'}) {
  final String cleaned = title
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final String base = cleaned.isEmpty ? 'note' : cleaned;
  return '${base.length > 60 ? base.substring(0, 60) : base}.$extension';
}

/// Writes [text] to [target].
Future<File> writeNoteFile(File target, String text) async {
  await target.parent.create(recursive: true);
  return target.writeAsString(text, flush: true);
}

/// Default target path for exports inside [directory].
File exportPath(Directory directory, String fileName) => File(p.join(directory.path, fileName));
