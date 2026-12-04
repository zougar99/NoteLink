import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/device.dart';
import '../../design/components.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import 'note_card.dart';

/// Performs the persisted action behind a note card menu entry.
///
/// Every branch writes to the database through the repository, so the menus are
/// real controls rather than decorative buttons.
abstract final class NoteActions {
  static Future<void> perform(
    BuildContext context,
    WidgetRef ref,
    Note note,
    NoteAction action,
  ) async {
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
        if (context.mounted) {
          AppToast.show(context, '“${_label(note)}” archived');
        }
      case NoteAction.unarchive:
        await repo.setArchived(note.id, false);
        if (context.mounted) {
          AppToast.show(context, 'Moved out of the archive', kind: ToastKind.success);
        }
      case NoteAction.trash:
        await repo.softDelete(note.id);
        if (context.mounted) {
          _showUndo(context, ref, 'Moved to trash', () => repo.restore(note.id));
        }
      case NoteAction.restore:
        await repo.restore(note.id);
        if (context.mounted) {
          AppToast.show(context, 'Note restored', kind: ToastKind.success);
        }
      case NoteAction.deleteForever:
        final bool confirmed = await AppDialog.confirm(
          context,
          title: 'Delete forever?',
          message: '“${_label(note)}” will be permanently removed. This cannot be undone.',
          confirmLabel: 'Delete forever',
          destructive: true,
        );
        if (!confirmed) {
          return;
        }
        await repo.purge(note.id);
        if (context.mounted) {
          AppToast.show(context, 'Note permanently deleted');
        }
      case NoteAction.duplicate:
        final DateTime now = DateTime.now();
        await repo.save(
          note.copyWith(
            id: const Uuid().v4(),
            title: note.title.trim().isEmpty ? 'Untitled copy' : '${note.title} (copy)',
            createdAt: now,
            updatedAt: now,
            deviceId: DeviceIdentity.id,
            syncStatus: SyncStatus.pending,
            isPinned: false,
            isArchived: false,
          ),
        );
        if (context.mounted) {
          AppToast.show(context, 'Duplicate created', kind: ToastKind.success);
        }
      case NoteAction.copyContent:
        await Clipboard.setData(ClipboardData(text: note.content));
        if (context.mounted) {
          AppToast.show(context, 'Note text copied', kind: ToastKind.success);
        }
    }
  }

  static String _label(Note note) => note.title.trim().isEmpty ? 'Untitled note' : note.title.trim();

  static void _showUndo(
    BuildContext context,
    WidgetRef ref,
    String message,
    Future<void> Function() undo,
  ) {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              // ignore: discarded_futures
              undo();
            },
          ),
        ),
      );
  }
}
