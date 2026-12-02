import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/device.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';

/// Clean note editor with auto-save.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId});

  final String? noteId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  Timer? _debounce;

  String? _noteId;
  DateTime _createdAt = DateTime.now();
  DateTime _updatedAt = DateTime.now();
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _noteId = widget.noteId;
    _load();
  }

  Future<void> _load() async {
    final String? id = widget.noteId;
    if (id == null) {
      _noteId = Uuid().v4();
      _loaded = true;
      if (mounted) setState(() {});
      return;
    }
    final Note? note = await ref.read(noteRepositoryProvider).getNote(id);
    if (note != null) {
      _titleController.text = note.title;
      _contentController.text = note.content;
      _createdAt = note.createdAt;
      _updatedAt = note.updatedAt;
    }
    _loaded = true;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _save);
  }

  Future<void> _save() async {
    if (_noteId == null) return;
    setState(() => _saving = true);
    final Note note = Note(
      id: _noteId!,
      title: _titleController.text.trim(),
      content: _contentController.text,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      deviceId: DeviceIdentity.id,
      syncStatus: SyncStatus.pending,
    );
    try {
      await ref.read(noteRepositoryProvider).save(note);
      _updatedAt = note.updatedAt;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.noteId == null ? 'New note' : 'Edit note'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.copy_outlined),
            tooltip: 'Copy content',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _contentController.text));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Content copied')));
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Center(
              child: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check, size: 18),
            ),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: _titleController,
                    onChanged: (_) => _scheduleSave(),
                    decoration: const InputDecoration(hintText: 'Title'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12.0),
                  Expanded(
                    child: TextField(
                      controller: _contentController,
                      onChanged: (_) => _scheduleSave(),
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(hintText: 'Start writing…', border: InputBorder.none),
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Text(
                    'Created ${_format(_createdAt)} · Updated ${_format(_updatedAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
    );
  }

  String _format(DateTime dt) => '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

