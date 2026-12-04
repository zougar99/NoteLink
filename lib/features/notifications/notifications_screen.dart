import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/notification.dart';
import '../../providers/app_providers.dart';

/// In-app notification centre: incoming media, sync events and system notes.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final List<AppNotification> items =
        ref.watch(notificationsProvider).valueOrNull ?? const <AppNotification>[];
    final int unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Notifications', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      unread == 0
                          ? '${items.length} notification${items.length == 1 ? '' : 's'} · all read'
                          : '$unread unread of ${items.length}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: unread == 0
                    ? null
                    : () => ref.read(notificationsDaoProvider).markAllRead(),
                icon: const Icon(Icons.done_all_rounded, size: 17.0),
                label: const Text('Mark all read'),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton.icon(
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        final bool confirmed = await AppDialog.confirm(
                          context,
                          title: 'Clear notifications?',
                          message: 'The notification list is cleared. Nothing else is deleted.',
                          confirmLabel: 'Clear',
                          destructive: true,
                        );
                        if (confirmed) {
                          await ref.read(notificationsDaoProvider).clear();
                        }
                      },
                icon: const Icon(Icons.delete_sweep_outlined, size: 17.0),
                label: const Text('Clear'),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications',
                  message: 'New media, sync events and device activity will appear here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
                  itemCount: items.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final AppNotification item = items[index];
                    return _NotificationRow(
                      item: item,
                      onTap: () async {
                        if (!item.isRead) {
                          await ref.read(notificationsDaoProvider).markRead(item.id);
                        }
                      },
                      onRemove: () => ref.read(notificationsDaoProvider).remove(item.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _NotificationRow extends StatefulWidget {
  const _NotificationRow({required this.item, required this.onTap, required this.onRemove});

  final AppNotification item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  State<_NotificationRow> createState() => _NotificationRowState();
}

class _NotificationRowState extends State<_NotificationRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = _colorFor(widget.item.type);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: widget.item.isRead ? theme.cardTheme.color : color.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: _hovered
                  ? theme.colorScheme.primary.withValues(alpha: 0.35)
                  : theme.dividerColor,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34.0,
                height: 34.0,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(_iconFor(widget.item.type), size: 17.0, color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: widget.item.isRead ? FontWeight.w400 : FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      widget.item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(formatNoteDate(widget.item.createdAt), style: theme.textTheme.labelSmall),
                  if (!widget.item.isRead)
                    Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Container(
                        width: 7.0,
                        height: 7.0,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: widget.onRemove,
                icon: const Icon(Icons.close_rounded, size: 15.0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _iconFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.mediaReceived:
        return Icons.photo_library_outlined;
      case AppNotificationType.noteCreated:
        return Icons.note_add_outlined;
      case AppNotificationType.transfer:
        return Icons.swap_horiz_rounded;
      case AppNotificationType.sync:
        return Icons.sync_rounded;
      case AppNotificationType.device:
        return Icons.devices_other_rounded;
      case AppNotificationType.system:
        return Icons.info_outline_rounded;
    }
  }

  static Color _colorFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.mediaReceived:
        return AppPalette.accentViolet;
      case AppNotificationType.noteCreated:
        return AppPalette.success;
      case AppNotificationType.transfer:
        return AppPalette.info;
      case AppNotificationType.sync:
        return AppPalette.info;
      case AppNotificationType.device:
        return AppPalette.accentTeal;
      case AppNotificationType.system:
        return AppPalette.warning;
    }
  }
}
