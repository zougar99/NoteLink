import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/paired_device.dart';

void main() {
  test('PairingTokens.generate produces non-empty unique tokens', () {
    final Set<String> tokens = <String>{};
    for (int i = 0; i < 100; i++) {
      tokens.add(PairingTokens.generate());
    }
    expect(tokens.length, 100);
    expect(tokens.every((t) => t.isNotEmpty), isTrue);
  });

  test('PairingTokens.generateDeviceId produces unique UUIDs', () {
    final Set<String> ids = <String>{
      PairingTokens.generateDeviceId(),
      PairingTokens.generateDeviceId(),
    };
    expect(ids.length, 2);
  });

  test('PairedDevice roundtrips through map', () {
    const PairedDevice device = PairedDevice(deviceId: 'd', deviceName: 'Phone', token: 'tok');
    final PairedDevice copy = PairedDevice.fromMap(device.toMap());
    expect(copy, device);
  });
}
