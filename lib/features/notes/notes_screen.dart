import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/sections.dart';
import '../../core/device.dart';
import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import '../../providers/settings_provider.dart';
import '../templates/template_actions.dart';
import 'duplicate_notes.dart';
import 'note_card.dart';
import 'note_editor_screen.dart';

enum NoteSort { updated, created, title }

extension NoteSortX on NoteSort {
  String get label {
    switch (this) {
      case NoteSort.updated:
        return 'Last edited';
      case NoteSort.created:
        return 'Date created';
      case NoteSort.title:
        return 'Title A–Z';
    }
  }
}

/// Notes browser used by All Notes, Pinned, Favorites, Archive and Trash.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key, required this.scope});

  final NoteScope scope;

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  NoteSort _sort = NoteSort.updated;

  AsyncValue<List<Note>> _source(WidgetRef ref) {
    switch (widget.scope) {
      case NoteScope.all:
        return ref.watch(notesProvider);
      case NoteScope.pinned:
        return ref.watch(notesProvider).whenData(
              (List<Note> notes) => notes.where((Note n) => n.isPinned).toList(),
            );
      case NoteScope.favorites:
        return ref.watch(notesProvider).whenData(
              (List<Note> notes) => notes.where((Note n) => n.isFavorite).toList(),
            );
      case NoteScope.archive:
        return ref.watch(archivedNotesProvider);
      case NoteScope.trash:
        return ref.watch(trashedNotesProvider);
    }
  }

  List<Note> _prepare(List<Note> notes, String query) {
    final String q = query.trim().toLowerCase();
    final List<Note> filtered = q.isEmpty
        ? List<Note>.of(notes)
        : notes.where((Note note) {
            return note.title.toLowerCase().contains(q) ||
                note.content.toLowerCase().contains(q);
          }).toList();
    switch (_sort) {
      case NoteSort.updated:
        filtered.sort((Note a, Note b) => b.updatedAt.compareTo(a.updatedAt));
      case NoteSort.created:
        filtered.sort((Note a, Note b) => b.createdAt.compareTo(a.createdAt));
      case NoteSort.title:
        filtered.sort((Note a, Note b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppSettings settings = ref.watch(settingsProvider);
    final String query = ref.watch(searchQueryProvider);
    final AsyncValue<List<Note>> async = _source(ref);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(_titleForScope(widget.scope), style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      query.isEmpty ? _subtitleForScope(widget.scope) : 'Results for “$query”',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _Toolbar(
                scope: widget.scope,
                sort: _sort,
                cardSize: settings.cardSize,
                gridView: settings.gridView,
                count: async.valueOrNull?.length,
                onSort: (NoteSort value) => setState(() => _sort = value),
                onCardSize: (NoteCardSize value) =>
                    ref.read(settingsProvider.notifier).setCardSize(value),
                onToggleView: () =>
                    ref.read(settingsProvider.notifier).setGridView(!settings.gridView),
                onEmptyTrash: widget.scope == NoteScope.trash ? _emptyTrash : null,
                onTemplate: () => showTemplatePicker(context, ref),
                onDuplicates: () => _showDuplicates(context),
              ),
            ],
          ),
        ),
        if (widget.scope == NoteScope.trash && (async.valueOrNull?.isNotEmpty ?? false))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Row(
              children: <Widget>[
                Icon(Icons.info_outline_rounded, size: 14.0, color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 6.0),
                Text('Notes stay here until you delete them permanently.', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        Expanded(
          child: async.when(
            data: (List<Note> notes) {
              final List<Note> prepared = _prepare(notes, query);
              if (prepared.isEmpty) {
                return _empty(query, notes.isNotEmpty);
              }
              if (settings.gridView) {
                return _Grid(
                  notes: prepared,
                  size: settings.cardSize,
                  onOpen: (Note note) => openNoteEditor(context, noteId: note.id),
                  onAction: _handleAction,
                );
              }
              return _List(
                notes: prepared,
                onOpen: (Note note) => openNoteEditor(context, noteId: note.id),
                onAction: _handleAction,
              );
            },
            loading: () => const _LoadingGrid(),
            error: (Object error, StackTrace stack) => EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load notes',
              message: '$error',
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(String query, bool hasAny) {
    if (query.isNotEmpty && hasAny) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        message: 'No note title or content contains “$query”.',
      );
    }
    switch (widget.scope) {
      case NoteScope.all:
        return EmptyState(
          icon: Icons.edit_note_rounded,
          title: 'Your first note is one line away',
          message: 'Write a thought, paste a link or start a checklist. Everything is stored on this device.',
          actionLabel: 'Create a note',
          onAction: () => openNoteEditor(context),
        );
      case NoteScope.pinned:
        return const EmptyState(
          icon: Icons.push_pin_outlined,
          title: 'Nothing pinned yet',
          message: 'Pin the notes you open every day and they will stay at the top.',
        );
      case NoteScope.favorites:
        return const EmptyState(
          icon: Icons.star_outline_rounded,
          title: 'No favorites',
          message: 'Star a note to keep it one click away.',
        );
      case NoteScope.archive:
        return const EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Archive is empty',
          message: 'Archived notes stay searchable but out of your way.',
        );
      case NoteScope.trash:
        return const EmptyState(
          icon: Icons.delete_outline_rounded,
          title: 'Trash is empty',
          message: 'Deleted notes will appear here and can be restored.',
        );
    }
  }

  Future<void> _handleAction(Note note, NoteAction action) async {
    final repo = ref.read(noteRepositoryProvider);
    switch (action) {
      case NoteAction.pin:
      case NoteAction.unpin:
        await repo.setPinned(note.id, !note.isPinned);
      case NoteAction.favorite:
      case NoteAction.unfavorite:
        await repo.setFavorite(note.id, !note.isFavorite);
      case NoteAction.archive:
        await repo.setArchived(note.id, true);
        if (mounted) AppToast.show(context, 'Note archived', kind: ToastKind.info);
      case NoteAction.unarchive:
        await repo.setArchived(note.id, false);
        if (mounted) AppToast.show(context, 'Note restored from archive', kind: ToastKind.success);
      case NoteAction.trash:
        await repo.softDelete(note.id);
        if (mounted) {
          AppToast.show(context, 'Moved to trash');
        }
      case NoteAction.restore:
        await repo.restore(note.id);
        if (mounted) AppToast.show(context, 'Note restored', kind: ToastKind.success);
      case NoteAction.deleteForever:
        final bool confirmed = await AppDialog.confirm(
          context,
          title: 'Delete forever?',
          message: '“${note.title.trim().isEmpty ? 'Untitled note' : note.title}” will be permanently removed. This cannot be undone.',
          confirmLabel: 'Delete forever',
          destructive: true,
        );
        if (!confirmed) {
          return;
        }
        await repo.purge(note.id);
        if (mounted) AppToast.show(context, 'Note permanently deleted');
      case NoteAction.duplicate:
        final DateTime now = DateTime.now();
        final Note copy = note.copyWith(
          id: const Uuid().v4(),
          title: note.title.trim().isEmpty ? 'Untitled copy' : '${note.title} (copy)',
          createdAt: now,
          updatedAt: now,
          deviceId: DeviceIdentity.id,
          syncStatus: SyncStatus.pending,
          isPinned: false,
          isArchived: false,
        );
        await repo.save(copy);
        if (mounted) AppToast.show(context, 'Note duplicated', kind: ToastKind.success);
      case NoteAction.copyContent:
        await Clipboard.setData(ClipboardData(text: note.content));
        if (mounted) AppToast.show(context, 'Text copied', kind: ToastKind.success);
    }
  }

  Future<void> _showDuplicates(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => DuplicateNotesDialog(
        onOpenNote: (String noteId) {
          Navigator.of(context).pop();
          openNoteEditor(context, noteId: noteId);
        },
      ),
    );
  }

  Future<void> _emptyTrash() async {    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Empty trash?',
      message: 'Every note in the trash will be permanently deleted.',
      confirmLabel: 'Empty trash',
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    final int removed = await ref.read(noteRepositoryProvider).emptyTrash();
    if (mounted) {
      AppToast.show(context, '$removed note${removed == 1 ? '' : 's'} deleted');
    }
  }
}

String _titleForScope(NoteScope scope) {
  switch (scope) {
    case NoteScope.all:
      return 'All notes';
    case NoteScope.pinned:
      return 'Pinned';
    case NoteScope.favorites:
      return 'Favorites';
    case NoteScope.archive:
      return 'Archive';
    case NoteScope.trash:
      return 'Recently deleted';
  }
}

String _subtitleForScope(NoteScope scope) {
  switch (scope) {
    case NoteScope.all:
      return 'Everything you have written, newest first';
    case NoteScope.pinned:
      return 'Notes kept at the top of your workspace';
    case NoteScope.favorites:
      return 'Notes you starred';
    case NoteScope.archive:
      return 'Hidden from the main lists, still searchable';
    case NoteScope.trash:
      return 'Restore anything before deleting it forever';
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.scope,
    required this.sort,
    required this.cardSize,
    required this.gridView,
    required this.count,
    required this.onSort,
    required this.onCardSize,
    required this.onToggleView,
    this.onEmptyTrash,
    required this.onTemplate,
    required this.onDuplicates,
  });

  final NoteScope scope;
  final NoteSort sort;
  final NoteCardSize cardSize;
  final bool gridView;
  final int? count;
  final ValueChanged<NoteSort> onSort;
  final ValueChanged<NoteCardSize> onCardSize;
  final VoidCallback onToggleView;
  final VoidCallback? onEmptyTrash;
  final VoidCallback onTemplate;
  final VoidCallback onDuplicates;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (count != null)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Text('$count', style: theme.textTheme.labelMedium),
          ),
        if (onEmptyTrash != null)
          TextButton.icon(
            onPressed: onEmptyTrash,
            icon: const Icon(Icons.delete_sweep_outlined, size: 17.0),
            label: const Text('Empty trash'),
          ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          tooltip: 'New note from template',
          onPressed: onTemplate,
          icon: const Icon(Icons.auto_awesome_outlined, size: 19.0),
        ),
        IconButton(
          tooltip: 'Find duplicate notes',
          onPressed: onDuplicates,
          icon: const Icon(Icons.copy_all_outlined, size: 19.0),
        ),
        PopupMenuButton<NoteSort>(
          tooltip: 'Sort notes',
          icon: const Icon(Icons.sort_rounded, size: 19.0),
          onSelected: onSort,
          itemBuilder: (BuildContext context) {
            return <PopupMenuEntry<NoteSort>>[
              for (final NoteSort value in NoteSort.values)
                CheckedPopupMenuItem<NoteSort>(
                  value: value,
                  checked: value == sort,
                  child: Text(value.label),
                ),
            ];
          },
        ),
        PopupMenuButton<NoteCardSize>(
          tooltip: 'Card size',
          icon: const Icon(Icons.grid_view_rounded, size: 19.0),
          onSelected: onCardSize,
          itemBuilder: (BuildContext context) {
            return <PopupMenuEntry<NoteCardSize>>[
              for (final NoteCardSize value in NoteCardSize.values)
                CheckedPopupMenuItem<NoteCardSize>(
                  value: value,
                  checked: value == cardSize,
                  child: Text(value.label),
                ),
            ];
          },
        ),
        IconButton(
          tooltip: gridView ? 'List view' : 'Grid view',
          onPressed: onToggleView,
          icon: Icon(gridView ? Icons.view_list_rounded : Icons.grid_view_rounded, size: 19.0),
        ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.notes,
    required this.size,
    required this.onOpen,
    required this.onAction,
  });

  final List<Note> notes;
  final NoteCardSize size;
  final ValueChanged<Note> onOpen;
  final void Function(Note note, NoteAction action) onAction;

  @override
  Widget build(BuildContext context) {
    const double spacing = 14.0;
    const double padding = AppSpacing.xl;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double available = constraints.maxWidth - padding * 2;
        final int columns = ((available + spacing) / (size.minWidth + spacing)).floor().clamp(1, 6);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(padding, AppSpacing.sm, padding, padding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 1.0,
          ),
          itemCount: notes.length,
          itemBuilder: (BuildContext context, int index) {
            final Note note = notes[index];
            return NoteCard(
              key: ValueKey<String>(note.id),
              note: note,
              onOpen: () => onOpen(note),
              onAction: (NoteAction action) => onAction(note, action),
            );
          },
        );
      },
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.notes, required this.onOpen, required this.onAction});

  final List<Note> notes;
  final ValueChanged<Note> onOpen;
  final void Function(Note note, NoteAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
      itemCount: notes.length,
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (BuildContext context, int index) {
        final Note note = notes[index];
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: () => onOpen(note),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: theme.cardTheme.color,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    note.isPinned
                        ? Icons.push_pin_rounded
                        : (note.isFavorite ? Icons.star_rounded : Icons.sticky_note_2_outlined),
                    size: 17.0,
                    color: note.isPinned
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          note.title.trim().isEmpty ? 'Untitled' : note.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          note.preview.isEmpty ? 'No content yet' : note.preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(formatNoteDate(note.updatedAt), style: theme.textTheme.labelSmall),
                  const SizedBox(width: AppSpacing.xs),
                  PopupMenuButton<NoteAction>(
                    tooltip: 'More actions',
                    onSelected: (NoteAction action) => onAction(note, action),
                    itemBuilder: (BuildContext context) {
                      return <PopupMenuEntry<NoteAction>>[
                        for (final (NoteAction action, IconData icon, String label) in _menuEntries(note))
                          PopupMenuItem<NoteAction>(
                            value: action,
                            child: Row(
                              children: <Widget>[
                                Icon(icon, size: 17.0),
                                const SizedBox(width: AppSpacing.sm),
                                Text(label),
                              ],
                            ),
                          ),
                      ];
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

List<(NoteAction, IconData, String)> _menuEntries(Note note) {
  return <(NoteAction, IconData, String)>[
    if (note.isPinned)
      (NoteAction.unpin, Icons.push_pin_outlined, 'Unpin')
    else
      (NoteAction.pin, Icons.push_pin_outlined, 'Pin'),
    if (note.isFavorite)
      (NoteAction.unfavorite, Icons.star_outline_rounded, 'Remove favorite')
    else
      (NoteAction.favorite, Icons.star_outline_rounded, 'Add to favorites'),
    (NoteAction.duplicate, Icons.copy_all_outlined, 'Duplicate'),
    (NoteAction.archive, Icons.inventory_2_outlined, 'Archive'),
    (NoteAction.trash, Icons.delete_outline_rounded, 'Move to trash'),
  ];
}

class _LoadingGrid extends StatelessWidget {
  const _LoadingGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.xl),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240.0,
        mainAxisSpacing: 14.0,
        crossAxisSpacing: 14.0,
        childAspectRatio: 1.0,
      ),
      itemCount: 8,
      itemBuilder: (BuildContext context, int index) => const AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SkeletonBox(width: 40.0, height: 12.0),
            SizedBox(height: AppSpacing.sm),
            SkeletonBox(width: 120.0, height: 16.0),
            SizedBox(height: AppSpacing.xs),
            SkeletonBox(width: double.infinity, height: 10.0),
            SizedBox(height: 6.0),
            SkeletonBox(width: 90.0, height: 10.0),
          ],
        ),
      ),
    );
  }
}
