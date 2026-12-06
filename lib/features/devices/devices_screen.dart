import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr/qr.dart';

import '../../core/device.dart';
import '../../design/components.dart';
import '../../design/tokens.dart';
import '../../providers/app_providers.dart';
import '../../services/qr_pairing_service.dart';
import '../../services/sync_controller.dart';

/// Connected Devices: run the Windows sync host or connect to one.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  final TextEditingController _hostController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();

  @override
  void dispose() {
    _hostController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SyncState sync = ref.watch(syncControllerProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xxl),
      children: <Widget>[
        Text('Connected Devices', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 2.0),
        Text(
          'Local Wi-Fi only — no cloud, no internet. Both devices must be on the same network.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        _DeviceCard(),
        const SizedBox(height: AppSpacing.md),
        if (Platform.isWindows) ...<Widget>[
          _HostCard(sync: sync),
          const SizedBox(height: AppSpacing.md),
        ],
        _ConnectCard(
          sync: sync,
          hostController: _hostController,
          tokenController: _tokenController,
        ),
        if (sync.error != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            color: AppPalette.danger.withValues(alpha: 0.10),
            borderColor: AppPalette.danger.withValues(alpha: 0.35),
            child: Row(
              children: <Widget>[
                const Icon(Icons.error_outline_rounded, size: 18.0, color: AppPalette.danger),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(sync.error!, style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.danger)),
                ),
              ],
            ),
          ),
        ],
        if (sync.lastEvent != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Icon(Icons.info_outline_rounded, size: 14.0, color: theme.iconTheme.color),
              const SizedBox(width: 6.0),
              Expanded(child: Text(sync.lastEvent!, style: theme.textTheme.labelSmall)),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('How to connect', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '1. On Windows, keep the sync host running and copy the pairing token.\n'
                '2. Make sure the phone and PC are on the same Wi-Fi (an access point bridged to the '
                'same router also works).\n'
                '3. On Android, open Connected Devices, press “Scan network” (or type the '
                'address shown on the host: IP or IP:port) and the token, then press Connect.\n'
                '4. Allow NoteLink through the Windows firewall for private networks if the phone '
                'cannot reach the port. If port 8080 is already used by another program, NoteLink '
                'opens the next free port and shows it next to every address.',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeviceCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      child: Row(
        children: <Widget>[
          Container(
            width: 38.0,
            height: 38.0,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Platform.isWindows ? Icons.desktop_windows_rounded : Icons.smartphone_rounded,
              size: 19.0,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('This device', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2.0),
                Text(
                  '${DeviceIdentity.name} · ${Platform.isWindows ? 'Windows host' : 'Android client'}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            DeviceIdentity.id.substring(0, 8),
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _HostCard extends ConsumerWidget {
  const _HostCard({required this.sync});

  final SyncState sync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final bool running = sync.hostRunning;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 9.0,
                height: 9.0,
                decoration: BoxDecoration(
                  color: running ? AppPalette.success : AppPalette.danger,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(running ? 'Sync host running' : 'Sync host stopped', style: theme.textTheme.titleSmall),
              const SizedBox(width: AppSpacing.sm),
              if (running)
                Text(
                  '${sync.clients} device${sync.clients == 1 ? '' : 's'} connected',
                  style: theme.textTheme.labelSmall,
                ),
              const Spacer(),
              if (running)
                TextButton.icon(
                  onPressed: () {
                    final String host = sync.addresses.isNotEmpty
                        ? sync.addresses.first
                        : '127.0.0.1';
                    final String payload = QrPairingPayload(
                      host: host,
                      port: 8080,
                      token: sync.token ?? '',
                      deviceName: DeviceIdentity.name,
                    ).toUriString();
                    showDialog<void>(
                      context: context,
                      builder: (BuildContext ctx) => AlertDialog(
                        title: const Text('Pair via QR Code'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(12.0),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12.0),
                              ),
                              child: SizedBox(
                                width: 200.0,
                                height: 200.0,
                                child: CustomPaint(
                                  painter: _QrCodePainter(payload),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12.0),
                            SelectableText(
                              '$host:8080',
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: payload));
                              Navigator.of(ctx).pop();
                              AppToast.show(
                                context,
                                'Pairing link copied',
                                kind: ToastKind.success,
                              );
                            },
                            child: const Text('Copy link'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.qr_code_rounded, size: 17.0),
                  label: const Text('QR Code'),
                ),
              if (running)
                TextButton.icon(
                  onPressed: () async {
                    final bool confirmed = await AppDialog.confirm(
                      context,
                      title: 'Generate a new pairing token?',
                      message: 'Every connected device is disconnected and must enter the new token.',
                      confirmLabel: 'New token',
                      destructive: true,
                    );
                    if (confirmed) {
                      await ref.read(syncControllerProvider.notifier).regenerateToken();
                    }
                  },
                  icon: const Icon(Icons.autorenew_rounded, size: 17.0),
                  label: const Text('New token'),
                ),
              const SizedBox(width: AppSpacing.xs),
              if (running)
                OutlinedButton.icon(
                  onPressed: sync.busy ? null : () => ref.read(syncControllerProvider.notifier).stopHost(),
                  icon: const Icon(Icons.stop_circle_outlined, size: 17.0),
                  label: const Text('Stop'),
                )
              else
                FilledButton.icon(
                  onPressed: sync.busy ? null : () => ref.read(syncControllerProvider.notifier).startHost(),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18.0),
                  label: const Text('Start host'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Pairing token', style: theme.textTheme.labelMedium),
          const SizedBox(height: 4.0),
          Row(
            children: <Widget>[
              Expanded(
                child: SelectableText(
                  sync.token.isEmpty ? '—' : sync.token,
                  style: theme.textTheme.bodyMedium?.copyWith(fontFamily: 'Consolas', letterSpacing: 0.5),
                ),
              ),
              IconButton(
                tooltip: 'Copy token',
                onPressed: sync.token.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: sync.token));
                        if (context.mounted) {
                          AppToast.show(context, 'Pairing token copied', kind: ToastKind.success);
                        }
                      },
                icon: const Icon(Icons.copy_rounded, size: 17.0),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Windows addresses', style: theme.textTheme.labelMedium),
          const SizedBox(height: 4.0),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              if (sync.addresses.isEmpty)
                Text('No LAN address detected — check your network.', style: theme.textTheme.bodySmall)
              else
                for (final String address in sync.addresses)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: theme.dividerColor),
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    ),
                    child: Text('$address:${sync.port}', style: theme.textTheme.labelMedium),
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Use one of these addresses on the Android device, together with the token above. '
            'Port ${sync.port} must be allowed through the firewall.',
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _ConnectCard extends ConsumerWidget {
  const _ConnectCard({
    required this.sync,
    required this.hostController,
    required this.tokenController,
  });

  final SyncState sync;
  final TextEditingController hostController;
  final TextEditingController tokenController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final bool connected = sync.connected;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.link_rounded, size: 17.0, color: theme.colorScheme.primary),
              const SizedBox(width: 6.0),
              Text('Connect to a Windows device', style: theme.textTheme.titleSmall),
              const Spacer(),
              if (connected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: AppPalette.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    'Connected · ${sync.host}',
                    style: theme.textTheme.labelSmall?.copyWith(color: AppPalette.success),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: TextField(
                  controller: hostController,
                  enabled: !connected,
                  decoration: const InputDecoration(
                    labelText: 'Windows IP (or IP:port)',
                    hintText: '192.168.1.23:8080',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 4,
                child: TextField(
                  controller: tokenController,
                  enabled: !connected,
                  decoration: const InputDecoration(
                    labelText: 'Pairing token',
                    hintText: 'paste the token from Windows',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          if (!connected) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: sync.scanning
                      ? () => ref.read(syncControllerProvider.notifier).stopScanNetwork()
                      : () => ref.read(syncControllerProvider.notifier).scanNetwork(),
                  icon: Icon(
                    sync.scanning ? Icons.stop_circle_outlined : Icons.radar_rounded,
                    size: 17.0,
                  ),
                  label: Text(sync.scanning ? 'Stop scan' : 'Scan network'),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    sync.scanning
                        ? 'Looking for Windows hosts on this Wi-Fi…'
                        : 'Or find the host automatically, then enter the token.',
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            if (sync.discovered.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text('Found on this network', style: theme.textTheme.labelMedium),
              const SizedBox(height: 4.0),
              for (final device in sync.discovered)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      hostController.text = '${device.address}:${device.port}';
                      AppToast.show(
                        context,
                        'Address filled — paste the pairing token to connect.',
                      );
                    },
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.desktop_windows_rounded, size: 16.0),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(device.label, style: theme.textTheme.bodyMedium),
                          ),
                          Text('Use', style: theme.textTheme.labelSmall),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              if (!connected)
                FilledButton.icon(
                  onPressed: sync.busy
                      ? null
                      : () => ref.read(syncControllerProvider.notifier).connect(
                            host: hostController.text,
                            token: tokenController.text,
                          ),
                  icon: const Icon(Icons.link_rounded, size: 18.0),
                  label: Text(sync.busy ? 'Connecting…' : 'Connect'),
                )
              else ...<Widget>[
                OutlinedButton.icon(
                  onPressed: () => ref.read(syncControllerProvider.notifier).disconnect(),
                  icon: const Icon(Icons.link_off_rounded, size: 17.0),
                  label: const Text('Disconnect'),
                ),
                OutlinedButton.icon(
                  onPressed: () => ref.read(syncControllerProvider.notifier).pushPending(),
                  icon: const Icon(Icons.upload_rounded, size: 17.0),
                  label: const Text('Push pending'),
                ),
                OutlinedButton.icon(
                  onPressed: () => ref.read(syncControllerProvider.notifier).pullNow(),
                  icon: const Icon(Icons.download_rounded, size: 17.0),
                  label: const Text('Pull changes'),
                ),
                OutlinedButton.icon(
                  onPressed: sync.busy
                      ? null
                      : () => ref.read(syncControllerProvider.notifier).syncMedia(),
                  icon: const Icon(Icons.photo_library_outlined, size: 17.0),
                  label: const Text('Sync media'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _QrCodePainter extends CustomPainter {
  _QrCodePainter(this.data);

  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    final QrCode qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    final QrImage qrImage = QrImage(qrCode);
    final int count = qrImage.moduleCount;
    final double cellSize = size.width / count;
    final Paint paint = Paint()..color = Colors.black;

    for (int r = 0; r < count; r++) {
      for (int c = 0; c < count; c++) {
        if (qrImage.isDark(r, c)) {
          canvas.drawRect(
            Rect.fromLTWH(c * cellSize, r * cellSize, cellSize, cellSize),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter oldDelegate) =>
      oldDelegate.data != data;
}
