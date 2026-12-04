import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Stable device identity, persisted in SharedPreferences.
///
/// Before [init] runs (for example in unit tests) an in-memory identity is
/// generated so callers always get a value.
class DeviceIdentity {
  DeviceIdentity._();

  static const String idKey = 'device.id';
  static const String nameKey = 'device.name';

  static String _deviceId = '';
  static String _deviceName = '';

  /// Loads (or creates and persists) the device id and name.
  static Future<void> init(SharedPreferences preferences) async {
    final Uuid uuid = const Uuid();
    _deviceId = preferences.getString(idKey) ?? '';
    if (_deviceId.isEmpty) {
      _deviceId = uuid.v4();
      await preferences.setString(idKey, _deviceId);
    }
    _deviceName = preferences.getString(nameKey) ?? '';
    if (_deviceName.isEmpty) {
      _deviceName = _defaultName(_deviceId);
      await preferences.setString(nameKey, _deviceName);
    }
  }

  /// Stable, locally generated device identifier (UUID v4).
  static String get id {
    if (_deviceId.isEmpty) {
      _deviceId = const Uuid().v4();
    }
    return _deviceId;
  }

  /// Human friendly device name, e.g. "NoteLink-A1B2".
  static String get name {
    if (_deviceName.isEmpty) {
      _deviceName = _defaultName(id);
    }
    return _deviceName;
  }

  /// Renames this device and persists it.
  static Future<void> rename(SharedPreferences preferences, String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _deviceName = trimmed;
    await preferences.setString(nameKey, trimmed);
  }

  static String _defaultName(String id) {
    final String raw = id.replaceAll('-', '');
    final String suffix = raw.length >= 12 ? raw.substring(8, 12) : raw.padRight(4, '0');
    return 'NoteLink-${suffix.toUpperCase()}';
  }
}
