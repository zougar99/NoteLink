import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/sections.dart';
import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../providers/app_providers.dart';
import '../notes/note_card.dart';
import '../notes/note_editor_screen.dart';
import '../notes/note_actions.dart';
import '../templates/template_actions.dart';

/// Dashboard: greeting, quick stats, pinned notes and recent work.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<Note> notes = ref.watch(notesProvider).valueOrNull ?? const <Note>[];
    final List<Note> archived = ref.watch(archivedNotesProvider).valueOrNull ?? const <Note>[];
    final List<Note> trashed = ref.watch(trashedNotesProvider).valueOrNull ?? const <Note>[];
    final int images = ref.watch(imagesProvider).valueOrNull?.length ?? 0;
    final int files = ref.watch(filesProvider).valueOrNull?.length ?? 0;
    final List<Note> pinned = notes.where((Note note) => note.isPinned).take(3).toList();
    final List<Note> recent = notes.take(6).toList();
    final int favorites = notes.where((Note note) => note.isFavorite).length;
    final List<Note> reminders = notes.where((Note note) => note.reminderAt != null).toList()
      ..sort((Note a, Note b) => a.reminderAt!.compareTo(b.reminderAt!));

    void goTo(AppSection section) => ref.read(currentSectionProvider.notifier).state = section;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xxl),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(_greeting(), style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 2.0),
                  Text(formatDayDate(DateTime.now()), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            IconButton(
              tooltip: 'New note from template',
              onPressed: () => showTemplatePicker(context, ref),
              icon: const Icon(Icons.auto_awesome_outlined, size: 20.0),
            ),
            OutlinedButton.icon(
              onPressed: () => goTo(AppSection.notes),
              icon: const Icon(Icons.arrow_outward_rounded, size: 17.0),
              label: const Text('Open all notes'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            _StatTile(
              label: 'Notes',
              value: notes.length,
              icon: Icons.sticky_note_2_outlined,
              onTap: () => goTo(AppSection.notes),
            ),
            _StatTile(
              label: 'Pinned',
              value: pinnedCount(notes),
              icon: Icons.push_pin_outlined,
              onTap: () => goTo(AppSection.pinned),
            ),
            _StatTile(
              label: 'Favorites',
              value: favorites,
              icon: Icons.star_outline_rounded,
              onTap: () => goTo(AppSection.favorites),
            ),
            _StatTile(
              label: 'Archived',
              value: archived.length,
              icon: Icons.inventory_2_outlined,
              onTap: () => goTo(AppSection.archive),
            ),
            _StatTile(
              label: 'Images',
              value: images,
              icon: Icons.photo_library_outlined,
              onTap: () => goTo(AppSection.images),
            ),
            _StatTile(
              label: 'Files',
              value: files,
              icon: Icons.folder_open_outlined,
              onTap: () => goTo(AppSection.files),
            ),
            _StatTile(
              label: 'Trash',
              value: trashed.length,
              icon: Icons.delete_outline_rounded,
              onTap: () => goTo(AppSection.trash),
            ),
          ],
        ),
        if (notes.isEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          EmptyState(
            icon: Icons.edit_note_rounded,
            title: 'A quiet workspace',
            message: 'Notes, checklists and ideas land here. Everything stays on this device unless you choose to sync.',
            actionLabel: 'Write the first note',
            onAction: () => openNoteEditor(context),
          ),
        ],
        if (reminders.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'Reminders',
            subtitle: 'Notes with a scheduled reminder',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final Note note in reminders.take(4))
            _ReminderRow(
              note: note,
              onTap: () => openNoteEditor(context, noteId: note.id),
            ),
        ],
        if (pinned.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'Pinned',
            subtitle: 'Always one click away',
            trailing: TextButton(
              onPressed: () => goTo(AppSection.pinned),
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _NoteStrip(
            notes: pinned,
            onOpen: (Note note) => openNoteEditor(context, noteId: note.id),
            onAction: (Note note, NoteAction action) =>
                NoteActions.perform(context, ref, note, action),
          ),
        ],
        if (recent.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'Recent notes',
            subtitle: 'Most recently edited',
            trailing: TextButton(
              onPressed: () => goTo(AppSection.notes),
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _NoteStrip(
            notes: recent,
            onOpen: (Note note) => openNoteEditor(context, noteId: note.id),
            onAction: (Note note, NoteAction action) =>
                NoteActions.perform(context, ref, note, action),
          ),
        ],
      ],
    );
  }

  static int pinnedCount(List<Note> notes) => notes.where((Note note) => note.isPinned).length;

  static String _greeting() {
    final int hour = DateTime.now().hour;
    if (hour < 5) return 'Still awake';
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.note, required this.onTap});

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 10.0),
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.alarm_rounded, size: 17.0, color: theme.colorScheme.primary),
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
                      const SizedBox(height: 2.0),
                      Text(
                        formatFullDate(note.reminderAt!),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18.0, color: theme.iconTheme.color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SizedBox(
      width: 156.0,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 16.0, color: theme.colorScheme.primary),
                const Spacer(),
                Icon(Icons.arrow_outward_rounded, size: 12.0, color: theme.iconTheme.color?.withValues(alpha: 0.5)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('$value', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 2.0),
            Text(label, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _NoteStrip extends StatelessWidget {
  const _NoteStrip({required this.notes, required this.onOpen, required this.onAction});

  final List<Note> notes;
  final ValueChanged<Note> onOpen;
  final void Function(Note note, NoteAction action) onAction;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14.0,
      runSpacing: 14.0,
      children: <Widget>[
        for (final Note note in notes)
          SizedBox(
            width: 244.0,
            height: 212.0,
            child: NoteCard(
              key: ValueKey<String>(note.id),
              note: note,
              compact: true,
              onOpen: () => onOpen(note),
              onAction: (NoteAction action) => onAction(note, action),
            ),
          ),
      ],
    );
  }
}
