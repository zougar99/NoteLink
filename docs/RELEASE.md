# Release 1.0.0

Local-first notes, media and LAN synchronization for Windows and Android.

## Artifacts (dist/)

| File | Platform | Size | Notes |
|---|---|---|---|
| `NoteLink-windows-1.0.0.zip` | Windows x64 | ~14 MB | Portable: unzip, run `NoteLink.exe`. No installer required. |
| `NoteLink-android.apk` | Android ARM64 | ~21 MB | Release build, **debug-signed** (manual install). |
| `NoteLink-android-debug.apk` | Android | — | Removed from dist; debug APK only when needed. |

Windows build: `flutter build windows --release` (see [BUILD.md](BUILD.md) for the
plugin-junction workaround). Android: `flutter build apk --release
--target-platform android-arm64`.

## Install

- **Windows**: unzip anywhere, run `NoteLink.exe`. Data lives in
  `%APPDATA%\com.note_link\` (SQLite + `media/`).
- **Android**: copy the APK, allow "install unknown apps", install. Grant
  notifications (and microphone if you record audio).
- Connect the two: see [INSTALL.md](INSTALL.md#connect-windows-and-android).

## What is in this release

- Notes with autosave, Markdown authoring + preview, revisions with restore,
  note templates (built-in and custom), linked notes with backlinks, a
  duplicate-notes review, lightweight reminders, quick capture and global search
  across notes, media, tags and categories.
- Categories, tags, favorites, pinning, archive, trash.
- Images, audio studio, files, Smart Inbox, content-addressed media store.
- Notification centre and activity timeline.
- Transfer Centre with progress, retry and resumable downloads.
- Windows ↔ Android LAN sync: authenticated host, manual IP + token, notes and
  media, automatic propagation of edits.
- Desktop shell with sidebar; phone layout with bottom navigation.
- 73 automated tests, `dart analyze` clean.

## Known limitations (honest)

- Sync is **plain HTTP/WebSocket on the LAN** (no TLS); token is the only secret.
- **Discovery by UDP broadcast** (Scan network) + pairing token; no QR code yet.
- **Media transfers resume** (downloads via HTTP Range, uploads via chunk
  sessions). 512 MB cap; only one upload session per content hash at a time.
- Notes (content, metadata, tags, linked notes) and media sync; custom templates
  merge between devices on connect.
- Android: the **share sheet** works (text/images/files); camera scanner and a
  background sync service are not implemented.
- APK is debug-signed; Play Store publishing is not configured.
- Two-device validation must be done on your own network; the protocol is covered
  by loopback socket tests only.
- Windows build on machines without Developer Mode needs
  `scripts/repair_windows_plugins.ps1` (documented in BUILD.md).

## Verification performed

- `dart analyze` → no issues.
- `flutter test` → 73/73 (notes, sync, media + resume, security 401/429/413,
  tags, activity, desktop + mobile widget tests).
- `flutter build windows --release` and `flutter build apk --release` succeed;
  both launch (Windows release exe verified; host listens on 8080/8081).

## Backup and recovery

Settings → Data → Export backup writes `note_link_backup.json` next to the app
data. Media files live in the `media/` folder; copy it with the JSON to keep
attachments. Restore merges notes by id.
