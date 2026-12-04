import 'package:flutter/material.dart';

/// Ctrl+K command palette. Only actions that actually work are listed.
class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.onNewNote,
    required this.onToggleGrid,
    required this.onOpenSync,
    required this.onOpenSettings,
    required this.onFocusSearch,
  });

  final VoidCallback onNewNote;
  final VoidCallback onToggleGrid;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenSettings;
  final VoidCallback onFocusSearch;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  String _query = '';

  late final List<_PaletteAction> _actions = <_PaletteAction>[
    _PaletteAction(label: 'New note', shortcut: 'Ctrl+N', icon: Icons.note_add_outlined, run: widget.onNewNote),
    _PaletteAction(label: 'Quick capture', shortcut: 'Ctrl+Shift+N', icon: Icons.bolt, run: widget.onNewNote),
    _PaletteAction(label: 'Search notes', shortcut: 'Ctrl+F', icon: Icons.search, run: widget.onFocusSearch),
    _PaletteAction(label: 'Toggle grid / list', shortcut: '', icon: Icons.grid_view_outlined, run: widget.onToggleGrid),
    _PaletteAction(label: 'Open sync', shortcut: '', icon: Icons.sync_alt, run: widget.onOpenSync),
    _PaletteAction(label: 'Open settings', shortcut: '', icon: Icons.settings_outlined, run: widget.onOpenSettings),
  ];

  @override
  Widget build(BuildContext context) {
    final String q = _query.toLowerCase();
    final List<_PaletteAction> filtered = _actions.where((a) => a.label.toLowerCase().contains(q)).toList();
    return AlertDialog(
      title: TextField(
        autofocus: true,
        onChanged: (v) => setState(() => _query = v),
        decoration: const InputDecoration(hintText: 'Type a command…', prefixIcon: Icon(Icons.search)),
      ),
      content: SizedBox(
        width: 420,
        child: filtered.isEmpty
            ? const Text('No commands')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final a in filtered)
                    ListTile(
                      dense: true,
                      leading: Icon(a.icon, size: 18),
                      title: Text(a.label),
                      trailing: a.shortcut.isEmpty ? null : Text(a.shortcut, style: Theme.of(context).textTheme.bodySmall),
                      onTap: () {
                        Navigator.of(context).pop();
                        a.run();
                      },
                    ),
                ],
              ),
      ),
    );
  }
}

class _PaletteAction {
  _PaletteAction({required this.label, required this.shortcut, required this.icon, required this.run});
  final String label;
  final String shortcut;
  final IconData icon;
  final VoidCallback run;
}
