import 'pairing_manager.dart';
import 'rate_limiter.dart';

/// Input validation + security helpers for the local sync layer.
class SyncSecurity {
  SyncSecurity._();

  /// Validates a pairing token shape.
  static bool isValidToken(String? token) {
    if (token == null || token.isEmpty) return false;
    return token.length >= 8 && !token.contains(' ');
  }

  /// Validates a sync op id (UUID-ish non-empty).
  static bool isValidNoteId(String id) => id.isNotEmpty && id.length <= 64;

  /// Builds an authorizer backed by [PairingManager] + rate limiting.
  static Future<bool> Function(String token) authorizer({
    required PairingManager pairing,
    RateLimiter? rateLimiter,
    String clientKey = 'pairing',
  }) {
    return (String token) async {
      if (rateLimiter != null && !rateLimiter.allow(clientKey)) return false;
      if (!isValidToken(token)) return false;
      return pairing.isAuthorized(token);
    };
  }
}
