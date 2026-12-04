import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../providers/app_providers.dart';
import '../media/media_actions.dart';

/// Image gallery backed by the managed media store.
class ImagesScreen extends ConsumerWidget {
  const ImagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<MediaItem> images = ref.watch(imagesProvider).valueOrNull ?? const <MediaItem>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Images', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      '${images.length} image${images.length == 1 ? '' : 's'} · stored locally',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _import(context, ref),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18.0),
                label: const Text('Import images'),
              ),
            ],
          ),
        ),
        Expanded(
          child: images.isEmpty
              ? EmptyState(
                  icon: Icons.photo_library_outlined,
                  title: 'No images yet',
                  message: 'Import photos or screenshots. They are copied into the app folder and can be attached to notes.',
                  actionLabel: 'Import images',
                  onAction: () => _import(context, ref),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230.0,
                    mainAxisSpacing: 12.0,
                    crossAxisSpacing: 12.0,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: images.length,
                  itemBuilder: (BuildContext context, int index) {
                    final MediaItem item = images[index];
                    return _ImageTile(
                      item: item,
                      onOpen: () => _openViewer(context, ref, item),
                      onAttach: () => MediaActions.attachToNote(context, ref, item),
                      onRename: () => MediaActions.rename(context, ref, item),
                      onFavorite: () => MediaActions.toggleFavorite(context, ref, item),
                      onDelete: () => MediaActions.delete(context, ref, item),
                      onOpenFile: () => MediaActions.openWithSystem(context, item),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    try {
      final List<XFile> picked = await openFiles(
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(
            label: 'Images',
            extensions: <String>['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'],
          ),
        ],
        confirmButtonText: 'Import',
      );
      if (picked.isEmpty || !context.mounted) {
        return;
      }
      final List<MediaItem> imported = await ref
          .read(mediaRepositoryProvider)
          .importFiles(picked.map((XFile file) => File(file.path)));
      if (context.mounted) {
        AppToast.show(
          context,
          'Imported ${imported.length} image${imported.length == 1 ? '' : 's'}',
          kind: ToastKind.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Import failed: $error', kind: ToastKind.error);
      }
    }
  }

  Future<void> _openViewer(BuildContext context, WidgetRef ref, MediaItem item) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(AppSpacing.xl),
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100.0, maxHeight: 820.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Theme.of(dialogContext).cardTheme.color,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
                    border: Border.all(color: Theme.of(dialogContext).dividerColor),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          item.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(dialogContext).textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: item.isFavorite ? 'Remove favorite' : 'Favorite',
                        icon: Icon(
                          item.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: item.isFavorite ? AppPalette.warning : null,
                          size: 19.0,
                        ),
                        onPressed: () async {
                          await ref.read(mediaRepositoryProvider).setFavorite(item, !item.isFavorite);
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                            _openViewer(
                              context,
                              ref,
                              item.copyWith(isFavorite: !item.isFavorite),
                            );
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded, size: 19.0),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    color: Colors.black,
                    child: InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 6.0,
                      child: Center(
                        child: Image.file(
                          File(item.absolutePath),
                          fit: BoxFit.contain,
                          errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
                            return const Center(
                              child: Text('This image could not be decoded.', style: TextStyle(color: Colors.white70)),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ImageTile extends StatefulWidget {
  const _ImageTile({
    required this.item,
    required this.onOpen,
    required this.onAttach,
    required this.onRename,
    required this.onFavorite,
    required this.onDelete,
    required this.onOpenFile,
  });

  final MediaItem item;
  final VoidCallback onOpen;
  final VoidCallback onAttach;
  final VoidCallback onRename;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;
  final VoidCallback onOpenFile;

  @override
  State<_ImageTile> createState() => _ImageTileState();
}

class _ImageTileState extends State<_ImageTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: _hovered ? theme.colorScheme.primary.withValues(alpha: 0.5) : theme.dividerColor,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.file(
                File(widget.item.absolutePath),
                fit: BoxFit.cover,
                cacheWidth: 480,
                errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
                  return Center(
                    child: Icon(Icons.broken_image_outlined, color: theme.iconTheme.color),
                  );
                },
              ),
              AnimatedOpacity(
                duration: AppMotion.fast,
                opacity: _hovered ? 1.0 : 0.0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45),
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          if (widget.item.isFavorite)
                            const Icon(Icons.star_rounded, size: 15.0, color: AppPalette.warning),
                          const Spacer(),
                          PopupMenuButton<String>(
                            iconSize: 18.0,
                            color: Colors.white,
                            tooltip: 'Actions',
                            onSelected: (String value) {
                              switch (value) {
                                case 'attach':
                                  widget.onAttach();
                                case 'rename':
                                  widget.onRename();
                                case 'favorite':
                                  widget.onFavorite();
                                case 'open':
                                  widget.onOpenFile();
                                case 'delete':
                                  widget.onDelete();
                              }
                            },
                            itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(value: 'attach', child: Text('Attach to note')),
                              PopupMenuItem<String>(value: 'open', child: Text('Open in system viewer')),
                              PopupMenuItem<String>(value: 'favorite', child: Text('Toggle favorite')),
                              PopupMenuItem<String>(value: 'rename', child: Text('Rename')),
                              PopupMenuDivider(),
                              PopupMenuItem<String>(value: 'delete', child: Text('Remove')),
                            ],
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        widget.item.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12.0, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        widget.item.sizeLabel,
                        style: const TextStyle(color: Colors.white70, fontSize: 11.0),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
