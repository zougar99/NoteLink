import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Signs and verifies local sync payloads using HMAC-SHA256 with the pairing token.
class PayloadCrypto {
  static String sign(String payload, String token) {
    final Hmac hmac = Hmac(sha256, utf8.encode(token));
    return hmac.convert(utf8.encode(payload)).toString();
  }

  static bool verify(String payload, String token, String signature) {
    final String expected = sign(payload, token);
    if (expected.length != signature.length) return false;
    int diff = 0;
    for (int i = 0; i < expected.length; i++) {
      diff |= expected.codeUnitAt(i) ^ signature.codeUnitAt(i);
    }
    return diff == 0;
  }
}
