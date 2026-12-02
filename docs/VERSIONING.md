# Versioning

- App version: `1.0.0` (`appVersion`), build `appVersionCode = 1`, pubspec `1.0.0+1`.
- `appPackage`: `com.note_link.app` (Android); Windows `NoteLink.exe`.
- **Backup format version**: `AppConstants.backupFormatVersion = 1`.
- **DB schema version**: `AppDatabase.schemaVersion = 2`.
- **Sync**: no separate protocol version; `SyncOp` shape; last-writer-wins.
- **Update check**: `UpdateService` reads GitHub Releases `tag_name`, compares
  semver `x.y.z`, returns newer `ReleaseInfo`. 

Releases are tagged `vX.Y.Z`; CI `release.yml` builds Android + Windows artifacts.
