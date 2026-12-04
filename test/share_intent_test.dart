import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/domain/entities/media.dart';
import 'package:note_link/services/share_intent_service.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

void main() {
  test('sharedTitle uses the first line and truncates long text', () {
    expect(sharedTitle('Shopping list\nmilk\neggs'), 'Shopping list');
    expect(sharedTitle('   '), 'Shared note');
    final String long = 'x' * 120;
    final String title = sharedTitle(long);
    expect(title.length, lessThanOrEqualTo(61));
    expect(title.endsWith('…'), isTrue);
  });

  test('kindForShared maps shared media to media kinds', () {
    expect(
      kindForShared(SharedMediaFile(path: 'a.jpg', type: SharedMediaType.image)),
      MediaKind.image,
    );
    expect(
      kindForShared(
        SharedMediaFile(path: 'a.bin', type: SharedMediaType.file, mimeType: 'audio/mpeg'),
      ),
      MediaKind.audio,
    );
    expect(
      kindForShared(
        SharedMediaFile(path: 'a.mp4', type: SharedMediaType.video),
      ),
      MediaKind.file,
    );
    expect(
      kindForShared(
        SharedMediaFile(path: 'a.pdf', type: SharedMediaType.file, mimeType: 'application/pdf'),
      ),
      MediaKind.file,
    );
  });
}
