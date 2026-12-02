import 'dart:async';

import 'package:multicast_dns/multicast_dns.dart';

import '../../core/constants.dart';

/// A discovered local sync host.
class DiscoveredHost {
  const DiscoveredHost({required this.name, required this.host, required this.port});

  final String name;
  final String host;
  final int port;

  @override
  String toString() => 'DiscoveredHost($name, $host:$port)';
}

/// mDNS / Bonjour discovery of NoteLink sync hosts on the local network.
///
/// Service type: `_notelink._tcp.local`. Manual IP fallback is handled by the
/// caller when discovery yields nothing.
class MdnsDiscovery {
  MdnsDiscovery({this.serviceType = AppConstants.mDnsServiceType});

  final String serviceType;

  MDnsClient? _client;

  bool get isRunning => _client != null;

  Future<void> start() async {
    _client ??= MDnsClient();
    await _client!.start();
  }

  void stop() {
    _client?.stop();
    _client = null;
  }

  /// Emits discovered hosts. Cancels cleanly when the stream is cancelled.
  Stream<DiscoveredHost> discover() async* {
    final MDnsClient client = _client ?? MDnsClient();
    if (_client == null) {
      await client.start();
    }
    try {
      await for (final PtrResourceRecord ptr in client.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer(serviceType),
      )) {
        await for (final SrvResourceRecord srv in client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(ptr.domainName),
        )) {
          await for (final IPAddressResourceRecord ip in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(srv.target),
          )) {
            yield DiscoveredHost(
              name: ptr.domainName,
              host: ip.address.address,
              port: srv.port,
            );
          }
        }
      }
    } finally {
      if (_client == null) {
        client.stop();
      }
    }
  }
}
