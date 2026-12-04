import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/device.dart';
import '../../data/dao/templates_dao.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/note_template.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import '../notes/note_editor_screen.dart';

/// Creates a note from [template] and opens the editor on it.
Future<void> createNoteFromTemplate(
  BuildContext context,
  WidgetRef ref,
  NoteTemplate template,
) async {
  final DateTime now = DateTime.now();
  final Note note = Note(
    id: const Uuid().v4(),
    title: template.title,
    content: template.content,
    createdAt: now,
    updatedAt: now,
    deviceId: DeviceIdentity.id,
    syncStatus: SyncStatus.pending,
  );
  await ref.read(noteRepositoryProvider).save(note);
  if (!context.mounted) {
    return;
  }
  await openNoteEditor(context, noteId: note.id);
}

/// Shows the template chooser and creates the selected note.
Future<void> showTemplatePicker(BuildContext context, WidgetRef ref) async {
  final List<NoteTemplate> custom =
      ref.read(customTemplatesProvider).valueOrNull ?? const <NoteTemplate>[];
  final List<NoteTemplate> all = combineTemplates(custom);
  final NoteTemplate? selected = await showDialog<NoteTemplate>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('New note from template'),
        contentPadding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0.0),
        content: SizedBox(
          width: 480.0,
          height: 420.0,
          child: ListView.builder(
            itemCount: all.length,
            itemBuilder: (BuildContext context, int index) {
              final NoteTemplate template = all[index];
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  template.isBuiltIn ? Icons.auto_awesome_outlined : Icons.bookmark_outline_rounded,
                  size: 18.0,
                ),
                title: Text(template.name),
                subtitle: Text(template.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.of(dialogContext).pop(template),
              );
            },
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
  if (selected == null || !context.mounted) {
    return;
  }
  await createNoteFromTemplate(context, ref, selected);
}
