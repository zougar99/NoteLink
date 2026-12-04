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

/// Smart Inbox: media that arrived but is not filed into a note yet.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<MediaItem> items = ref.watch(inboxMediaProvider).valueOrNull ?? const <MediaItem>[];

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
                    Text('Smart Inbox', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      items.isEmpty
                          ? 'New images and files land here until you file them'
                          : '${items.length} item${items.length == 1 ? '' : 's'} waiting to be filed',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _import(context, ref),
                icon: const Icon(Icons.add_rounded, size: 17.0),
                label: const Text('Add to inbox'),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.move_to_inbox_outlined,
                  title: 'Inbox is clear',
                  message:
                      'Imported images and files appear here until you attach them to a note. Nothing is deleted automatically.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
                  itemCount: items.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final MediaItem item = items[index];
                    return MediaListRow(
                      item: item,
                      subtitle: '${item.kind.label} · ${item.sizeLabel} · ${formatNoteDate(item.createdAt)}',
                      onOpen: () => MediaActions.attachToNote(context, ref, item),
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
      final List<XFile> picked = await openFiles(confirmButtonText: 'Add');
      if (picked.isEmpty || !context.mounted) {
        return;
      }
      final List<MediaItem> imported = await ref
          .read(mediaRepositoryProvider)
          .importFiles(picked.map((XFile file) => File(file.path)));
      if (context.mounted) {
        AppToast.show(
          context,
          'Added ${imported.length} item${imported.length == 1 ? '' : 's'} to the inbox',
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
