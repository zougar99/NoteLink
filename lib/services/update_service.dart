import 'dart:convert';

import 'package:http/http.dart' as http;

/// Information about a GitHub release used for update checks.
class ReleaseInfo {
  const ReleaseInfo({required this.tagName, required this.releaseUrl, required this.name});

  final String tagName;
  final String releaseUrl;
  final String name;
}

/// Checks GitHub Releases for newer NoteLink versions.
class UpdateService {
  UpdateService({required this.owner, required this.repo});

  final String owner;
  final String repo;

  static const String apiBaseUrl = 'https://api.github.com/repos';

  Future<ReleaseInfo?> checkForUpdate({required String currentVersion}) async {
    final String url = '$apiBaseUrl/$owner/$repo/releases/latest';
    final http.Client client = http.Client();
    try {
      final http.Response response = await client.get(
        Uri.parse(url),
        headers: <String, String>{'Accept': 'application/vnd.github+json'},
      );
      if (response.statusCode != 200) {
        return null;
      }
      final dynamic body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        return null;
      }
      final String tagName = (body['tag_name'] as String?) ?? '';
      final String name = (body['name'] as String?) ?? tagName;
      final String htmlUrl = (body['html_url'] as String?) ?? '';
      final String latestVersion = tagName.replaceFirst(RegExp(r'^v'), '');
      if (!_isNewer(latestVersion, currentVersion)) {
        return null;
      }
      return ReleaseInfo(tagName: tagName, releaseUrl: htmlUrl, name: name);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  bool _isNewer(String latest, String current) {
    final List<int> latestParts = latest.split('.').map(int.tryParse).whereType<int>().toList();
    final List<int> currentParts = current.split('.').map(int.tryParse).whereType<int>().toList();
    for (int i = 0; i < latestParts.length; i++) {
      final int l = i < latestParts.length ? latestParts[i] : 0;
      final int c = i < currentParts.length ? currentParts[i] : 0;
      if (l != c) {
        return l > c;
      }
    }
    return false;
  }
}
