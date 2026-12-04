import 'package:flutter/material.dart';

import '../../core/formatting.dart';
import '../../design/tokens.dart';
import '../../domain/entities/note.dart';
import '../../domain/entities/sync_status.dart';

/// Actions a note card can trigger. The owning screen performs the work.
enum NoteAction {
  pin,
  unpin,
  favorite,
  unfavorite,
  archive,
  unarchive,
  trash,
  restore,
  deleteForever,
  duplicate,
  copyContent,
}

/// Square-ish note card used by the grid, the dashboard and search results.
class NoteCard extends StatefulWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onOpen,
    required this.onAction,
    this.compact = false,
  });

  final Note note;
  final VoidCallback onOpen;
  final ValueChanged<NoteAction> onAction;
  final bool compact;

  @override
  State<NoteCard> createState() => _NoteCardState();
}

class _NoteCardState extends State<NoteCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Note note = widget.note;
    final Color base = theme.cardTheme.color ?? scheme.surfaceContainer;
    final Color background = note.color == null
        ? base
        : Color.alphaBlend(Color(note.color!).withValues(alpha: 0.12), base);
    final Color border = _hovered
        ? scheme.primary.withValues(alpha: 0.5)
        : scheme.outlineVariant.withValues(alpha: 0.9);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onOpen,
        onSecondaryTapDown: (TapDownDetails details) => _showMenu(context, details.globalPosition),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: EdgeInsets.all(widget.compact ? AppSpacing.sm : AppSpacing.md),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: border),
            boxShadow: _hovered
                ? <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 20.0,
                      offset: const Offset(0.0, 8.0),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _Header(note: note, hovered: _hovered, onAction: widget.onAction),
              const SizedBox(height: 6.0),
              Text(
                note.title.trim().isEmpty ? 'Untitled' : note.title.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: (widget.compact ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
                    ?.copyWith(height: 1.25),
              ),
              const SizedBox(height: 6.0),
              Expanded(
                child: Text(
                  note.preview.isEmpty ? 'No content yet' : note.preview,
                  maxLines: widget.compact ? 3 : 6,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              _Footer(note: note),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMenu(BuildContext context, Offset globalPosition) async {
    final RenderBox overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final NoteAction? action = await showMenu<NoteAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0.0, 0.0),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<NoteAction>>[
        for (final (NoteAction action, IconData icon, String label) in _entriesFor(widget.note))
          PopupMenuItem<NoteAction>(
            value: action,
            child: Row(
              children: <Widget>[
                Icon(icon, size: 17.0),
                const SizedBox(width: AppSpacing.sm),
                Text(label),
              ],
            ),
          ),
      ],
    );
    if (action != null) {
      widget.onAction(action);
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.note, required this.hovered, required this.onAction});

  final Note note;
  final bool hovered;
  final ValueChanged<NoteAction> onAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 26.0,
      child: Row(
        children: <Widget>[
          if (note.isPinned)
            Icon(Icons.push_pin_rounded, size: 13.0, color: scheme.primary)
          else if (note.isArchived)
            Icon(Icons.inventory_2_outlined, size: 13.0, color: scheme.onSurface.withValues(alpha: 0.45)),
          const Spacer(),
          AnimatedOpacity(
            duration: AppMotion.fast,
            opacity: hovered ? 1.0 : 0.45,
            child: Row(
              children: <Widget>[
                _MiniAction(
                  tooltip: note.isPinned ? 'Unpin' : 'Pin',
                  icon: note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  active: note.isPinned,
                  onTap: () => onAction(note.isPinned ? NoteAction.unpin : NoteAction.pin),
                ),
                _MiniAction(
                  tooltip: note.isFavorite ? 'Remove favorite' : 'Favorite',
                  icon: note.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  active: note.isFavorite,
                  onTap: () => onAction(note.isFavorite ? NoteAction.unfavorite : NoteAction.favorite),
                ),
                PopupMenuButton<NoteAction>(
                  tooltip: 'More actions',
                  padding: EdgeInsets.zero,
                  iconSize: 16.0,
                  splashRadius: 16.0,
                  onSelected: onAction,
                  itemBuilder: (BuildContext context) {
                    return <PopupMenuEntry<NoteAction>>[
                      for (final (NoteAction action, IconData icon, String label) in _entriesFor(note))
                        PopupMenuItem<NoteAction>(
                          value: action,
                          child: Row(
                            children: <Widget>[
                              Icon(icon, size: 17.0),
                              const SizedBox(width: AppSpacing.sm),
                              Text(label),
                            ],
                          ),
                        ),
                    ];
                  },
                  child: const Icon(Icons.more_horiz_rounded, size: 18.0),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Icon(
            icon,
            size: 16.0,
            color: active
                ? (icon == Icons.star_rounded ? AppPalette.warning : scheme.primary)
                : scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool pending = note.syncStatus == SyncStatus.pending || note.syncStatus == SyncStatus.failed;
    return Row(
      children: <Widget>[
        Text(formatNoteDate(note.updatedAt), style: theme.textTheme.labelSmall),
        if (note.isArchived) ...<Widget>[
          const SizedBox(width: 6.0),
          Icon(Icons.inventory_2_outlined, size: 11.0, color: scheme.onSurface.withValues(alpha: 0.4)),
        ],
        const Spacer(),
        if (note.isFavorite)
          const Padding(
            padding: EdgeInsets.only(right: 4.0),
            child: Icon(Icons.star_rounded, size: 12.0, color: AppPalette.warning),
          ),
        if (pending)
          Tooltip(
            message: note.syncStatus == SyncStatus.failed ? 'Sync failed' : 'Waiting to sync',
            child: Icon(
              note.syncStatus == SyncStatus.failed ? Icons.cloud_off_outlined : Icons.cloud_queue_rounded,
              size: 12.0,
              color: note.syncStatus == SyncStatus.failed ? AppPalette.danger : scheme.onSurface.withValues(alpha: 0.35),
            ),
          ),
      ],
    );
  }
}

/// Menu entries valid for the note's current state.
List<(NoteAction, IconData, String)> _entriesFor(Note note) {
  if (note.isDeleted) {
    return <(NoteAction, IconData, String)>[
      (NoteAction.restore, Icons.restore_rounded, 'Restore'),
      (NoteAction.deleteForever, Icons.delete_forever_rounded, 'Delete forever'),
    ];
  }
  return <(NoteAction, IconData, String)>[
    if (note.isPinned)
      (NoteAction.unpin, Icons.push_pin_outlined, 'Unpin')
    else
      (NoteAction.pin, Icons.push_pin_outlined, 'Pin'),
    if (note.isFavorite)
      (NoteAction.unfavorite, Icons.star_outline_rounded, 'Remove favorite')
    else
      (NoteAction.favorite, Icons.star_outline_rounded, 'Add to favorites'),
    (NoteAction.duplicate, Icons.copy_all_outlined, 'Duplicate'),
    (NoteAction.copyContent, Icons.content_copy_rounded, 'Copy text'),
    if (note.isArchived)
      (NoteAction.unarchive, Icons.unarchive_outlined, 'Move out of archive')
    else
      (NoteAction.archive, Icons.inventory_2_outlined, 'Archive'),
    (NoteAction.trash, Icons.delete_outline_rounded, 'Move to trash'),
  ];
}
