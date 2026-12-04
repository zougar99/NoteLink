import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

/// A NoteLink host seen on the local network.
class DiscoveredDevice {
  const DiscoveredDevice({
    required this.name,
    required this.address,
    required this.port,
    required this.lastSeen,
  });

  final String name;
  final String address;
  final int port;
  final DateTime lastSeen;

  String get label => '$name · $address:$port';
}

/// Lightweight LAN discovery over UDP broadcast on port 41234.
///
/// The Windows host broadcasts a small advertisement every few seconds:
/// `NoteLink/1|<instance>|<name>|<syncPort>`. Android listens for it, so the
/// user only has to enter the pairing token — the address is filled in.
///
/// No plugin, no internet: plain UDP on the local network. The token is *never*
/// broadcast.
class LanDiscovery {
  LanDiscovery({this.port = 41234});

  final int port;
  final String instanceId = const Uuid().v4();

  RawDatagramSocket? _socket;
  Timer? _timer;
  String? _name;
  int? _syncPort;
  void Function(DiscoveredDevice device)? onDiscovered;

  static const String protocol = 'NoteLink/1';

  static String encode({required String instance, required String name, required int syncPort}) {
    final String safeName = name.replaceAll('|', ' ').trim();
    return '$protocol|$instance|$safeName|$syncPort';
  }

  static DiscoveredDevice? decode(
    String message, {
    required String selfId,
    required String address,
  }) {
    final List<String> parts = message.split('|');
    if (parts.length != 4 || parts[0] != protocol) {
      return null;
    }
    if (parts[1] == selfId) {
      return null;
    }
    final int? syncPort = int.tryParse(parts[3]);
    if (syncPort == null || syncPort <= 0 || syncPort > 65535) {
      return null;
    }
    final String name = parts[2].trim();
    return DiscoveredDevice(
      name: name.isEmpty ? 'NoteLink host' : name,
      address: address,
      port: syncPort,
      lastSeen: DateTime.now(),
    );
  }

  /// Starts advertising this device as a sync host.
  Future<void> advertise({required String name, required int syncPort}) async {
    _name = name;
    _syncPort = syncPort;
    await _ensureSocket();
    _sendAdvertisement();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (Timer timer) => _sendAdvertisement());
  }

  /// Starts listening for hosts. [onDiscovered] is called for every packet.
  Future<void> listen({required void Function(DiscoveredDevice device) onDiscovered}) async {
    this.onDiscovered = onDiscovered;
    await _ensureSocket();
  }

  Future<RawDatagramSocket> _ensureSocket() async {
    final RawDatagramSocket? existing = _socket;
    if (existing != null) {
      return existing;
    }
    final RawDatagramSocket socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      port,
      reuseAddress: true,
    );
    socket.broadcastEnabled = true;
    socket.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) {
        return;
      }
      final Datagram? datagram = socket.receive();
      if (datagram == null) {
        return;
      }
      final String text = utf8.decode(datagram.data, allowMalformed: true);
      final DiscoveredDevice? device = decode(
        text,
        selfId: instanceId,
        address: datagram.address.address,
      );
      if (device != null) {
        onDiscovered?.call(device);
      }
    });
    _socket = socket;
    return socket;
  }

  void _sendAdvertisement() {
    final RawDatagramSocket? socket = _socket;
    final String? name = _name;
    final int? syncPort = _syncPort;
    if (socket == null || name == null || syncPort == null) {
      return;
    }
    final List<int> data = utf8.encode(
      encode(instance: instanceId, name: name, syncPort: syncPort),
    );
    try {
      socket.send(data, InternetAddress('255.255.255.255'), port);
      // Also loopback so two instances on one machine can see each other.
      socket.send(data, InternetAddress.loopbackIPv4, port);
    } catch (_) {
      // Socket closed or network unavailable; the timer will retry.
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    onDiscovered = null;
    _socket?.close();
    _socket = null;
  }
}
