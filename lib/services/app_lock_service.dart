import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local PIN lock service using salted SHA-256 (never stores plaintext PIN).
class AppLockService {
  AppLockService({this.sharedPreferences});

  final SharedPreferences? sharedPreferences;

  static const String _hashKey = 'app_lock_pin_hash';
  static const String _saltKey = 'app_lock_pin_salt';

  Future<bool> isPinEnabled() async {
    final SharedPreferences prefs =
        sharedPreferences ?? await SharedPreferences.getInstance();
    final String? hash = prefs.getString(_hashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final SharedPreferences prefs =
        sharedPreferences ?? await SharedPreferences.getInstance();
    final String salt = _generateSalt();
    final String hash = _hashPin(pin, salt);
    await prefs.setString(_saltKey, salt);
    await prefs.setString(_hashKey, hash);
  }

  Future<bool> verifyPin(String pin) async {
    final SharedPreferences prefs =
        sharedPreferences ?? await SharedPreferences.getInstance();
    final String? salt = prefs.getString(_saltKey);
    final String? expected = prefs.getString(_hashKey);
    if (salt == null || expected == null || expected.isEmpty) {
      return true;
    }
    return _hashPin(pin, salt) == expected;
  }

  Future<void> clearPin() async {
    final SharedPreferences prefs =
        sharedPreferences ?? await SharedPreferences.getInstance();
    await prefs.remove(_hashKey);
    await prefs.remove(_saltKey);
  }

  String _hashPin(String pin, String salt) {
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  String _generateSalt() {
    final Random rng = Random.secure();
    final List<int> bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }
}
