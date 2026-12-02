import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/paired_device.dart';

/// Manages local pairing tokens, sessions, and revocation.
///
/// Tokens are random, locally generated, stored locally, never logged, and
/// revocable. No cloud. 
class PairingManager {
  PairingManager({this.sharedPreferences});

  final SharedPreferences? sharedPreferences;

  static const String _pairedKey = 'paired_devices';

  /// Generates a new random pairing token.
  String generateToken() => PairingTokens.generate();

  /// Generates a new local device id.
  String generateDeviceId() => PairingTokens.generateDeviceId();

  /// Returns true if [token] belongs to a paired device.
  Future<bool> isAuthorized(String token) async {
    if (token.isEmpty) {
      return false;
    }
    final List<PairedDevice> devices = await listPairedDevices();
    return devices.any((d) => d.token == token);
  }

  Future<List<PairedDevice>> listPairedDevices() async {
    final SharedPreferences prefs = sharedPreferences ?? await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_pairedKey);
    if (raw == null || raw.isEmpty) {
      return <PairedDevice>[];
    }
    // Devices stored as newline-separated "deviceId|deviceName|token".
    return raw
        .split('\n')
        .where((line) => line.isNotEmpty)
        .map((line) {
          final parts = line.split('|');
          return PairedDevice(
            deviceId: parts.isNotEmpty ? parts[0] : '',
            deviceName: parts.length > 1 ? parts[1] : 'Device',
            token: parts.length > 2 ? parts[2] : '',
          );
        })
        .toList();
  }

  Future<void> pair(PairedDevice device) async {
    final List<PairedDevice> devices = await listPairedDevices();
    devices.removeWhere((d) => d.deviceId == device.deviceId);
    devices.add(device);
    await _persist(devices);
  }

  /// Revokes a paired device by id; its token no longer authorizes.
  Future<void> revoke(String deviceId) async {
    final List<PairedDevice> devices = await listPairedDevices();
    devices.removeWhere((d) => d.deviceId == deviceId);
    await _persist(devices);
  }

  /// Revokes a token.
  Future<void> revokeToken(String token) async {
    final List<PairedDevice> devices = await listPairedDevices();
    devices.removeWhere((d) => d.token == token);
    await _persist(devices);
  }

  Future<void> _persist(List<PairedDevice> devices) async {
    final SharedPreferences prefs = sharedPreferences ?? await SharedPreferences.getInstance();
    final String raw = devices
        .map((d) => '${d.deviceId}|${d.deviceName}|${d.token}')
        .join('\n');
    await prefs.setString(_pairedKey, raw);
  }
}
