import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// A peer device that has completed the local pairing handshake.
@immutable
class PairedDevice {
  const PairedDevice({
    required this.deviceId,
    required this.deviceName,
    required this.token,
  });

  factory PairedDevice.fromMap(Map<String, dynamic> map) {
    return PairedDevice(
      deviceId: (map['deviceId'] as String?) ?? '',
      deviceName: (map['deviceName'] as String?) ?? '',
      token: (map['token'] as String?) ?? '',
    );
  }

  final String deviceId;
  final String deviceName;
  final String token;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'deviceId': deviceId,
      'deviceName': deviceName,
      'token': token,
    };
  }

  PairedDevice copyWith({
    String? deviceId,
    String? deviceName,
    String? token,
  }) {
    return PairedDevice(
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      token: token ?? this.token,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PairedDevice && other.deviceId == deviceId;
  }

  @override
  int get hashCode => deviceId.hashCode;

  @override
  String toString() {
    return 'PairedDevice($deviceId, $deviceName)';
  }
}

/// Generates a random pairing token used for device-to-device authentication.
class PairingTokens {
  PairingTokens._();

  static const int byteLength = 16;

  /// Generates a URL-safe base64 encoded random token.
  static String generate() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Generates a stable local device identifier (UUID v4).
  static String generateDeviceId() {
    return Uuid().v4();
  }
}
