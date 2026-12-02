import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import 'note_editor_screen.dart';
import '../settings/settings_screen.dart';
import '../sync/sync_screen.dart';

/// Main screen listing notes with search and actions.
class NotesListScreen extends ConsumerStatefulWidget {
  const NotesListScreen({super.key});

  @override
  ConsumerState<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends ConsumerState<NotesListScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Note>> notesAsync = ref.watch(notesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('NoteLink'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.sync_alt),
            tooltip: 'Sync',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SyncScreen()));
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
            },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: const InputDecoration(
                hintText: 'Search notes',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: notesAsync.when(
              data: (List<Note> notes) {
                final List<Note> filtered = _filter(notes, _query);
                if (filtered.isEmpty) {
                  return const Center(child: Text('No notes yet. Tap + to create one.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final Note note = filtered[index];
                    return Dismissible(
                      key: ValueKey<String>(note.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24.0),
                        color: Theme.of(context).colorScheme.error,
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Delete note'),
                                content: const Text('Delete this note?'),
                                actions: <Widget>[
                                  TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
                                  TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
                                ],
                              ),
                            ) ??
                            false;
                      },
                      onDismissed: (_) => _deleteNote(note.id),
                      child: Card(
                        child: ListTile(
                          title: Text(note.title.isEmpty ? 'Untitled' : note.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(note.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Icon(_syncIcon(note.syncStatus), color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
                          onTap: () => _openEditor(context, note.id),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(child: Text('Failed to load notes: $error')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(context, null),
        tooltip: 'New note',
        child: const Icon(Icons.add),
      ),
    );
  }

  List<Note> _filter(List<Note> notes, String query) {
    if (query.isEmpty) {
      return notes;
    }
    final String q = query.toLowerCase();
    return notes.where((note) {
      return note.title.toLowerCase().contains(q) || note.content.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  IconData _syncIcon(SyncStatus status) {
    switch (status) {
      case SyncStatus.synced:
        return Icons.cloud_done_outlined;
      case SyncStatus.failed:
        return Icons.cloud_off_outlined;
      case SyncStatus.pending:
        return Icons.cloud_queue;
    }
  }

  void _openEditor(BuildContext context, String? noteId) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(noteId: noteId)));
  }

  Future<void> _deleteNote(String id) async {
    await ref.read(noteRepositoryProvider).softDelete(id);
  }
}
