import 'dart:convert';
import 'dart:io';

import '../core/constants.dart';

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    this.sizeBytes = 0,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

class UpdateInfo {
  const UpdateInfo({
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
    this.assets = const <ReleaseAsset>[],
  });

  final String latestVersion;
  final String releaseUrl;
  final String releaseNotes;
  final List<ReleaseAsset> assets;

  /// Returns the best download URL for the current platform (`.apk` on Android,
  /// `.zip` or `.exe` on Windows), falling back to [releaseUrl].
  String get downloadUrlForCurrentPlatform {
    if (Platform.isAndroid) {
      for (final ReleaseAsset asset in assets) {
        if (asset.name.toLowerCase().endsWith('.apk')) {
          return asset.downloadUrl;
        }
      }
    } else if (Platform.isWindows) {
      for (final ReleaseAsset asset in assets) {
        final String lower = asset.name.toLowerCase();
        if (lower.endsWith('.exe') || lower.endsWith('.msix')) {
          return asset.downloadUrl;
        }
      }
      for (final ReleaseAsset asset in assets) {
        if (asset.name.toLowerCase().endsWith('.zip')) {
          return asset.downloadUrl;
        }
      }
    }
    return releaseUrl;
  }
}

class UpdateService {
  UpdateService({
    this.owner = AppConstants.githubOwner,
    this.repo = AppConstants.githubRepo,
    HttpClient? httpClient,
  }) : _httpClient = httpClient;

  final String owner;
  final String repo;
  final HttpClient? _httpClient;

  Future<UpdateInfo?> checkForUpdate(String currentVersion) async {
    final Uri uri = Uri.parse(
      'https://api.github.com/repos/$owner/$repo/releases/latest',
    );
    final HttpClient client = _httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('Accept', 'application/vnd.github+json');
      request.headers.set('User-Agent', 'NoteLink-App');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        return null;
      }
      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> data =
          jsonDecode(body) as Map<String, dynamic>;
      return parseReleaseJson(data, currentVersion);
    } catch (_) {
      return null;
    } finally {
      if (_httpClient == null) {
        client.close();
      }
    }
  }

  /// Parses a GitHub release JSON payload and returns [UpdateInfo] if
  /// `tag_name` is newer than [currentVersion], or `null` otherwise.
  static UpdateInfo? parseReleaseJson(
    Map<String, dynamic> data,
    String currentVersion,
  ) {
    final String rawTag = (data['tag_name'] as String? ?? '').trim();
    final String latest = rawTag.replaceFirst(RegExp(r'^v', caseSensitive: false), '');
    final String htmlUrl = (data['html_url'] as String? ?? '').trim();
    if (latest.isEmpty || htmlUrl.isEmpty) {
      return null;
    }
    if (!isNewerVersion(latest, currentVersion)) {
      return null;
    }
    final String notes = (data['body'] as String? ?? '').trim();
    final List<ReleaseAsset> assets = <ReleaseAsset>[];
    final dynamic rawAssets = data['assets'];
    if (rawAssets is List<dynamic>) {
      for (final dynamic item in rawAssets) {
        if (item is Map<String, dynamic>) {
          final String name = (item['name'] as String? ?? '').trim();
          final String url =
              (item['browser_download_url'] as String? ?? '').trim();
          final int size = (item['size'] as num?)?.toInt() ?? 0;
          if (name.isNotEmpty && url.isNotEmpty) {
            assets.add(
              ReleaseAsset(name: name, downloadUrl: url, sizeBytes: size),
            );
          }
        }
      }
    }
    return UpdateInfo(
      latestVersion: latest,
      releaseUrl: htmlUrl,
      releaseNotes: notes,
      assets: assets,
    );
  }

  /// Returns `true` if [latest] is strictly newer than [current] using semver.
  static bool isNewerVersion(String latest, String current) {
    final String cleanLatest =
        latest.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+').first;
    final String cleanCurrent =
        current.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+').first;
    final List<int> a = cleanLatest
        .split('.')
        .map((String s) => int.tryParse(s) ?? 0)
        .toList();
    final List<int> b = cleanCurrent
        .split('.')
        .map((String s) => int.tryParse(s) ?? 0)
        .toList();
    final int len = a.length > b.length ? a.length : b.length;
    for (int i = 0; i < len; i++) {
      final int av = i < a.length ? a[i] : 0;
      final int bv = i < b.length ? b[i] : 0;
      if (av > bv) return true;
      if (av < bv) return false;
    }
    return false;
  }

  /// Opens [url] in the system browser (Windows/Android).
  static Future<bool> openUrl(String url) async {
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', <String>['/c', 'start', '', url]);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', <String>[url]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', <String>[url]);
        return true;
      }
      if (Platform.isAndroid) {
        final ProcessResult res = await Process.run(
          'am',
          <String>['start', '-a', 'android.intent.action.VIEW', '-d', url],
        );
        return res.exitCode == 0;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  /// Downloads [url] to [destinationPath] and reports progress (0.0 to 1.0).
  Future<File?> downloadAsset(
    String url,
    String destinationPath, {
    void Function(double progress)? onProgress,
  }) async {
    final HttpClient client = _httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url));
      request.headers.set('User-Agent', 'NoteLink-App');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        return null;
      }
      final int total = response.contentLength;
      int received = 0;
      final File file = File(destinationPath);
      await file.parent.create(recursive: true);
      final IOSink sink = file.openWrite();
      await for (final List<int> chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      return file;
    } catch (_) {
      return null;
    } finally {
      if (_httpClient == null) {
        client.close();
      }
    }
  }
}
