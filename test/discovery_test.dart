import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/data/sync/lan_discovery.dart';

void main() {
  test('decode accepts a valid advertisement and rejects bad ones', () {
    final DiscoveredDevice? device = LanDiscovery.decode(
      'NoteLink/1|abc|NoteLink-A1B2|8081',
      selfId: 'other',
      address: '192.168.1.23',
    );
    expect(device, isNotNull);
    expect(device!.name, 'NoteLink-A1B2');
    expect(device.port, 8081);
    expect(device.address, '192.168.1.23');

    expect(
      LanDiscovery.decode('NoteLink/1|self|Me|8080', selfId: 'self', address: '127.0.0.1'),
      isNull,
      reason: 'own advertisement is ignored',
    );
    expect(
      LanDiscovery.decode('NoteLink/1|x|Name|not-a-port', selfId: 'me', address: '127.0.0.1'),
      isNull,
    );
    expect(
      LanDiscovery.decode('Other/1|x|Name|8080', selfId: 'me', address: '127.0.0.1'),
      isNull,
    );
    expect(
      LanDiscovery.decode('NoteLink/1|x|Name|99999', selfId: 'me', address: '127.0.0.1'),
      isNull,
    );
  });

  test('a host advertisement is discovered over UDP', () async {
    final LanDiscovery host = LanDiscovery();
    final LanDiscovery scanner = LanDiscovery();
    final List<DiscoveredDevice> found = <DiscoveredDevice>[];
    await scanner.listen(onDiscovered: found.add);
    await host.advertise(name: 'NoteLink-TEST', syncPort: 8400);

    for (int attempt = 0; attempt < 60 && found.isEmpty; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    expect(found, isNotEmpty, reason: 'the advertisement should reach the scanner');
    expect(found.first.name, 'NoteLink-TEST');
    expect(found.first.port, 8400);

    await host.stop();
    await scanner.stop();
  });
}
