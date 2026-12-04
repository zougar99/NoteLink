import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/device.dart';
import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/media.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/organization.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import '../../services/note_io_service.dart';
import '../media/media_actions.dart';
import 'markdown_preview.dart';

/// Opens the editor over the shell with a short fade/slide transition.
Future<void> openNoteEditor(BuildContext context, {String? noteId}) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: AppMotion.base,
      reverseTransitionDuration: AppMotion.fast,
      pageBuilder: (BuildContext context, Animation<double> animation, Animation<double> secondary) {
        return NoteEditorScreen(noteId: noteId);
      },
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondary,
        Widget child,
      ) {
        final Animation<double> curved = CurvedAnimation(parent: animation, curve: AppMotion.standard);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.0, 0.015), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Note editor with autosave, Markdown authoring, preview and note properties.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId});

  final String? noteId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  final FocusNode _contentFocus = FocusNode(debugLabel: 'note-content');
  late final String _id;
  late final bool _isNew;

  Timer? _debounce;
  Note? _note;
  bool _loaded = false;
  bool _loadingContent = false;
  bool _dirty = false;
  bool _saving = false;
  bool _preview = false;
  DateTime? _savedAt;

  static const String _noCategory = '__none__';

  @override
  void initState() {
    super.initState();
    _id = widget.noteId ?? const Uuid().v4();
    _isNew = widget.noteId == null;
    _titleController = TextEditingController();
    _contentController = TextEditingController();
    _titleController.addListener(_onChanged);
    _contentController.addListener(_onChanged);
    if (_isNew) {
      _loaded = true;
    } else {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleController.removeListener(_onChanged);
    _contentController.removeListener(_onChanged);
    _contentFocus.dispose();
    if (_dirty && !_isEmpty) {
      // Persist on the way out without touching state after dispose.
      unawaited(ref.read(noteRepositoryProvider).save(_buildNote(DateTime.now())));
    }
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _isEmpty => _titleController.text.trim().isEmpty && _contentController.text.trim().isEmpty;

  Future<void> _load() async {
    final Note? note = await ref.read(noteRepositoryProvider).getNote(_id);
    if (!mounted) {
      return;
    }
    if (note != null) {
      _loadingContent = true;
      _note = note;
      _titleController.text = note.title;
      _contentController.text = note.content;
      _loadingContent = false;
    }
    setState(() => _loaded = true);
  }

  void _onChanged() {
    if (!_loaded || _loadingContent) {
      return;
    }
    if (!_dirty) {
      setState(() => _dirty = true);
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () => _save());
  }

  Note _buildNote(DateTime now) {
    final Note base = _note ??
        Note(
          id: _id,
          title: '',
          content: '',
          createdAt: now,
          updatedAt: now,
          deviceId: DeviceIdentity.id,
          syncStatus: SyncStatus.pending,
        );
    return base.copyWith(
      title: _titleController.text.trim(),
      content: _contentController.text,
      updatedAt: now,
      syncStatus: SyncStatus.pending,
    );
  }

  Future<void> _save({bool force = false}) async {
    if (!force && !_dirty) {
      return;
    }
    if (_isEmpty && _note == null) {
      return;
    }
    _debounce?.cancel();
    if (mounted) {
      setState(() => _saving = true);
    }
    final DateTime now = DateTime.now();
    final Note note = _buildNote(now);
    try {
      await ref.read(noteRepositoryProvider).save(note);
      _note = note;
      _dirty = false;
      _savedAt = now;
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<Note?> _ensureSaved() async {
    await _save(force: true);
    return _note;
  }

  Future<void> _close() async {
    await _save();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _togglePin() async {
    final Note? note = await _ensureSaved();
    if (note == null || !mounted) {
      return;
    }
    final bool value = !note.isPinned;
    await ref.read(noteRepositoryProvider).setPinned(note.id, value);
    if (!mounted) {
      return;
    }
    setState(() => _note = note.copyWith(isPinned: value));
    AppToast.show(context, value ? 'Pinned' : 'Unpinned');
  }

  Future<void> _toggleFavorite() async {
    final Note? note = await _ensureSaved();
    if (note == null || !mounted) {
      return;
    }
    final bool value = !note.isFavorite;
    await ref.read(noteRepositoryProvider).setFavorite(note.id, value);
    if (!mounted) {
      return;
    }
    setState(() => _note = note.copyWith(isFavorite: value));
    AppToast.show(context, value ? 'Added to favorites' : 'Removed from favorites');
  }

  Future<void> _archive() async {
    final Note? note = await _ensureSaved();
    if (note == null || !mounted) {
      return;
    }
    await ref.read(noteRepositoryProvider).setArchived(note.id, true);
    if (mounted) {
      Navigator.of(context).pop();
      AppToast.show(context, 'Note archived');
    }
  }

  Future<void> _delete() async {
    final Note? note = await _ensureSaved();
    if (!mounted) {
      return;
    }
    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Move to trash?',
      message: 'You can restore “${_titleController.text.trim().isEmpty ? 'Untitled note' : _titleController.text.trim()}” from Recently Deleted.',
      confirmLabel: 'Move to trash',
    );
    if (!confirmed || !mounted) {
      return;
    }
    if (note != null) {
      await ref.read(noteRepositoryProvider).softDelete(note.id);
    }
    if (mounted) {
      Navigator.of(context).pop();
      AppToast.show(context, 'Moved to trash');
    }
  }

  Future<void> _setColor(int? color) async {
    final Note? note = await _ensureSaved();
    if (note == null || !mounted) {
      return;
    }
    await ref.read(noteRepositoryProvider).setColor(note.id, color);
    if (mounted) {
      setState(() => _note = note.copyWith(color: color, clearColor: color == null));
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: _contentController.text));
    if (mounted) {
      AppToast.show(context, 'Note text copied', kind: ToastKind.success);
    }
  }

  // ---------------------------------------------------------------------------
  // Markdown authoring helpers
  // ---------------------------------------------------------------------------

  void _wrapSelection(String before, String after) {
    final TextEditingValue value = _contentController.value;
    final TextSelection selection = value.selection;
    final String text = value.text;
    if (!selection.isValid) {
      _contentController.text = '$text$before$after';
      _contentController.selection = TextSelection.collapsed(offset: _contentController.text.length - after.length);
      _contentFocus.requestFocus();
      return;
    }
    final String selected = text.substring(selection.start, selection.end);
    final String replacement = '$before$selected$after';
    final String updated = text.replaceRange(selection.start, selection.end, replacement);
    final int caret = selection.start + before.length + selected.length;
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: caret),
    );
    _contentFocus.requestFocus();
  }

  void _prefixCurrentLine(String prefix) {
    final TextEditingValue value = _contentController.value;
    final String text = value.text;
    final int caret = value.selection.isValid ? value.selection.start : text.length;
    final int lineStart = text.lastIndexOf('\n', caret == 0 ? 0 : caret - 1) + 1;
    final String linePrefix = caret >= lineStart ? text.substring(lineStart, caret) : '';
    final bool already = linePrefix.startsWith(prefix);
    final String updated = already
        ? text.replaceRange(lineStart, lineStart + prefix.length, '')
        : text.replaceRange(lineStart, lineStart, prefix);
    final int newCaret = already ? caret - prefix.length : caret + prefix.length;
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: newCaret.clamp(0, updated.length)),
    );
    _contentFocus.requestFocus();
  }

  void _insertBlock(String block) {
    final TextEditingValue value = _contentController.value;
    final String text = value.text;
    final int caret = value.selection.isValid ? value.selection.start : text.length;
    final bool needsLeadingBreak = caret > 0 && text[caret - 1] != '\n';
    final String insertion = '${needsLeadingBreak ? '\n' : ''}$block';
    final String updated = text.replaceRange(caret, caret, insertion);
    _contentController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: caret + insertion.length),
    );
    _contentFocus.requestFocus();
  }

  // ---------------------------------------------------------------------------
  // Tags, category and version history
  // ---------------------------------------------------------------------------

  Widget _buildTagsRow(ThemeData theme) {
    final List<Tag> tags = ref.watch(noteTagsProvider(_id)).valueOrNull ?? const <Tag>[];
    return Wrap(
      spacing: 6.0,
      runSpacing: 6.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final Tag tag in tags)
          InputChip(
            label: Text(tag.name),
            labelStyle: theme.textTheme.labelSmall,
            onDeleted: () => _removeTag(tag),
            deleteIcon: const Icon(Icons.close_rounded, size: 13.0),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: tag.color == null ? null : Color(tag.color!).withValues(alpha: 0.14),
            side: BorderSide(color: tag.color == null ? theme.dividerColor : Color(tag.color!)),
          ),
        ActionChip(
          avatar: const Icon(Icons.add_rounded, size: 13.0),
          label: const Text('Tag'),
          labelStyle: theme.textTheme.labelSmall,
          onPressed: _pickTags,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  Future<void> _removeTag(Tag tag) async {
    final List<Tag> current = ref.read(noteTagsProvider(_id)).valueOrNull ?? const <Tag>[];
    await ref.read(noteMetaDaoProvider).setTagsForNote(
          _id,
          current.where((Tag item) => item.id != tag.id).map((Tag item) => item.id),
        );
  }

  Future<void> _pickTags() async {
    final Note? saved = await _ensureSaved();
    if (saved == null || !mounted) {
      return;
    }
    final List<Tag> known = List<Tag>.of(await ref.read(noteMetaDaoProvider).getTags());
    final Set<String> selected = <String>{
      for (final Tag tag in ref.read(noteTagsProvider(_id)).valueOrNull ?? const <Tag>[]) tag.id,
    };
    if (!mounted) {
      return;
    }
    final TextEditingController newTag = TextEditingController();
    final Set<String>? result = await showDialog<Set<String>>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocalState) {
            return AlertDialog(
              title: const Text('Tags'),
              content: SizedBox(
                width: 420.0,
                height: 360.0,
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: known.isEmpty
                          ? Center(
                              child: Text(
                                'No tags yet — create one below.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            )
                          : ListView.builder(
                              itemCount: known.length,
                              itemBuilder: (BuildContext context, int index) {
                                final Tag tag = known[index];
                                return CheckboxListTile(
                                  value: selected.contains(tag.id),
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(tag.name),
                                  secondary: tag.color == null
                                      ? null
                                      : Icon(Icons.sell_rounded, size: 15.0, color: Color(tag.color!)),
                                  onChanged: (bool? value) {
                                    setLocalState(() {
                                      if (value == true) {
                                        selected.add(tag.id);
                                      } else {
                                        selected.remove(tag.id);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: newTag,
                            decoration: const InputDecoration(hintText: 'New tag name', isDense: true),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Create tag',
                          onPressed: () async {
                            final String name = newTag.text.trim();
                            if (name.isEmpty) {
                              return;
                            }
                            final Tag created = await ref.read(noteMetaDaoProvider).createTag(name);
                            newTag.clear();
                            setLocalState(() {
                              known.add(created);
                              selected.add(created.id);
                            });
                          },
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(selected),
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
    newTag.dispose();
    if (result == null) {
      return;
    }
    await ref.read(noteMetaDaoProvider).setTagsForNote(_id, result);
  }

  Future<void> _setCategory(String? categoryId) async {
    await _ensureSaved();
    await ref.read(noteRepositoryProvider).setCategory(_id, categoryId);
    if (!mounted) {
      return;
    }
    setState(() {
      _note = _note?.copyWith(categoryId: categoryId, clearCategory: categoryId == null);
    });
  }

  Future<void> _pickReminder() async {
    final Note? saved = await _ensureSaved();
    if (!mounted || saved == null) {
      return;
    }
    final DateTime base = _note?.reminderAt ?? DateTime.now().add(const Duration(hours: 1));
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) {
      return;
    }
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) {
      return;
    }
    final DateTime at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    await ref.read(noteRepositoryProvider).setReminder(_id, at);
    if (!mounted) {
      return;
    }
    setState(() {
      _note = _note?.copyWith(reminderAt: at, reminderNotified: false);
    });
    AppToast.show(context, 'Reminder set for ${formatFullDate(at)}', kind: ToastKind.success);
  }

  Future<void> _clearReminder() async {
    await _ensureSaved();
    await ref.read(noteRepositoryProvider).setReminder(_id, null);
    if (mounted) {
      setState(() {
        _note = _note?.copyWith(clearReminder: true);
      });
    }
  }

  Widget _buildCategoryControl(ThemeData theme) {
    final List<Category> categories = ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    Category? current;
    for (final Category category in categories) {
      if (category.id == _note?.categoryId) {
        current = category;
      }
    }
    return PopupMenuButton<String>(
      tooltip: 'Category',
      onSelected: (String value) => _setCategory(value == _noCategory ? null : value),
      itemBuilder: (BuildContext context) {
        return <PopupMenuEntry<String>>[
          const PopupMenuItem<String>(value: _noCategory, child: Text('No category')),
          for (final Category category in categories)
            PopupMenuItem<String>(
              value: category.id,
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.folder_rounded,
                    size: 15.0,
                    color: category.color == null ? null : Color(category.color!),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(category.name),
                ],
              ),
            ),
        ];
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.folder_outlined, size: 15.0),
          const SizedBox(width: 6.0),
          Text(current?.name ?? 'No category', style: theme.textTheme.bodySmall),
          const Icon(Icons.arrow_drop_down_rounded, size: 16.0),
        ],
      ),
    );
  }

  Future<void> _saveVersion() async {
    final Note? note = _note;
    if (note == null) {
      return;
    }
    await ref.read(noteMetaDaoProvider).recordRevision(
          noteId: note.id,
          title: note.title,
          content: note.content,
          occurredAt: DateTime.now(),
          force: true,
        );
    if (mounted) {
      AppToast.show(context, 'Version saved', kind: ToastKind.success);
    }
  }

  Future<void> _showHistory() async {
    await _ensureSaved();
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Version history'),
          contentPadding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0.0),
          content: SizedBox(
            width: 560.0,
            height: 380.0,
            child: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? child) {
                final List<NoteRevision> revisions =
                    ref.watch(revisionsProvider(_id)).valueOrNull ?? const <NoteRevision>[];
                if (revisions.isEmpty) {
                  return Center(
                    child: Text(
                      'No saved versions yet.\nVersions are created as you edit (at most every two minutes).',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                }
                return ListView.separated(
                  itemCount: revisions.length,
                  separatorBuilder: (BuildContext context, int index) => const Divider(height: 1.0),
                  itemBuilder: (BuildContext context, int index) {
                    final NoteRevision revision = revisions[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(formatFullDate(revision.createdAt)),
                      subtitle: Text(revision.preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: TextButton(
                        onPressed: () async {
                          Navigator.of(dialogContext).pop();
                          await _restoreRevision(revision);
                        },
                        child: const Text('Restore'),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _restoreRevision(NoteRevision revision) async {
    final bool confirmed = await AppDialog.confirm(
      context,
      title: 'Restore this version?',
      message: 'The current text is saved as a version before the older content is applied.',
      confirmLabel: 'Restore',
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _saveVersion();
    _titleController.text = revision.title;
    _contentController.text = revision.content;
    _dirty = true;
    await _save(force: true);
    if (mounted) {
      AppToast.show(context, 'Version restored', kind: ToastKind.success);
    }
  }

  // ---------------------------------------------------------------------------
  // Attachments
  // ---------------------------------------------------------------------------

  Widget _buildAttachmentsRow(ThemeData theme) {
    final List<MediaItem> items =
        ref.watch(noteMediaProvider(_id)).valueOrNull ?? const <MediaItem>[];
    return Wrap(
      spacing: 6.0,
      runSpacing: 6.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final MediaItem item in items)
          InputChip(
            avatar: Icon(MediaActions.iconFor(item), size: 14.0),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200.0),
              child: Text(item.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            labelStyle: theme.textTheme.labelSmall,
            tooltip: '${item.kind.label} · ${item.sizeLabel}',
            onPressed: () => MediaActions.openWithSystem(context, item),
            onDeleted: () => _detach(item),
            deleteIcon: const Icon(Icons.close_rounded, size: 13.0),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ActionChip(
          avatar: const Icon(Icons.attach_file_rounded, size: 13.0),
          label: const Text('Attach'),
          labelStyle: theme.textTheme.labelSmall,
          onPressed: _pickAttachment,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  Future<void> _detach(MediaItem item) async {
    await ref.read(mediaRepositoryProvider).setNote(item, null);
    if (mounted) {
      AppToast.show(context, 'Moved back to the Smart Inbox');
    }
  }

  Future<void> _pickAttachment() async {
    final Note? saved = await _ensureSaved();
    if (!mounted) {
      return;
    }
    if (saved == null) {
      AppToast.show(context, 'Write something first — an empty note is not saved.',
          kind: ToastKind.warning);
      return;
    }
    final List<MediaItem> inbox = ref.read(inboxMediaProvider).valueOrNull ?? const <MediaItem>[];
    final Object? result = await showDialog<Object>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Attach media'),
          content: SizedBox(
            width: 460.0,
            height: 340.0,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: inbox.isEmpty
                      ? Center(
                          child: Text(
                            'The Smart Inbox is empty.\nImport a file below to attach it.',
                            textAlign: TextAlign.center,
                            style: Theme.of(dialogContext).textTheme.bodySmall,
                          ),
                        )
                      : ListView.builder(
                          itemCount: inbox.length,
                          itemBuilder: (BuildContext context, int index) {
                            final MediaItem item = inbox[index];
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(MediaActions.iconFor(item), size: 18.0),
                              title: Text(item.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${item.kind.label} · ${item.sizeLabel}'),
                              onTap: () => Navigator.of(dialogContext).pop(item),
                            );
                          },
                        ),
                ),
                const Divider(height: 1.0),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.upload_file_outlined, size: 18.0),
                  title: const Text('Import a file from this PC…'),
                  onTap: () => Navigator.of(dialogContext).pop('import'),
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
    if (result == null || !mounted) {
      return;
    }
    if (result == 'import') {
      try {
        final List<XFile> picked = await openFiles(confirmButtonText: 'Attach');
        if (picked.isEmpty || !mounted) {
          return;
        }
        await ref.read(mediaRepositoryProvider).importFiles(
              picked.map((XFile file) => File(file.path)),
              noteId: _id,
            );
        if (mounted) {
          AppToast.show(
            context,
            'Attached ${picked.length} file${picked.length == 1 ? '' : 's'}',
            kind: ToastKind.success,
          );
        }
      } catch (error) {
        if (mounted) {
          AppToast.show(context, 'Could not import: $error', kind: ToastKind.error);
        }
      }
      return;
    }
    if (result is MediaItem) {
      await ref.read(mediaRepositoryProvider).setNote(result, _id);
      if (mounted) {
        AppToast.show(context, 'Attached to this note', kind: ToastKind.success);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Linked notes
  // ---------------------------------------------------------------------------

  Widget _buildLinkedRow(ThemeData theme) {
    final List<Note> links = ref.watch(linkedNotesProvider(_id)).valueOrNull ?? const <Note>[];
    return Wrap(
      spacing: 6.0,
      runSpacing: 6.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final Note note in links)
          InputChip(
            avatar: const Icon(Icons.link_rounded, size: 14.0),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200.0),
              child: Text(
                note.title.trim().isEmpty ? 'Untitled note' : note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            labelStyle: theme.textTheme.labelSmall,
            onPressed: () => openNoteEditor(context, noteId: note.id),
            onDeleted: () => _removeLink(note),
            deleteIcon: const Icon(Icons.close_rounded, size: 13.0),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ActionChip(
          avatar: const Icon(Icons.add_link_rounded, size: 13.0),
          label: const Text('Link note'),
          labelStyle: theme.textTheme.labelSmall,
          onPressed: _pickLinkedNote,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  Widget _buildBacklinks(ThemeData theme) {
    final List<Note> backlinks =
        ref.watch(backlinksProvider(_id)).valueOrNull ?? const <Note>[];
    if (backlinks.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpacing.md),
        Text('Referenced by', style: theme.textTheme.labelMedium),
        const SizedBox(height: 4.0),
        for (final Note note in backlinks)
          InkWell(
            onTap: () => openNoteEditor(context, noteId: note.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3.0),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.link_rounded, size: 14.0),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      note.title.trim().isEmpty ? 'Untitled note' : note.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _removeLink(Note linked) async {
    await ref.read(noteLinksDaoProvider).removeLink(_id, linked.id);
  }

  Future<void> _pickLinkedNote() async {
    final Note? saved = await _ensureSaved();
    if (!mounted) {
      return;
    }
    if (saved == null) {
      AppToast.show(context, 'Write something first — an empty note is not saved.',
          kind: ToastKind.warning);
      return;
    }
    final List<Note> candidates = (ref.read(notesProvider).valueOrNull ?? const <Note>[])
        .where((Note note) => note.id != _id)
        .toList(growable: false);
    if (candidates.isEmpty) {
      AppToast.show(context, 'Create another note first, then link them.',
          kind: ToastKind.warning);
      return;
    }
    final TextEditingController search = TextEditingController();
    final Note? chosen = await showDialog<Note>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocalState) {
            final String query = search.text.trim().toLowerCase();
            final List<Note> visible = query.isEmpty
                ? candidates
                : candidates
                    .where((Note note) =>
                        note.title.toLowerCase().contains(query) ||
                        note.content.toLowerCase().contains(query))
                    .toList(growable: false);
            return AlertDialog(
              title: const Text('Link a note'),
              content: SizedBox(
                width: 460.0,
                height: 360.0,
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
                                    note.preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () => Navigator.of(dialogContext).pop(note),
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
    );
    search.dispose();
    if (chosen == null || !mounted) {
      return;
    }
    await ref.read(noteLinksDaoProvider).addLink(_id, chosen.id);
  }

  Future<void> _exportNote({required bool markdown}) async {
    final Note? note = await _ensureSaved();
    if (note == null || !mounted) {
      return;
    }
    final String extension = markdown ? 'md' : 'txt';
    final String text = markdown ? noteToMarkdown(note) : noteToPlainText(note);
    try {
      final FileSaveLocation? location = await getSaveLocation(
        suggestedName: safeFileName(_titleController.text, extension: extension),
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(
            label: markdown ? 'Markdown' : 'Text',
            extensions: <String>[extension],
          ),
        ],
        confirmButtonText: 'Export',
      );
      if (location == null || !mounted) {
        return;
      }
      await writeNoteFile(File(location.path), text);
      if (mounted) {
        AppToast.show(context, 'Exported to ${location.path}', kind: ToastKind.success);
      }
    } catch (error) {
      if (mounted) {
        AppToast.show(context, 'Export failed: $error', kind: ToastKind.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => _save(force: true),
        const SingleActivator(LogicalKeyboardKey.keyP, control: true, shift: true): () =>
            setState(() => _preview = !_preview),
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: Column(
            children: <Widget>[
              Container(
                height: 60.0,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: theme.dividerColor)),
                ),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool narrow = constraints.maxWidth < 640.0;
                    return Row(
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Back to notes',
                          onPressed: _close,
                          icon: const Icon(Icons.arrow_back_rounded, size: 19.0),
                        ),
                        const SizedBox(width: 4.0),
                        if (narrow)
                          Expanded(
                            child: Text(
                              _isNew ? 'New note' : 'Note',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium,
                            ),
                          )
                        else
                          Text(_isNew ? 'New note' : 'Note', style: theme.textTheme.titleMedium),
                        const SizedBox(width: AppSpacing.sm),
                        _SaveStatus(saving: _saving, dirty: _dirty, savedAt: _savedAt),
                        if (!narrow) ...<Widget>[
                          const Spacer(),
                          IconButton(
                            tooltip: _note?.isPinned == true ? 'Unpin' : 'Pin',
                            onPressed: _togglePin,
                            icon: Icon(
                              _note?.isPinned == true ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                              size: 19.0,
                              color: _note?.isPinned == true ? scheme.primary : null,
                            ),
                          ),
                          IconButton(
                            tooltip: _note?.isFavorite == true ? 'Remove favorite' : 'Favorite',
                            onPressed: _toggleFavorite,
                            icon: Icon(
                              _note?.isFavorite == true ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 19.0,
                              color: _note?.isFavorite == true ? AppPalette.warning : null,
                            ),
                          ),
                          IconButton(
                            tooltip: _preview ? 'Edit (Ctrl+Shift+P)' : 'Preview (Ctrl+Shift+P)',
                            onPressed: () => setState(() => _preview = !_preview),
                            icon: Icon(
                              _preview ? Icons.edit_outlined : Icons.visibility_outlined,
                              size: 19.0,
                              color: _preview ? scheme.primary : null,
                            ),
                          ),
                        ] else
                          const Spacer(),
                        PopupMenuButton<String>(
                          tooltip: 'More actions',
                          onSelected: (String value) {
                            switch (value) {
                              case 'preview':
                                setState(() => _preview = !_preview);
                              case 'pin':
                                _togglePin();
                              case 'favorite':
                                _toggleFavorite();
                              case 'history':
                                _showHistory();
                              case 'saveVersion':
                                _saveVersion();
                              case 'exportMd':
                                _exportNote(markdown: true);
                              case 'exportTxt':
                                _exportNote(markdown: false);
                              case 'archive':
                                _archive();
                              case 'copy':
                                _copyText();
                              case 'delete':
                                _delete();
                            }
                          },
                          itemBuilder: (BuildContext context) {
                            return <PopupMenuEntry<String>>[
                              if (narrow) ...<PopupMenuEntry<String>>[
                                PopupMenuItem<String>(
                                  value: 'preview',
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        _preview ? Icons.edit_outlined : Icons.visibility_outlined,
                                        size: 17.0,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(_preview ? 'Edit text' : 'Preview'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem<String>(
                                  value: 'pin',
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        _note?.isPinned == true
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        size: 17.0,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(_note?.isPinned == true ? 'Unpin' : 'Pin'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem<String>(
                                  value: 'favorite',
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        _note?.isFavorite == true
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        size: 17.0,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(_note?.isFavorite == true ? 'Remove favorite' : 'Favorite'),
                                    ],
                                  ),
                                ),
                                const PopupMenuDivider(),
                              ],
                              const PopupMenuItem<String>(
                                value: 'history',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.history_rounded, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Version history'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'saveVersion',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.bookmark_add_outlined, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Save version'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'exportMd',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.file_download_outlined, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Export as Markdown…'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'exportTxt',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.description_outlined, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Export as text…'),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              const PopupMenuItem<String>(
                                value: 'copy',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.content_copy_rounded, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Copy text'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'archive',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.inventory_2_outlined, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Archive'),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              const PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.delete_outline_rounded, size: 17.0),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Move to trash'),
                                  ],
                                ),
                              ),
                            ];
                          },
                        ),
                        if (!narrow) ...<Widget>[
                          const SizedBox(width: AppSpacing.xs),
                          FilledButton(
                            onPressed: _close,
                            child: const Text('Done'),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                      ],
                    );
                  },
                ),
              ),
              Expanded(
                child: !_loaded
                    ? const Center(child: CircularProgressIndicator())
                    : LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints constraints) {
                          final bool wide = constraints.maxWidth >= 1040.0;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(child: _buildEditor(theme)),
                              if (wide) ...<Widget>[
                                VerticalDivider(width: 1.0, color: theme.dividerColor),
                                SizedBox(width: 280.0, child: _buildDetails(theme)),
                              ],
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, 0.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _titleController,
                autofocus: _isNew,
                style: theme.textTheme.headlineSmall,
                maxLines: 2,
                minLines: 1,
                decoration: const InputDecoration(
                  hintText: 'Untitled note',
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(height: 4.0),
              Row(
                children: <Widget>[
                  Text(
                    _dirty ? 'Unsaved changes' : 'Edited ${formatNoteDate(_note?.updatedAt ?? DateTime.now())}',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text('·', style: theme.textTheme.labelSmall),
                  const SizedBox(width: AppSpacing.sm),
                  Text('${wordCount(_contentController.text)} words', style: theme.textTheme.labelSmall),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _buildTagsRow(theme),
              const SizedBox(height: 6.0),
              _buildAttachmentsRow(theme),
              const SizedBox(height: 6.0),
              _buildLinkedRow(theme),
            ],
          ),
        ),
        if (!_preview)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Wrap(
              spacing: 2.0,
              children: <Widget>[
                _ToolButton(icon: Icons.format_bold_rounded, tooltip: 'Bold', onTap: () => _wrapSelection('**', '**')),
                _ToolButton(icon: Icons.format_italic_rounded, tooltip: 'Italic', onTap: () => _wrapSelection('*', '*')),
                _ToolButton(
                  icon: Icons.format_strikethrough_rounded,
                  tooltip: 'Strikethrough',
                  onTap: () => _wrapSelection('~~', '~~'),
                ),
                _ToolButton(icon: Icons.code_rounded, tooltip: 'Inline code', onTap: () => _wrapSelection('`', '`')),
                const _ToolDivider(),
                _ToolButton(icon: Icons.title_rounded, tooltip: 'Heading', onTap: () => _prefixCurrentLine('# ')),
                _ToolButton(
                  icon: Icons.format_list_bulleted_rounded,
                  tooltip: 'Bullet list',
                  onTap: () => _prefixCurrentLine('- '),
                ),
                _ToolButton(
                  icon: Icons.format_list_numbered_rounded,
                  tooltip: 'Numbered list',
                  onTap: () => _prefixCurrentLine('1. '),
                ),
                _ToolButton(
                  icon: Icons.checklist_rounded,
                  tooltip: 'Checklist item',
                  onTap: () => _prefixCurrentLine('- [ ] '),
                ),
                _ToolButton(
                  icon: Icons.format_quote_rounded,
                  tooltip: 'Quote',
                  onTap: () => _prefixCurrentLine('> '),
                ),
                _ToolButton(
                  icon: Icons.horizontal_rule_rounded,
                  tooltip: 'Divider',
                  onTap: () => _insertBlock('---\n'),
                ),
              ],
            ),
          ),
        Divider(height: 1.0, color: theme.dividerColor),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.lg),
            child: _preview
                ? MarkdownPreview(markdown: _contentController.text)
                : TextField(
                    controller: _contentController,
                    focusNode: _contentFocus,
                    expands: true,
                    maxLines: null,
                    minLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    style: theme.textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      hintText: 'Start writing…',
                      border: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetails(ThemeData theme) {
    final int characters = _contentController.text.length;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: <Widget>[
        Text('Details', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.md),
        _DetailRow(label: 'Created', value: formatFullDate(_note?.createdAt ?? DateTime.now())),
        _DetailRow(label: 'Updated', value: formatFullDate(_note?.updatedAt ?? DateTime.now())),
        _DetailRow(label: 'Words', value: '${wordCount(_contentController.text)}'),
        _DetailRow(label: 'Characters', value: '$characters'),
        _DetailRow(label: 'Status', value: _statusLabel()),
        _DetailRow(
          label: 'Reminder',
          value: _note?.reminderAt == null ? 'None' : formatFullDate(_note!.reminderAt!),
        ),
        Row(
          children: <Widget>[
            TextButton.icon(
              onPressed: _pickReminder,
              icon: const Icon(Icons.alarm_add_rounded, size: 16.0),
              label: Text(_note?.reminderAt == null ? 'Set reminder' : 'Change reminder'),
            ),
            if (_note?.reminderAt != null)
              IconButton(
                tooltip: 'Clear reminder',
                onPressed: _clearReminder,
                icon: const Icon(Icons.alarm_off_rounded, size: 16.0),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Category', style: theme.textTheme.labelMedium),
        const SizedBox(height: 4.0),
        _buildCategoryControl(theme),
        _buildBacklinks(theme),
        const SizedBox(height: AppSpacing.lg),
        Text('Card color', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            _ColorDot(color: null, selected: _note?.color == null, onTap: () => _setColor(null)),
            for (final Color color in <Color>[
              AppPalette.accentRed,
              AppPalette.accentBlue,
              AppPalette.accentGreen,
              AppPalette.accentAmber,
              AppPalette.accentViolet,
              AppPalette.accentTeal,
            ])
              _ColorDot(
                color: color,
                selected: _note?.color == color.toARGB32(),
                onTap: () => _setColor(color.toARGB32()),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Markdown shortcuts\n**bold**  *italic*  ~~strike~~  `code`\n# Heading  - list  - [ ] task  > quote',
          style: theme.textTheme.labelSmall?.copyWith(height: 1.6),
        ),
      ],
    );
  }

  String _statusLabel() {
    if (_saving) {
      return 'Saving…';
    }
    if (_dirty) {
      return 'Unsaved';
    }
    final SyncStatus status = _note?.syncStatus ?? SyncStatus.pending;
    switch (status) {
      case SyncStatus.synced:
        return 'Saved locally';
      case SyncStatus.pending:
        return 'Saved locally';
      case SyncStatus.failed:
        return 'Saved locally · sync failed';
    }
  }
}

class _SaveStatus extends StatelessWidget {
  const _SaveStatus({required this.saving, required this.dirty, required this.savedAt});

  final bool saving;
  final bool dirty;
  final DateTime? savedAt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color;
    final String label;
    if (saving) {
      color = AppPalette.warning;
      label = 'Saving…';
    } else if (dirty) {
      color = AppPalette.warning;
      label = 'Unsaved';
    } else {
      color = AppPalette.success;
      label = savedAt == null ? 'Saved' : 'Saved ${formatNoteDate(savedAt!)}';
    }
    return Row(
      children: <Widget>[
        Container(
          width: 6.0,
          height: 6.0,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6.0),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 88.0,
            child: Text(label, style: theme.textTheme.labelMedium),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});

  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Tooltip(
      message: color == null ? 'Default' : 'Use this color',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          width: 26.0,
          height: 26.0,
          decoration: BoxDecoration(
            color: color ?? theme.cardTheme.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? theme.colorScheme.primary : theme.dividerColor,
              width: selected ? 2.0 : 1.0,
            ),
          ),
          child: color == null
              ? Icon(Icons.block_rounded, size: 13.0, color: theme.iconTheme.color)
              : null,
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.all(7.0),
          child: Icon(icon, size: 17.0, color: Theme.of(context).iconTheme.color),
        ),
      ),
    );
  }
}

class _ToolDivider extends StatelessWidget {
  const _ToolDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1.0,
      height: 18.0,
      margin: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 8.0),
      color: Theme.of(context).dividerColor,
    );
  }
}
