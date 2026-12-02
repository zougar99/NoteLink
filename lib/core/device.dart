import 'package:uuid/uuid.dart';

/// Device identity helpers for the local network.
class DeviceIdentity {
  DeviceIdentity._();

  static String _deviceId = '';

  /// Stable, locally generated device identifier (UUID v4).
  static String get id {
    if (_deviceId.isEmpty) {
      _deviceId = Uuid().v4();
    }
    return _deviceId;
  }

  /// Human friendly device name, e.g. "NoteLink-A1B2".
  static String deviceName() {
    final String raw = id.replaceAll('-', '');
    return 'NoteLink-${raw.substring(8, 12).toUpperCase()}';
  }
}
