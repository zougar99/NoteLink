import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../providers/app_providers.dart';

/// Local Wi-Fi sync pairing and status.
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  bool _connected = false;
  final TextEditingController _hostController = TextEditingController(text: '192.168.1.100');
  final TextEditingController _tokenController = TextEditingController();

  @override
  void dispose() {
    _hostController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(syncEngineProvider);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sync')),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.circle, size: 12.0, color: _connected ? const Color(0xFF22C55E) : colorScheme.error),
                      const SizedBox(width: 8.0),
                      Text(_connected ? 'Connected' : 'Disconnected', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8.0),
                  const Text('Local Wi-Fi only. No cloud. No internet required.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16.0),
          const Text('Pairing', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8.0),
          TextField(
            controller: _hostController,
            decoration: const InputDecoration(labelText: 'Host IP', hintText: '192.168.1.100'),
          ),
          const SizedBox(height: 8.0),
          TextField(
            controller: _tokenController,
            decoration: const InputDecoration(labelText: 'Pairing token', hintText: 'noteink://pair?token=XXXX'),
          ),
          const SizedBox(height: 16.0),
          FilledButton.icon(
            onPressed: () async {
              await engine.connect(
                host: _hostController.text.trim(),
                port: AppConstants.syncPort,
                token: _tokenController.text.trim(),
              );
              setState(() => _connected = engine.connected);
            },
            icon: const Icon(Icons.link),
            label: const Text('Pair & connect'),
          ),
          const SizedBox(height: 8.0),
          OutlinedButton.icon(
            onPressed: () async {
              await engine.disconnect();
              setState(() => _connected = false);
            },
            icon: const Icon(Icons.link_off),
            label: const Text('Disconnect'),
          ),
          const SizedBox(height: 8.0),
          OutlinedButton.icon(
            onPressed: () async {
              await engine.pushPending();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pending changes pushed')));
            },
            icon: const Icon(Icons.upload),
            label: const Text('Push pending'),
          ),
          const SizedBox(height: 16.0),
          const Text(
            'Pairing uses a random token. QR payloads use noteink://pair?token=XXXX. '
            'Manual IP fallback is available above.',
            style: TextStyle(fontSize: 12.0),
          ),
        ],
      ),
    );
  }
}

