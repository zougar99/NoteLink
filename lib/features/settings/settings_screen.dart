import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_version.dart';
import '../../core/constants.dart';
import '../../core/device.dart';
import '../../providers/app_providers.dart';

/// Settings screen: theme, notifications, sync, backup.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(sharedPreferencesProvider);
    final String theme = prefs.getString('theme') ?? 'system';
    final bool syncNotifications = prefs.getBool('notifications.sync') ?? true;
    final bool noteNotifications = prefs.getBool('notifications.notes') ?? true;
    final bool syncEnabled = prefs.getBool('sync.enabled') ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text('Appearance', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(value: 'system', label: Text('System')),
                ButtonSegment<String>(value: 'light', label: Text('Light')),
                ButtonSegment<String>(value: 'dark', label: Text('Dark')),
              ],
              selected: <String>{theme == 'light' || theme == 'dark' ? theme : 'system'},
              onSelectionChanged: (selection) async {
                final String value = selection.first;
                await prefs.setString('theme', value);
                ref.invalidate(themePreferenceProvider);
                ref.invalidate(themeModeProvider);
                if (mounted) setState(() {});
              },
            ),
          ),
          const Divider(height: 32.0),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Text('Notifications', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          SwitchListTile(
            title: const Text('Sync notifications'),
            subtitle: const Text('Notify when notes are received from another device'),
            value: syncNotifications,
            onChanged: (value) async {
              await prefs.setBool('notifications.sync', value);
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            title: const Text('Note notifications'),
            subtitle: const Text('Notify about note activity'),
            value: noteNotifications,
            onChanged: (value) async {
              await prefs.setBool('notifications.notes', value);
              if (mounted) setState(() {});
            },
          ),
          const Divider(height: 32.0),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Text('Synchronization', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          SwitchListTile(
            title: const Text('Local Wi-Fi sync'),
            subtitle: const Text('Sync with paired devices on your local network. No cloud.'),
            value: syncEnabled,
            onChanged: (value) async {
              await prefs.setBool('sync.enabled', value);
              if (mounted) setState(() {});
            },
          ),
          ListTile(
            title: const Text('Device'),
            subtitle: Text('${DeviceIdentity.deviceName()} (${DeviceIdentity.id})'),
          ),
          ListTile(
            title: const Text('Sync port'),
            subtitle: const Text('${AppConstants.syncPort}'),
          ),
          const Divider(height: 32.0),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Text('Backup', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: const Text('Export backup'),
            subtitle: const Text('Write your notes to a local JSON backup file'),
            onTap: () => _exportBackup(context),
          ),
          ListTile(
            title: const Text('Restore backup'),
            subtitle: const Text('Restore notes from a local backup file'),
            onTap: () => _restoreBackup(context),
          ),
          const Divider(height: 32.0),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Text('About', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: const Text('NoteLink'),
            subtitle: Text(
              '${AppConstants.tagline}\nVersion $appVersion ($appVersionCode)\nLocal Wi-Fi sync. No cloud required.',
            ),
          ),
        ],
      ),
    );
  }

  Future<File> _backupFile() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File('${dir.path}/note_link_backup.json');
  }

  Future<void> _exportBackup(BuildContext context) async {
    try {
      final repository = ref.read(noteRepositoryProvider);
      final backup = ref.read(backupServiceProvider);
      final notes = await repository.watchAllNotes().first;
      final String json = backup.exportNotes(notes);
      final File file = await _backupFile();
      await file.writeAsString(json);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup saved to ${file.path}')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
    }
  }

  Future<void> _restoreBackup(BuildContext context) async {
    try {
      final repository = ref.read(noteRepositoryProvider);
      final backup = ref.read(backupServiceProvider);
      final File file = await _backupFile();
      if (!file.existsSync()) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No backup file found.')));
        return;
      }
      final restored = backup.importNotes(await file.readAsString());
      for (final note in restored) {
        await repository.save(note);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restored ${restored.length} notes')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
    }
  }
}

