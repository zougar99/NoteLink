/// User preferences persisted through local storage.
abstract class SettingsRepository {
  Future<String?> getString(String key);

  Future<void> setString(String key, String value);

  Future<bool> getBool(String key, {required bool defaultValue});

  Future<void> setBool(String key, bool value);
}
