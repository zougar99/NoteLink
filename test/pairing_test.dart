import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/pairing.dart';

void main() {
  group('PairingService', () {
    test('builds noteink://pair?token=XXXX payload', () {
      final String payload = PairingService.buildQrPayload(token: 'ABC123');
      expect(payload, 'noteink://pair?token=ABC123');
    });

    test('parses valid noteink://pair?token=XXXX', () {
      final PairingPayload? parsed = PairingService.parseQrPayload('noteink://pair?token=ABC123');
      expect(parsed, isNotNull);
      expect(parsed!.token, 'ABC123');
    });

    test('parses host and port', () {
      final PairingPayload? parsed = PairingService.parseQrPayload('noteink://pair?token=X&host=192.168.1.10&port=8080');
      expect(parsed!.token, 'X');
      expect(parsed.host, '192.168.1.10');
      expect(parsed.port, 8080);
    });

    test('rejects invalid scheme', () {
      expect(PairingService.parseQrPayload('http://pair?token=X'), isNull);
    });

    test('rejects missing token', () {
      expect(PairingService.parseQrPayload('noteink://pair'), isNull);
    });

    test('rejects empty token', () {
      expect(PairingService.parseQrPayload('noteink://pair?token='), isNull);
    });

    test('generateToken produces unique tokens', () {
      final Set<String> tokens = <String>{PairingService.generateToken(), PairingService.generateToken()};
      expect(tokens.length, 2);
    });

    test('roundtrip build + parse', () {
      final String payload = PairingService.buildQrPayload(token: 'tok', host: '10.0.0.2', port: 8080);
      final PairingPayload? parsed = PairingService.parseQrPayload(payload);
      expect(parsed!.token, 'tok');
      expect(parsed.host, '10.0.0.2');
      expect(parsed.port, 8080);
    });

    test('buildQrCode produces QrCode', () {
      expect(PairingService.buildQrCode('noteink://pair?token=X'), isNotNull);
    });
  });
}
