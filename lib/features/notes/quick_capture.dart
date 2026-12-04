import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/device.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import 'note_editor_screen.dart';

/// Title derived from the first line of a quick capture.
String quickCaptureTitle(String text) {
  final String firstLine = text.trim().split('\n').first.trim();
  if (firstLine.isEmpty) {
    return 'Quick note';
  }
  return firstLine.length > 60 ? '${firstLine.substring(0, 60)}…' : firstLine;
}

/// Captures a note without leaving the current screen.
///
/// Returns the created note, or null when the user cancelled.
Future<Note?> showQuickCapture(BuildContext context, WidgetRef ref) async {
  final _QuickCaptureResult? result = await showDialog<_QuickCaptureResult>(
    context: context,
    builder: (BuildContext dialogContext) => const _QuickCaptureDialog(),
  );
  if (result == null || result.text.trim().isEmpty || !context.mounted) {
    return null;
  }
  final DateTime now = DateTime.now();
  final Note note = Note(
    id: const Uuid().v4(),
    title: quickCaptureTitle(result.text),
    content: result.text.trim(),
    createdAt: now,
    updatedAt: now,
    deviceId: DeviceIdentity.id,
    syncStatus: SyncStatus.pending,
  );
  await ref.read(noteRepositoryProvider).save(note);
  if (!context.mounted) {
    return note;
  }
  AppToast.show(context, 'Note captured', kind: ToastKind.success);
  if (result.openEditor) {
    await openNoteEditor(context, noteId: note.id);
  }
  return note;
}

class _QuickCaptureResult {
  const _QuickCaptureResult(this.text, this.openEditor);

  final String text;
  final bool openEditor;
}

class _QuickCaptureDialog extends StatefulWidget {
  const _QuickCaptureDialog();

  @override
  State<_QuickCaptureDialog> createState() => _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends State<_QuickCaptureDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canSave => _controller.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Quick note'),
      content: SizedBox(
        width: 480.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 6,
              minLines: 3,
              style: theme.textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'Capture a thought, a link or a checklist…',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _canSave
                  ? 'The first line becomes the title. Saved locally and synced when connected.'
                  : 'Type something to save. Esc cancels.',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _canSave
              ? () => Navigator.of(context).pop(_QuickCaptureResult(_controller.text, true))
              : null,
          child: const Text('Save & open'),
        ),
        FilledButton(
          onPressed: _canSave
              ? () => Navigator.of(context).pop(_QuickCaptureResult(_controller.text, false))
              : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
