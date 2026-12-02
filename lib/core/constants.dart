/// Central application constants for NoteLink.
class AppConstants {
  AppConstants._();

  static const String appName = 'NoteLink';
  static const String tagline = 'Your Notes. Connected.';

  /// Local TCP port used by the Windows synchronization host.
  static const int syncPort = 8080;

  /// Address the synchronization host binds to (all interfaces of the LAN).
  static const String syncBindAddress = '0.0.0.0';

  /// mDNS service type used for automatic local discovery.
  static const String mDnsServiceType = '_notelink._tcp.local';

  /// mDNS service name advertised by the Windows host.
  static const String mDnsServiceName = 'NoteLink';

  /// Pairing message prefix used over the WebSocket channel.
  static const String wsPath = '/ws';

  /// REST endpoint prefix used as fallback transport.
  static const String restBasePath = '/api/notes';

  /// Backup file format version.
  static const int backupFormatVersion = 1;

  /// Synchronization status values persisted in SQLite.
  static const int syncStatusPending = 0;
  static const int syncStatusSynced = 1;
  static const int syncStatusFailed = 2;
}
