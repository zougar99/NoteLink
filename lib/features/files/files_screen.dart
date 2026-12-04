import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../providers/app_providers.dart';
import '../media/media_actions.dart';

/// Central library for documents and other non-image, non-audio attachments.
class FilesScreen extends ConsumerWidget {
  const FilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<MediaItem> files = ref.watch(filesProvider).valueOrNull ?? const <MediaItem>[];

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
                    Text('Files', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      '${files.length} file${files.length == 1 ? '' : 's'} · PDF, text, Office and more',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _import(context, ref),
                icon: const Icon(Icons.upload_file_outlined, size: 18.0),
                label: const Text('Import files'),
              ),
            ],
          ),
        ),
        Expanded(
          child: files.isEmpty
              ? EmptyState(
                  icon: Icons.folder_open_outlined,
                  title: 'No files yet',
                  message: 'Import documents, PDFs or any other file. They are stored locally and can be attached to notes.',
                  actionLabel: 'Import files',
                  onAction: () => _import(context, ref),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
                  itemCount: files.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final MediaItem item = files[index];
                    return MediaListRow(
                      item: item,
                      subtitle: '${item.sizeLabel} · ${formatNoteDate(item.createdAt)}',
                      onOpen: () => MediaActions.openWithSystem(context, item),
                      onAction: (String action) => _handle(context, ref, item, action),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _handle(BuildContext context, WidgetRef ref, MediaItem item, String action) async {
    switch (action) {
      case 'attach':
        await MediaActions.attachToNote(context, ref, item);
      case 'open':
        await MediaActions.openWithSystem(context, item);
      case 'favorite':
        await MediaActions.toggleFavorite(context, ref, item);
      case 'rename':
        await MediaActions.rename(context, ref, item);
      case 'delete':
        await MediaActions.delete(context, ref, item);
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    try {
      final List<XFile> picked = await openFiles(confirmButtonText: 'Import');
      if (picked.isEmpty || !context.mounted) {
        return;
      }
      final List<MediaItem> imported = await ref
          .read(mediaRepositoryProvider)
          .importFiles(picked.map((XFile file) => File(file.path)));
      if (context.mounted) {
        AppToast.show(
          context,
          'Imported ${imported.length} file${imported.length == 1 ? '' : 's'}',
          kind: ToastKind.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Import failed: $error', kind: ToastKind.error);
      }
    }
  }
}
