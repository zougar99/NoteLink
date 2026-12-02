import 'package:qr/qr.dart';

import 'paired_device.dart';

/// Local device pairing over the Wi-Fi network.
///
/// QR pairing payloads use the `noteink://pair?token=XXXX` scheme. A host
/// advertises its service type `_notelink._tcp.local` via mDNS. Pairing tokens
/// are random, locally generated, and revocable.
class PairingService {
  PairingService._();

  static const String pairScheme = 'noteink://pair';
  static const String tokenQueryKey = 'token';

  /// Generates a random pairing token.
  static String generateToken() => PairingTokens.generate();

  /// Builds the QR payload for pairing.
  static String buildQrPayload({required String token, String? host, int? port}) {
    final Uri uri = Uri(
      scheme: 'noteink',
      host: 'pair',
      queryParameters: <String, String>{
        'token': token,
        if (host != null) 'host': host,
        if (port != null) 'port': port.toString(),
      },
    );
    return uri.toString();
  }

  /// Parses a `noteink://pair?token=XXXX` payload.
  ///
  /// Returns null when the payload is not a valid pairing URI.
  static PairingPayload? parseQrPayload(String payload) {
    try {
      final Uri uri = Uri.parse(payload.trim());
      if (uri.scheme != 'noteink' || uri.host != 'pair') {
        return null;
      }
      final String? token = uri.queryParameters['token'];
      if (token == null || token.isEmpty) {
        return null;
      }
      final int? port = int.tryParse(uri.queryParameters['port'] ?? '');
      return PairingPayload(
        token: token,
        host: uri.queryParameters['host'],
        port: port,
      );
    } catch (_) {
      return null;
    }
  }

  /// Builds a renderable QR code for [payload].
  static QrCode buildQrCode(String payload) {
    return QrCode(payload: QrPayload.fromString(payload));
  }
}

/// A parsed pairing payload from a QR code.
class PairingPayload {
  const PairingPayload({required this.token, this.host, this.port});

  final String token;
  final String? host;
  final int? port;
}
