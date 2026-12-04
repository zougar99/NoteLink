/// Encodes and decodes `notelink://pair` QR payloads for instant LAN pairing.
class QrPairingPayload {
  const QrPairingPayload({
    required this.host,
    required this.port,
    required this.token,
    required this.deviceName,
  });

  final String host;
  final int port;
  final String token;
  final String deviceName;

  String toUriString() {
    return Uri(
      scheme: 'notelink',
      host: 'pair',
      queryParameters: <String, String>{
        'host': host,
        'port': port.toString(),
        'token': token,
        'name': deviceName,
      },
    ).toString();
  }

  static QrPairingPayload? tryParse(String raw) {
    final Uri? uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'notelink' || uri.host != 'pair') {
      return null;
    }
    final String host = uri.queryParameters['host'] ?? '';
    final int? port = int.tryParse(uri.queryParameters['port'] ?? '');
    final String token = uri.queryParameters['token'] ?? '';
    final String name = uri.queryParameters['name'] ?? 'NoteLink Device';
    if (host.isEmpty || port == null || token.isEmpty) {
      return null;
    }
    return QrPairingPayload(
      host: host,
      port: port,
      token: token,
      deviceName: name,
    );
  }
}
