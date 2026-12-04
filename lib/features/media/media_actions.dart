import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../domain/entities/note.dart';
import '../../providers/app_providers.dart';

/// Shared media helpers used by the inbox, gallery and file library.
abstract final class MediaActions {
  static IconData iconFor(MediaItem item) {
    if (item.kind == MediaKind.image) {
      return Icons.image_outlined;
    }
    if (item.kind == MediaKind.audio) {
      return Icons.graphic_eq_rounded;
    }
    if (item.mimeType.contains('pdf')) {
      return Icons.picture_as_pdf_outlined;
    }
    if (item.mimeType.startsWith('text/')) {
      return Icons.description_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  static Future<void> attachToNote(BuildContext context, WidgetRef ref, MediaItem item) async {
    final List<Note> notes = ref.read(notesProvider).valueOrNull ?? const <Note>[];
    if (notes.isEmpty) {
      AppToast.show(context, 'Create a note first, then attach this item.', kind: ToastKind.warning);
      return;
    }
    final String? noteId = await _pickNote(context, notes, item);
    if (noteId == null || !context.mounted) {
      return;
    }
    await ref.read(mediaRepositoryProvider).setNote(item, noteId);
    if (context.mounted) {
      AppToast.show(context, 'Attached to note', kind: ToastKind.success);
    }
  }

  static Future<String?> _pickNote(BuildContext context, List<Note> notes, MediaItem item) {
    final TextEditingController search = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocalState) {
            final String query = search.text.trim().toLowerCase();
            final List<Note> visible = query.isEmpty
                ? notes
                : notes
                    .where((Note note) => note.title.toLowerCase().contains(query))
                    .toList(growable: false);
            return AlertDialog(
              title: const Text('Attach to a note'),
              content: SizedBox(
                width: 460.0,
                height: 380.0,
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: search,
                      autofocus: true,
                      decoration: const InputDecoration(hintText: 'Search notes', isDense: true),
                      onChanged: (_) => setLocalState(() {}),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Text(
                                'No matching note.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            )
                          : ListView.builder(
                              itemCount: visible.length,
                              itemBuilder: (BuildContext context, int index) {
                                final Note note = visible[index];
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.sticky_note_2_outlined, size: 18.0),
                                  title: Text(
                                    note.title.trim().isEmpty ? 'Untitled note' : note.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    formatNoteDate(note.updatedAt),
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                  onTap: () => Navigator.of(dialogContext).pop(note.id),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(search.dispose);
  }

  static Future<void> rename(BuildContext context, WidgetRef ref, MediaItem item) async {
    final String? name = await AppDialog.prompt(
      context,
      title: 'Rename',
      initialValue: item.fileName,
      hintText: 'File name',
      confirmLabel: 'Rename',
    );
    if (name == null || name.trim().isEmpty || !context.mounted) {
      return;
    }
    await ref.read(mediaRepositoryProvider).rename(item, name.trim());
  }

  static Future<void> toggleFavorite(BuildContext context, WidgetRef ref, MediaItem item) async {
    await ref.read(mediaRepositoryProvider).setFavorite(item, !item.isFavorite);
  }

  static Future<void> delete(BuildContext context, WidgetRef ref, MediaItem item) async {
    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Remove this item?',
      message: '“${item.fileName}” is removed from NoteLink. The stored file is kept until the item is purged.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    await ref.read(mediaRepositoryProvider).delete(item);
    if (!context.mounted) {
      return;
    }
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Item removed'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              ref.read(mediaRepositoryProvider).restore(item);
            },
          ),
        ),
      );
  }

  static Future<void> openWithSystem(BuildContext context, MediaItem item) async {
    try {
      await Process.run('explorer', <String>[item.absolutePath]);
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Could not open the file: $error', kind: ToastKind.error);
      }
    }
  }
}

/// Compact row used by the Smart Inbox and the file library.
class MediaListRow extends StatefulWidget {
  const MediaListRow({
    super.key,
    required this.item,
    required this.subtitle,
    required this.onAction,
    this.onOpen,
  });

  final MediaItem item;
  final String subtitle;
  final ValueChanged<String> onAction;
  final VoidCallback? onOpen;

  @override
  State<MediaListRow> createState() => _MediaListRowState();
}

class _MediaListRowState extends State<MediaListRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MediaItem item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: _hovered ? theme.colorScheme.primary.withValues(alpha: 0.35) : theme.dividerColor,
            ),
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 38.0,
                  height: 38.0,
                  child: item.kind == MediaKind.image
                      ? Image.file(
                          File(item.absolutePath),
                          fit: BoxFit.cover,
                          cacheWidth: 120,
                          errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
                            return Icon(MediaActions.iconFor(item), size: 19.0);
                          },
                        )
                      : Container(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          child: Icon(MediaActions.iconFor(item), size: 19.0, color: theme.iconTheme.color),
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2.0),
                    Text(widget.subtitle, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
              if (item.isFavorite)
                const Padding(
                  padding: EdgeInsets.only(right: AppSpacing.xs),
                  child: Icon(Icons.star_rounded, size: 14.0, color: AppPalette.warning),
                ),
              PopupMenuButton<String>(
                tooltip: 'Actions',
                iconSize: 18.0,
                onSelected: widget.onAction,
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  if (item.noteId == null)
                    const PopupMenuItem<String>(value: 'attach', child: Text('Attach to note')),
                  const PopupMenuItem<String>(value: 'open', child: Text('Open with system app')),
                  PopupMenuItem<String>(
                    value: 'favorite',
                    child: Text(item.isFavorite ? 'Remove favorite' : 'Add to favorites'),
                  ),
                  const PopupMenuItem<String>(value: 'rename', child: Text('Rename')),
                  const PopupMenuDivider(),
                  const PopupMenuItem<String>(value: 'delete', child: Text('Remove')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
