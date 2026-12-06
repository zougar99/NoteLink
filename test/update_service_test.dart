import 'package:flutter_test/flutter_test.dart';
import 'package:notelink/services/update_service.dart';

void main() {
  group('UpdateService.isNewerVersion', () {
    test('detects newer major, minor, and patch versions', () {
      expect(UpdateService.isNewerVersion('2.0.0', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.1.0', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.0.1', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('v1.0.2', '1.0.1'), isTrue);
    });

    test('returns false for equal or older versions', () {
      expect(UpdateService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.9.9', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.0.0+5', '1.0.0'), isFalse);
    });
  });

  group('UpdateService.parseReleaseJson', () {
    test('parses tag_name, html_url, and assets when newer', () {
      final UpdateInfo? info = UpdateService.parseReleaseJson(
        <String, dynamic>{
          'tag_name': 'v1.2.0',
          'html_url': 'https://github.com/zougar99/NoteLink/releases/tag/v1.2.0',
          'body': 'Bug fixes and sync improvements',
          'assets': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'NoteLink-android.apk',
              'browser_download_url':
                  'https://github.com/zougar99/NoteLink/releases/download/v1.2.0/NoteLink-android.apk',
              'size': 25000000,
            },
            <String, dynamic>{
              'name': 'NoteLink-windows-portable.zip',
              'browser_download_url':
                  'https://github.com/zougar99/NoteLink/releases/download/v1.2.0/NoteLink-windows-portable.zip',
              'size': 30000000,
            },
          ],
        },
        '1.0.0',
      );

      expect(info, isNotNull);
      expect(info!.latestVersion, '1.2.0');
      expect(info.assets.length, 2);
      expect(info.releaseNotes, 'Bug fixes and sync improvements');
    });

    test('returns null when release is not newer', () {
      final UpdateInfo? info = UpdateService.parseReleaseJson(
        <String, dynamic>{
          'tag_name': 'v1.0.0',
          'html_url': 'https://github.com/zougar99/NoteLink/releases/tag/v1.0.0',
        },
        '1.0.0',
      );
      expect(info, isNull);
    });
  });
}
