import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../domain/entities/transfer.dart';
import '../../providers/app_providers.dart';
import '../../services/sync_controller.dart';

/// Transfer Centre: every media upload/download with live progress.
class TransfersScreen extends ConsumerWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final SyncState sync = ref.watch(syncControllerProvider);
    final List<TransferEntry> entries = sync.transfers;
    final int active = entries
        .where((TransferEntry item) => item.status == TransferStatus.active)
        .length;
    final int failed = entries
        .where((TransferEntry item) => item.status == TransferStatus.failed)
        .length;
    final int completed = entries
        .where((TransferEntry item) => item.status == TransferStatus.completed)
        .length;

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
                    Text('Transfer Centre', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 2.0),
                    Text(
                      entries.isEmpty
                          ? 'Media transfers appear here while they move between devices'
                          : '$active active · $completed completed · $failed failed',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (failed > 0)
                TextButton.icon(
                  onPressed: sync.busy
                      ? null
                      : () => ref.read(syncControllerProvider.notifier).retryFailedTransfers(),
                  icon: const Icon(Icons.refresh_rounded, size: 17.0),
                  label: const Text('Retry failed'),
                ),
              if (completed + failed > 0)
                TextButton.icon(
                  onPressed: () => ref.read(syncControllerProvider.notifier).clearFinishedTransfers(),
                  icon: const Icon(Icons.clear_all_rounded, size: 17.0),
                  label: const Text('Clear finished'),
                ),
            ],
          ),
        ),
        if (!sync.connected && entries.isEmpty)
          const Expanded(
            child: EmptyState(
              icon: Icons.swap_horiz_rounded,
              title: 'Nothing in transit',
              message:
                  'Connect to a Windows device and run “Sync media” to move images, audio and files. Interrupted downloads resume automatically.',
            ),
          )
        else if (entries.isEmpty)
          const Expanded(
            child: EmptyState(
              icon: Icons.swap_horiz_rounded,
              title: 'No transfers yet',
              message: 'Run “Sync media” from Connected Devices to move your media.',
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
              itemCount: entries.length,
              separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.xs),
              itemBuilder: (BuildContext context, int index) => _TransferRow(entry: entries[index]),
            ),
          ),
      ],
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.entry});

  final TransferEntry entry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDownload = entry.direction == TransferDirection.download;
    final Color color = switch (entry.status) {
      TransferStatus.completed => AppPalette.success,
      TransferStatus.failed => AppPalette.danger,
      TransferStatus.active => scheme.primary,
    };
    final String subtitle = switch (entry.status) {
      TransferStatus.active =>
        '${entry.sizeLabel} · ${(entry.progress * 100).round()}%',
      TransferStatus.completed => '${entry.sizeLabel} · completed',
      TransferStatus.failed => entry.error ?? 'Failed',
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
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
            child: Icon(
              isDownload ? Icons.download_rounded : Icons.upload_rounded,
              size: 17.0,
              color: color,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      switch (entry.status) {
                        TransferStatus.completed => Icons.check_circle_outline_rounded,
                        TransferStatus.failed => Icons.error_outline_rounded,
                        TransferStatus.active => Icons.sync_rounded,
                      },
                      size: 15.0,
                      color: color,
                    ),
                  ],
                ),
                const SizedBox(height: 5.0),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: entry.status == TransferStatus.active ? entry.progress : (entry.status == TransferStatus.completed ? 1.0 : entry.progress),
                    minHeight: 4.0,
                    backgroundColor: theme.dividerColor,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(subtitle, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
