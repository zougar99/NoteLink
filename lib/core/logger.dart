import 'package:flutter/foundation.dart';

/// Simple logger used across NoteLink.
///
/// Keeps logs local to the device and never writes sensitive pairing tokens.
class AppLogger {
  AppLogger._();

  static void info(String message) {
    debugPrint('[NoteLink] INFO: $message');
  }

  static void warn(String message) {
    debugPrint('[NoteLink] WARN: $message');
  }

  static void error(String message, {Object? error}) {
    debugPrint('[NoteLink] ERROR: $message');
    if (error != null) {
      debugPrint('[NoteLink] ERROR detail: $error');
    }
  }

  static void debug(String message) {
    debugPrint('[NoteLink] DEBUG: $message');
  }
}
