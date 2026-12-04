import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/organization.dart';
import '../../providers/app_providers.dart';

/// Chronological log of note activity.
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  ActivityType? _filter;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<ActivityEvent> all = ref.watch(activityProvider).valueOrNull ?? const <ActivityEvent>[];
    final List<ActivityEvent> events =
        _filter == null ? all : all.where((ActivityEvent event) => event.type == _filter).toList();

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
                    Text('Activity', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text('Newest first · ${all.length} event${all.length == 1 ? '' : 's'}', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: all.isEmpty
                    ? null
                    : () async {
                        final bool confirmed = await AppDialog.confirm(
                          context,
                          title: 'Clear activity?',
                          message: 'The timeline is cleared. Notes are not affected.',
                          confirmLabel: 'Clear',
                          destructive: true,
                        );
                        if (confirmed) {
                          await ref.read(noteMetaDaoProvider).clearActivities();
                        }
                      },
                icon: const Icon(Icons.delete_sweep_outlined, size: 17.0),
                label: const Text('Clear history'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40.0,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            children: <Widget>[
              _FilterChip(
                label: 'All',
                selected: _filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              for (final ActivityType type in <ActivityType>[
                ActivityType.noteCreated,
                ActivityType.noteEdited,
                ActivityType.noteDeleted,
                ActivityType.noteRestored,
                ActivityType.noteArchived,
              ])
                _FilterChip(
                  label: type.label,
                  selected: _filter == type,
                  onTap: () => setState(() => _filter = type),
                ),
            ],
          ),
        ),
        Expanded(
          child: events.isEmpty
              ? EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Nothing here yet',
                  message: all.isEmpty
                      ? 'Create, edit, archive or delete a note and the timeline records it automatically.'
                      : 'No events match this filter.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
                  itemCount: events.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final ActivityEvent event = events[index];
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: theme.cardTheme.color,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 32.0,
                            height: 32.0,
                            decoration: BoxDecoration(
                              color: _colorFor(event.type).withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(_iconFor(event.type), size: 16.0, color: _colorFor(event.type)),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${event.type.label} · ${event.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
                                ),
                                const SizedBox(height: 2.0),
                                Text(formatNoteDate(event.createdAt), style: theme.textTheme.labelSmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  static IconData _iconFor(ActivityType type) {
    switch (type) {
      case ActivityType.noteCreated:
        return Icons.note_add_outlined;
      case ActivityType.noteEdited:
        return Icons.edit_outlined;
      case ActivityType.noteDeleted:
        return Icons.delete_outline_rounded;
      case ActivityType.noteRestored:
        return Icons.restore_rounded;
      case ActivityType.noteArchived:
        return Icons.inventory_2_outlined;
      case ActivityType.noteUnarchived:
        return Icons.unarchive_outlined;
      case ActivityType.mediaImported:
        return Icons.upload_file_outlined;
      case ActivityType.mediaDeleted:
        return Icons.delete_forever_outlined;
      case ActivityType.other:
        return Icons.history_rounded;
    }
  }

  static Color _colorFor(ActivityType type) {
    switch (type) {
      case ActivityType.noteCreated:
        return AppPalette.success;
      case ActivityType.noteEdited:
        return AppPalette.info;
      case ActivityType.noteDeleted:
        return AppPalette.danger;
      case ActivityType.noteRestored:
        return AppPalette.success;
      case ActivityType.noteArchived:
        return AppPalette.warning;
      case ActivityType.noteUnarchived:
        return AppPalette.info;
      case ActivityType.mediaImported:
        return AppPalette.accentViolet;
      case ActivityType.mediaDeleted:
        return AppPalette.danger;
      case ActivityType.other:
        return AppPalette.info;
    }
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6.0),
          decoration: BoxDecoration(
            color: selected ? scheme.primary.withValues(alpha: 0.16) : theme.cardTheme.color,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? scheme.primary.withValues(alpha: 0.4) : theme.dividerColor,
            ),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected ? scheme.primary : theme.textTheme.labelMedium?.color,
            ),
          ),
        ),
      ),
    );
  }
}
