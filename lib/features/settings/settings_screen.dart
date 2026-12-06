import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_version.dart';
import '../../core/constants.dart';
import '../../core/device.dart';
import '../../data/dao/templates_dao.dart';
import '../../design/components.dart';
import '../../design/theme.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/note_template.dart';
import '../../domain/entities/sync_status.dart';
import '../../providers/app_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/update_provider.dart';
import '../../services/app_lock_service.dart';
import '../../services/note_io_service.dart';
import '../../services/update_service.dart';

/// Settings with only implemented options.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AppSettings settings = ref.watch(settingsProvider);
    final List<Note> notes = ref.watch(notesProvider).valueOrNull ?? const <Note>[];
    final int archived = ref.watch(archivedNotesProvider).valueOrNull?.length ?? 0;
    final int trashed = ref.watch(trashedNotesProvider).valueOrNull?.length ?? 0;
    final int images = ref.watch(imagesProvider).valueOrNull?.length ?? 0;
    final int audio = ref.watch(audioProvider).valueOrNull?.length ?? 0;
    final int files = ref.watch(filesProvider).valueOrNull?.length ?? 0;
    final int inbox = ref.watch(inboxMediaProvider).valueOrNull?.length ?? 0;
    final List<NoteTemplate> customTemplates =
        ref.watch(customTemplatesProvider).valueOrNull ?? const <NoteTemplate>[];
    final List<NoteTemplate> templates = combineTemplates(customTemplates);

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xxl),
      children: <Widget>[
        Text('Settings', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 2.0),
        Text('Appearance, storage and data — nothing that is not implemented.', style: theme.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        _SettingsSection(
          title: 'Appearance',
          children: <Widget>[
            _SettingRow(
              title: 'Theme',
              subtitle: 'Follow Windows or force light/dark',
              trailing: SegmentedButton<ThemeMode>(
                segments: const <ButtonSegment<ThemeMode>>[
                  ButtonSegment<ThemeMode>(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment<ThemeMode>(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment<ThemeMode>(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: <ThemeMode>{settings.themeMode},
                showSelectedIcon: false,
                onSelectionChanged: (Set<ThemeMode> value) =>
                    ref.read(settingsProvider.notifier).setThemeMode(value.first),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Accent color',
              subtitle: 'Used for highlights, selection and focus',
              trailing: Wrap(
                spacing: AppSpacing.xs,
                children: <Widget>[
                  for (final AccentChoice choice in AppTheme.accents)
                    _AccentSwatch(
                      choice: choice,
                      selected: settings.accentKey == choice.key,
                      onTap: () => ref.read(settingsProvider.notifier).setAccent(choice.key),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Card size',
              subtitle: 'How large notes appear in the grid',
              trailing: SegmentedButton<NoteCardSize>(
                segments: const <ButtonSegment<NoteCardSize>>[
                  ButtonSegment<NoteCardSize>(value: NoteCardSize.small, label: Text('S')),
                  ButtonSegment<NoteCardSize>(value: NoteCardSize.medium, label: Text('M')),
                  ButtonSegment<NoteCardSize>(value: NoteCardSize.large, label: Text('L')),
                ],
                selected: <NoteCardSize>{settings.cardSize},
                showSelectedIcon: false,
                onSelectionChanged: (Set<NoteCardSize> value) =>
                    ref.read(settingsProvider.notifier).setCardSize(value.first),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Default layout',
              subtitle: 'Grid of square cards or a compact list',
              trailing: SegmentedButton<bool>(
                segments: const <ButtonSegment<bool>>[
                  ButtonSegment<bool>(value: true, label: Text('Grid')),
                  ButtonSegment<bool>(value: false, label: Text('List')),
                ],
                selected: <bool>{settings.gridView},
                showSelectedIcon: false,
                onSelectionChanged: (Set<bool> value) =>
                    ref.read(settingsProvider.notifier).setGridView(value.first),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: 'Storage',
          children: <Widget>[
            _SettingRow(title: 'Notes', subtitle: 'Active notes on this device', trailing: Text('${notes.length}')),
            _SettingRow(title: 'Archived', subtitle: 'Kept out of the main lists', trailing: Text('$archived')),
            _SettingRow(title: 'Recently deleted', subtitle: 'Restorable from the trash', trailing: Text('$trashed')),
            _SettingRow(title: 'Images', subtitle: 'Photos in the media folder', trailing: Text('$images')),
            _SettingRow(title: 'Audio', subtitle: 'Recordings in the media folder', trailing: Text('$audio')),
            _SettingRow(title: 'Files', subtitle: 'Documents and attachments', trailing: Text('$files')),
            _SettingRow(title: 'Smart Inbox', subtitle: 'Media not filed yet', trailing: Text('$inbox')),
            const SizedBox(height: AppSpacing.sm),
            FutureBuilder<int>(
              future: ref.read(attachmentsDaoProvider).totalBytes(),
              builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
                final String label = snapshot.hasData
                    ? _bytesLabel(snapshot.data!)
                    : 'Calculating…';
                return _SettingRow(
                  title: 'Media size',
                  subtitle: 'Bytes stored for images, audio and files',
                  trailing: Text(label),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            FutureBuilder<Directory>(
              future: getApplicationSupportDirectory(),
              builder: (BuildContext context, AsyncSnapshot<Directory> snapshot) {
                final String path = snapshot.data?.path ?? 'Loading…';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Application data folder', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2.0),
                    SelectableText(path, style: theme.textTheme.bodySmall),
                  ],
                );
              },
            ),
          ],
        ),
        _SettingsSection(
          title: 'Data',
          children: <Widget>[
            _SettingRow(
              title: 'Export backup',
              subtitle: 'Writes a versioned JSON file with every note',
              trailing: OutlinedButton.icon(
                onPressed: () => _exportBackup(context, ref),
                icon: const Icon(Icons.upload_file_rounded, size: 17.0),
                label: const Text('Export'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Restore backup',
              subtitle: 'Merges notes from a NoteLink JSON backup',
              trailing: OutlinedButton.icon(
                onPressed: () => _restoreBackup(context, ref),
                icon: const Icon(Icons.download_rounded, size: 17.0),
                label: const Text('Restore'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Import notes',
              subtitle: 'Create notes from Markdown or text files',
              trailing: OutlinedButton.icon(
                onPressed: () => _importNotes(context, ref),
                icon: const Icon(Icons.file_open_outlined, size: 17.0),
                label: const Text('Import'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SettingRow(
              title: 'Export all notes',
              subtitle: 'Write every active note into one Markdown file',
              trailing: OutlinedButton.icon(
                onPressed: () => _exportAllMarkdown(context, ref),
                icon: const Icon(Icons.upload_rounded, size: 17.0),
                label: const Text('Export'),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: 'Note templates',
          children: <Widget>[
            for (final NoteTemplate template in templates)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: <Widget>[
                    Icon(
                      template.isBuiltIn
                          ? Icons.auto_awesome_outlined
                          : Icons.bookmark_outline_rounded,
                      size: 16.0,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(template.name, style: theme.textTheme.bodyMedium),
                          Text(
                            template.preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    if (!template.isBuiltIn)
                      IconButton(
                        tooltip: 'Delete template',
                        onPressed: () => ref.read(templatesDaoProvider).delete(template.id),
                        icon: const Icon(Icons.delete_outline_rounded, size: 17.0),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _createTemplate(context, ref),
                icon: const Icon(Icons.add_rounded, size: 16.0),
                label: const Text('New template'),
              ),
            ),
          ],
        ),
        _SettingsSection(
          title: 'Keyboard shortcuts',
          children: const <Widget>[
            _ShortcutRow(label: 'New note', keys: 'Ctrl + N'),
            _ShortcutRow(label: 'Quick note', keys: 'Ctrl + Shift + N'),
            _ShortcutRow(label: 'Search notes', keys: 'Ctrl + F'),
            _ShortcutRow(label: 'Sections', keys: 'Ctrl + 1…6'),
            _ShortcutRow(label: 'Settings', keys: 'Ctrl + ,'),
            _ShortcutRow(label: 'Save note', keys: 'Ctrl + S'),
            _ShortcutRow(label: 'Preview note', keys: 'Ctrl + Shift + P'),
            _ShortcutRow(label: 'Close editor', keys: 'Esc'),
          ],
        ),
        _SettingsSection(
          title: 'Security',
          children: <Widget>[
            _PinLockSettingRow(),
          ],
        ),
        _SettingsSection(
          title: 'About',
          children: <Widget>[
            _SettingRow(
              title: AppConstants.appName,
              subtitle: AppConstants.tagline,
              trailing: Text('v$appVersion', style: theme.textTheme.labelMedium),
            ),
            const SizedBox(height: AppSpacing.sm),
            _UpdateSettingRow(),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Device: ${DeviceIdentity.name}\n'
              'Everything is stored locally. No account, no cloud, no telemetry.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _importNotes(BuildContext context, WidgetRef ref) async {
    try {
      final List<XFile> files = await openFiles(
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(
            label: 'Markdown or text',
            extensions: <String>['md', 'markdown', 'txt'],
          ),
        ],
        confirmButtonText: 'Import',
      );
      if (files.isEmpty || !context.mounted) {
        return;
      }
      int imported = 0;
      for (final XFile file in files) {
        final String text = await file.readAsString();
        final ({String content, String title}) parsed = parseNoteFile(
          text,
          fallbackTitle: p.basenameWithoutExtension(file.name),
        );
        if (parsed.title.trim().isEmpty && parsed.content.trim().isEmpty) {
          continue;
        }
        final DateTime now = DateTime.now();
        await ref.read(noteRepositoryProvider).save(
              Note(
                id: const Uuid().v4(),
                title: parsed.title,
                content: parsed.content,
                createdAt: now,
                updatedAt: now,
                deviceId: DeviceIdentity.id,
                syncStatus: SyncStatus.pending,
              ),
            );
        imported++;
      }
      if (context.mounted) {
        AppToast.show(
          context,
          imported == 0 ? 'No importable notes found' : 'Imported $imported note${imported == 1 ? '' : 's'}',
          kind: imported == 0 ? ToastKind.warning : ToastKind.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Import failed: $error', kind: ToastKind.error);
      }
    }
  }

  Future<void> _exportAllMarkdown(BuildContext context, WidgetRef ref) async {
    try {
      final FileSaveLocation? location = await getSaveLocation(
        suggestedName: 'notelink-notes.md',
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(label: 'Markdown', extensions: <String>['md']),
        ],
        confirmButtonText: 'Export',
      );
      if (location == null || !context.mounted) {
        return;
      }
      final List<Note> notes = await ref.read(noteRepositoryProvider).watchActiveNotes().first;
      await writeNoteFile(File(location.path), notesToMarkdownBundle(notes));
      if (context.mounted) {
        AppToast.show(
          context,
          'Exported ${notes.length} note${notes.length == 1 ? '' : 's'} to ${location.path}',
          kind: ToastKind.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Export failed: $error', kind: ToastKind.error);
      }
    }
  }

  Future<File> _backupFile() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}note_link_backup.json');
  }

  Future<void> _createTemplate(BuildContext context, WidgetRef ref) async {
    final _TemplateDraft? draft = await showDialog<_TemplateDraft>(
      context: context,
      builder: (BuildContext dialogContext) => const _TemplateDialog(),
    );
    if (draft == null) {
      return;
    }
    await ref.read(templatesDaoProvider).add(
          name: draft.name,
          title: draft.title,
          content: draft.content,
        );
  }

  static String _bytesLabel(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    try {
      final List<Note> notes = await ref.read(noteRepositoryProvider).watchAllNotes().first;
      final String json = ref.read(backupServiceProvider).exportNotes(notes);
      final File file = await _backupFile();
      await file.writeAsString(json);
      if (context.mounted) {
        AppToast.show(context, 'Backup saved to ${file.path}', kind: ToastKind.success);
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Backup failed: $error', kind: ToastKind.error);
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    try {
      final File file = await _backupFile();
      if (!file.existsSync()) {
        if (context.mounted) {
          AppToast.show(context, 'No backup file found in the application folder', kind: ToastKind.warning);
        }
        return;
      }
      if (!context.mounted) {
        return;
      }
      final bool confirmed = await AppDialog.confirm(
        context,
        title: 'Restore backup?',
        message: 'Notes in the backup will be merged with the notes on this device. Existing notes with the same id are updated.',
        confirmLabel: 'Restore',
      );
      if (!confirmed || !context.mounted) {
        return;
      }
      final List<Note> restored = ref.read(backupServiceProvider).importNotes(await file.readAsString());
      for (final Note note in restored) {
        await ref.read(noteRepositoryProvider).save(note);
      }
      if (context.mounted) {
        AppToast.show(context, 'Restored ${restored.length} note${restored.length == 1 ? '' : 's'}', kind: ToastKind.success);
      }
    } catch (error) {
      if (context.mounted) {
        AppToast.show(context, 'Restore failed: $error', kind: ToastKind.error);
      }
    }
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm, left: 2.0),
            child: Text(title, style: theme.textTheme.titleSmall),
          ),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.title, required this.subtitle, required this.trailing});

  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Widget label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 2.0),
        Text(subtitle, style: theme.textTheme.bodySmall),
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 560.0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                label,
                const SizedBox(height: 6.0),
                Align(alignment: Alignment.centerLeft, child: trailing),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: Row(
            children: <Widget>[
              Expanded(child: label),
              const SizedBox(width: AppSpacing.md),
              trailing,
            ],
          ),
        );
      },
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.label, required this.keys});

  final String label;
  final String keys;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3.0),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(keys, style: theme.textTheme.labelSmall),
          ),
        ],
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({required this.choice, required this.selected, required this.onTap});

  final AccentChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: choice.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          width: 24.0,
          height: 24.0,
          decoration: BoxDecoration(
            color: choice.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
              width: 2.0,
            ),
          ),
          child: selected
              ? const Icon(Icons.check_rounded, size: 13.0, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

/// Result of the custom-template dialog.
class _TemplateDraft {
  const _TemplateDraft(this.name, this.title, this.content);

  final String name;
  final String title;
  final String content;
}

class _TemplateDialog extends StatefulWidget {
  const _TemplateDialog();

  @override
  State<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends State<_TemplateDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _content = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      title: const Text('New template'),
      content: SizedBox(
        width: 460.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Template name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Initial note title (optional)',
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _content,
              maxLines: 6,
              style: theme.textTheme.bodySmall,
              decoration: const InputDecoration(
                labelText: 'Initial note content (Markdown)',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(
                    _TemplateDraft(_name.text.trim(), _title.text, _content.text),
                  ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _UpdateSettingRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UpdateState state = ref.watch(updateControllerProvider);
    final UpdateInfo? info = state.availableUpdate;

    String subtitle;
    if (state.checking) {
      subtitle = 'Checking GitHub Releases (${AppConstants.githubOwner}/${AppConstants.githubRepo})...';
    } else if (info != null) {
      subtitle = 'Update available: v${info.latestVersion}';
    } else if (state.error != null) {
      subtitle = 'Could not check for updates';
    } else if (state.checkedOnce) {
      subtitle = 'You are on the latest version (v$appVersion)';
    } else {
      subtitle = 'Check GitHub Releases for new Windows & Android builds';
    }

    return _SettingRow(
      title: 'Updates',
      subtitle: subtitle,
      trailing: Wrap(
        spacing: AppSpacing.xs,
        children: <Widget>[
          if (info != null)
            FilledButton.icon(
              onPressed: () =>
                  UpdateService.openUrl(info.downloadUrlForCurrentPlatform),
              icon: const Icon(Icons.download_rounded, size: 16.0),
              label: Text('Download v${info.latestVersion}'),
            ),
          OutlinedButton(
            onPressed: state.checking
                ? null
                : () async {
                    final UpdateInfo? found = await ref
                        .read(updateControllerProvider.notifier)
                        .checkForUpdates(notifyIfAvailable: false);
                    if (!context.mounted) return;
                    if (found != null) {
                      AppToast.show(
                        context,
                        'NoteLink v${found.latestVersion} is available',
                        kind: ToastKind.info,
                      );
                    } else {
                      AppToast.show(
                        context,
                        'NoteLink v$appVersion is up to date',
                        kind: ToastKind.success,
                      );
                    }
                  },
            child: state.checking
                ? const SizedBox(
                    width: 14.0,
                    height: 14.0,
                    child: CircularProgressIndicator(strokeWidth: 2.0),
                  )
                : const Text('Check for updates'),
          ),
        ],
      ),
    );
  }
}

class _PinLockSettingRow extends StatefulWidget {
  @override
  State<_PinLockSettingRow> createState() => _PinLockSettingRowState();
}

class _PinLockSettingRowState extends State<_PinLockSettingRow> {
  final AppLockService _lock = AppLockService();
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final bool enabled = await _lock.isPinEnabled();
    if (mounted) {
      setState(() => _enabled = enabled);
    }
  }

  Future<void> _promptSetPin() async {
    final TextEditingController ctrl = TextEditingController();
    final String? pin = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Set App PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Enter 4–6 digit PIN',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (pin != null && pin.length >= 4) {
      await _lock.setPin(pin);
      await _refresh();
      if (mounted) {
        AppToast.show(context, 'App PIN enabled', kind: ToastKind.success);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SettingRow(
      title: 'App PIN Lock',
      subtitle: _enabled
          ? 'PIN required when opening NoteLink'
          : 'Protect your local notes with a 4–6 digit PIN',
      trailing: Wrap(
        spacing: AppSpacing.xs,
        children: <Widget>[
          if (_enabled)
            OutlinedButton(
              onPressed: () async {
                await _lock.clearPin();
                await _refresh();
                if (context.mounted) {
                  AppToast.show(context, 'App PIN removed', kind: ToastKind.info);
                }
              },
              child: const Text('Disable'),
            ),
          FilledButton.tonal(
            onPressed: _promptSetPin,
            child: Text(_enabled ? 'Change PIN' : 'Enable PIN'),
          ),
        ],
      ),
    );
  }
}
