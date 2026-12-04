import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../providers/app_providers.dart';

/// Groups notes that hold the same text (whitespace- and case-insensitive).
///
/// Deleted and empty notes are ignored. Only groups with two or more notes are
/// returned, largest duplicates first.
List<List<Note>> groupDuplicateNotes(List<Note> notes) {
  final Map<String, List<Note>> byContent = <String, List<Note>>{};
  for (final Note note in notes) {
    if (note.isDeleted) {
      continue;
    }
    final String text = note.content.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
    if (text.isEmpty) {
      continue;
    }
    byContent.putIfAbsent(text, () => <Note>[]).add(note);
  }
  final List<List<Note>> groups = byContent.values
      .where((List<Note> group) => group.length > 1)
      .toList(growable: false);
  groups.sort((List<Note> a, List<Note> b) => b.length.compareTo(a.length));
  return groups;
}

/// Review screen for notes whose text is identical. Never deletes on its own.
class DuplicateNotesDialog extends ConsumerWidget {
  const DuplicateNotesDialog({super.key, required this.onOpenNote});

  final ValueChanged<String> onOpenNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<Note> notes = ref.watch(notesProvider).valueOrNull ?? const <Note>[];
    final List<List<Note>> groups = groupDuplicateNotes(notes);

    return AlertDialog(
      title: const Text('Duplicate notes'),
      contentPadding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0.0),
      content: SizedBox(
        width: 560.0,
        height: 440.0,
        child: groups.isEmpty
            ? Center(
                child: Text(
                  'No duplicate notes found.\nNothing is ever deleted automatically.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              )
            : ListView.separated(
                itemCount: groups.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (BuildContext context, int index) {
                  final List<Note> group = groups[index];
                  return Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${group.length} notes with the same text',
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: 4.0),
                        for (final Note note in group)
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: InkWell(
                                  onTap: () => onOpenNote(note.id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          note.title.trim().isEmpty ? 'Untitled note' : note.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                        Text(
                                          formatNoteDate(note.updatedAt),
                                          style: theme.textTheme.labelSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Open note',
                                onPressed: () => onOpenNote(note.id),
                                icon: const Icon(Icons.open_in_new_rounded, size: 16.0),
                              ),
                              IconButton(
                                tooltip: 'Move to trash',
                                onPressed: () async {
                                  await ref.read(noteRepositoryProvider).softDelete(note.id);
                                  if (context.mounted) {
                                    AppToast.show(context, 'Moved to trash');
                                  }
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 16.0),
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
