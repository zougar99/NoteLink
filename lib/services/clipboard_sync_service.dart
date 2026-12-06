import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

/// Manages clipboard synchronization between paired devices without echo loops.
class ClipboardSyncService {
  String? _lastHash;

  String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

  /// Reads the current clipboard text if it has changed since the last sync.
  Future<String?> readNewClipboardText() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String text = (data?.text ?? '').trim();
    if (text.isEmpty) return null;
    final String h = _hash(text);
    if (h == _lastHash) return null;
    _lastHash = h;
    return text;
  }

  /// Writes text received from a remote device into the local clipboard.
  Future<void> applyRemoteClipboard(String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _lastHash = _hash(trimmed);
    await Clipboard.setData(ClipboardData(text: trimmed));
  }
}
