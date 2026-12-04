import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/organization.dart';
import '../../providers/app_providers.dart';
import '../media/media_actions.dart';
import '../notes/note_editor_screen.dart';

/// Notes whose title or body contains [query] (case-insensitive).
List<Note> searchNotes(List<Note> notes, String query) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return const <Note>[];
  }
  return notes
      .where((Note note) => !note.isDeleted)
      .where((Note note) =>
          note.title.toLowerCase().contains(q) || note.content.toLowerCase().contains(q))
      .toList(growable: false);
}

/// Media whose filename contains [query].
List<MediaItem> searchMedia(List<MediaItem> items, String query) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return const <MediaItem>[];
  }
  return items
      .where((MediaItem item) => !item.isDeleted)
      .where((MediaItem item) => item.fileName.toLowerCase().contains(q))
      .toList(growable: false);
}

/// Tags or categories whose name contains [query].
List<T> searchNamed<T>(List<T> items, String Function(T item) nameOf, String query) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return <T>[];
  }
  return items.where((T item) => nameOf(item).toLowerCase().contains(q)).toList(growable: false);
}

/// Global search across notes, media, tags and categories.
class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final String query = ref.watch(searchQueryProvider).trim();

    if (query.isEmpty) {
      return const EmptyState(
        icon: Icons.search_rounded,
        title: 'Search everything',
        message: 'Type in the search bar to look through note titles, note content, '
            'image, audio and file names, tags and categories.',
      );
    }

    final List<Note> notes = searchNotes(
      ref.watch(allNotesProvider).valueOrNull ?? const <Note>[],
      query,
    );
    final List<MediaItem> images =
        searchMedia(ref.watch(imagesProvider).valueOrNull ?? const <MediaItem>[], query);
    final List<MediaItem> audio =
        searchMedia(ref.watch(audioProvider).valueOrNull ?? const <MediaItem>[], query);
    final List<MediaItem> files =
        searchMedia(ref.watch(filesProvider).valueOrNull ?? const <MediaItem>[], query);
    final List<Tag> tags = searchNamed<Tag>(
      ref.watch(tagsProvider).valueOrNull ?? const <Tag>[],
      (Tag tag) => tag.name,
      query,
    );
    final List<Category> categories = searchNamed<Category>(
      ref.watch(categoriesProvider).valueOrNull ?? const <Category>[],
      (Category category) => category.name,
      query,
    );
    final int total = notes.length + images.length + audio.length + files.length + tags.length + categories.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xl),
      children: <Widget>[
        Text('Search', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 2.0),
        Text(
          total == 0 ? 'No matches for “$query”' : '$total match${total == 1 ? '' : 'es'} for “$query”',
          style: theme.textTheme.bodySmall,
        ),
        if (total == 0) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Nothing found',
            message: 'No note, media file, tag or category contains “$query”.',
          ),
        ],
        if (notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Notes', subtitle: '${notes.length} match${notes.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          for (final Note note in notes.take(20)) _NoteResult(note: note),
        ],
        if (images.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Images', subtitle: '${images.length} match${images.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          for (final MediaItem item in images.take(10)) _MediaResult(item: item),
        ],
        if (audio.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Audio', subtitle: '${audio.length} match${audio.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          for (final MediaItem item in audio.take(10)) _MediaResult(item: item),
        ],
        if (files.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Files', subtitle: '${files.length} match${files.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          for (final MediaItem item in files.take(10)) _MediaResult(item: item),
        ],
        if (tags.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Tags', subtitle: '${tags.length} match${tags.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final Tag tag in tags)
                Chip(
                  avatar: Icon(Icons.sell_outlined, size: 13.0, color: tag.color == null ? null : Color(tag.color!)),
                  label: Text('${tag.name} · ${tag.noteCount}'),
                ),
            ],
          ),
        ],
        if (categories.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Categories', subtitle: '${categories.length} match${categories.length == 1 ? '' : 'es'}'),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final Category category in categories)
                Chip(
                  avatar: Icon(Icons.folder_outlined, size: 13.0, color: category.color == null ? null : Color(category.color!)),
                  label: Text('${category.name} · ${category.noteCount}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _NoteResult extends StatelessWidget {
  const _NoteResult({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => openNoteEditor(context, noteId: note.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: <Widget>[
                const Icon(Icons.sticky_note_2_outlined, size: 16.0),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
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
                        note.preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(formatNoteDate(note.updatedAt), style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MediaResult extends StatelessWidget {
  const _MediaResult({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => MediaActions.openWithSystem(context, item),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: <Widget>[
                Icon(MediaActions.iconFor(item), size: 16.0),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text('${item.kind.label} · ${item.sizeLabel}', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standalone search page used by the phone layout.
class SearchPage extends ConsumerWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          onChanged: (String value) => ref.read(searchQueryProvider.notifier).state = value,
          decoration: const InputDecoration(
            hintText: 'Search notes, media, tags…',
            border: InputBorder.none,
            filled: false,
          ),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Close search',
            onPressed: () {
              ref.read(searchQueryProvider.notifier).state = '';
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: const SearchScreen(),
    );
  }
}
