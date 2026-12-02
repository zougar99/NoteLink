# NoteLink

**Your Notes. Connected.**

NoteLink is a minimalist, cross-platform notes app for **Android + Windows** with
local Wi-Fi synchronization. No cloud. No internet required. Your notes stay on
your devices.

- **Branding:** black surfaces, red accent, subtle blue secondary; light + dark themes.
- **Notes:** create / read / edit / delete, auto-save, creation + modification dates,
  search by title/content, copy content. Clean editor. No unrelated features.
- **Local Wi-Fi sync (no cloud):**
  - Windows = primary local sync host (authenticated local API + WebSocket).
  - Android = sync client.
  - mDNS / Bonjour discovery (`_notelink._tcp.local`) + manual IP fallback.
  - Pairing tokens; QR pairing (`noteink://pair?token=XXXX`).
  - WebSocket real-time + REST fallback; auto-reconnect; pending queue; duplicate
    prevention; last-writer-wins conflict resolution; offline-safe pending writes;
    never overwrite newer with older.
- **Storage:** SQLite via Drift. UUID, title, content, created/modified, device id,
  sync status, soft delete; migrations + transactions.
- **Notifications:** Android channels + Windows toasts; toggleable categories.
- **Backup/restore:** versioned local JSON backups.
- **Security:** pairing auth, validation, rate limiting, revoke; no external services.
- **GitHub updates + CI.**

## Requirements

- Flutter **3.50.1 stable** (Dart 3.14.0)
- Windows build: Visual Studio 2022/2026 Build Tools + Windows 10 SDK (`flutter build windows`)
- Android build: Android SDK + `flutter build apk` (see [docs/INSTALL.md](docs/INSTALL.md))

## Quick start

```sh
# Install Flutter 3.50.1 stable, then:
flutter pub get
dart run build_runner build --delete-conflicting-outputs

# Run
flutter run -d windows        # Windows desktop (sync host)
flutter run                   # Android (sync client)

# Verify
flutter analyze
flutter test
```

## Build artifacts

```sh
# Android APK
flutter build apk --release

# Windows
flutter build windows --release
# portable zip + packaging: scripts/build_windows.ps1
# Android: scripts/build_android.sh
```

## Sync model

- Windows host binds `0.0.0.0:8080`, WebSocket `/ws`, REST `/api/notes`.
- Sync op: `SyncOp { id, type upsert|remove, title, content, createdAt, updatedAt, deviceId }`.
- Host applies conflict-resolved op then rebroadcasts; clients push pending
  (`status != synced` or deleted) and requeue on failure; newer `updatedAt` wins;
  equal timestamps idempotent.
- Offline writes are never lost; pending queue flushes on reconnect; duplicate
  ops are safe; tombstones prevent resurrection; stale ops never overwrite newer.

## Docs

- [Architecture](docs/ARCHITECTURE.md)
- [Sync protocol](docs/SYNC.md)
- [Pairing & QR](docs/PAIRING.md)
- [Build](docs/BUILD.md)
- [Install](docs/INSTALL.md)
- [Testing](docs/TESTING.md)
- [Notifications](docs/NOTIFICATIONS.md)
- [Backup](docs/BACKUP.md)
- [Versioning](docs/VERSIONING.md)

## Project structure

```
lib/
  core/        constants, device identity, logger, version
  data/        drift database + dao, repositories, sync (server/client/engine/mdns)
  domain/      entities, repository interfaces
  features/    notes, editor, search, settings, sync/pairing screens
  providers/   Riverpod providers
  services/    notifications, backup, updates
  theme/       light + dark themes
android/       Android scaffold (com.note_link.app)
windows/       Windows scaffold (NoteLink)
test/          unit + widget + scenario tests
docs/          documentation
scripts/       build + icon scripts
.github/       CI/CD workflows
```

## License

See [LICENSE](LICENSE).
