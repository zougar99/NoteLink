import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/services/app_lock_service.dart';
import 'package:notelink/services/payload_crypto.dart';
import 'package:notelink/services/qr_pairing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppLockService', () {
    test('sets, verifies, and clears PIN using salted hash', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppLockService lock = AppLockService();

      expect(await lock.isPinEnabled(), isFalse);
      await lock.setPin('4829');
      expect(await lock.isPinEnabled(), isTrue);
      expect(await lock.verifyPin('4829'), isTrue);
      expect(await lock.verifyPin('0000'), isFalse);

      await lock.clearPin();
      expect(await lock.isPinEnabled(), isFalse);
    });
  });

  group('PayloadCrypto', () {
    test('signs and verifies payload with HMAC-SHA256', () {
      const String payload = '{"id":"1","title":"Hello"}';
      const String token = 'secret-pairing-token';
      final String sig = PayloadCrypto.sign(payload, token);

      expect(PayloadCrypto.verify(payload, token, sig), isTrue);
      expect(PayloadCrypto.verify(payload, 'wrong-token', sig), isFalse);
      expect(PayloadCrypto.verify('$payload ', token, sig), isFalse);
    });
  });

  group('QrPairingPayload', () {
    test('round-trips URI encoding and decoding', () {
      const QrPairingPayload original = QrPairingPayload(
        host: '192.168.1.42',
        port: 8080,
        token: 'abc-123',
        deviceName: 'My Windows PC',
      );
      final String encoded = original.toUriString();
      final QrPairingPayload? decoded = QrPairingPayload.tryParse(encoded);

      expect(decoded, isNotNull);
      expect(decoded!.host, '192.168.1.42');
      expect(decoded.port, 8080);
      expect(decoded.token, 'abc-123');
      expect(decoded.deviceName, 'My Windows PC');
    });

    test('returns null for invalid URIs', () {
      expect(QrPairingPayload.tryParse('https://example.com'), isNull);
      expect(QrPairingPayload.tryParse('notelink://pair?host=1.2.3.4'), isNull);
    });
  });
}
