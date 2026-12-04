# NoteLink

**Your Notes. Your Media. All Connected.**

NoteLink is a local-first notes, media and synchronization app for **Windows and
Android**. No cloud, no account, no telemetry — your content stays on your devices
and can move between them over your own Wi-Fi.

## What is implemented

- **Notes** — create, edit, autosave, duplicate, pin, favorite, archive, soft
  delete/restore, rich Markdown toolbar with rendered preview, word/character
  counts, custom card colors, note revisions with version history and restore,
  built-in and custom **templates**, **linked notes** with backlinks, a
  duplicate-notes review (never automatic), lightweight **reminders**,
  **quick capture** (`Ctrl+Shift+N`) and **global search** across notes, media,
  tags and categories.
- **Organization** — categories and tags with live counts, inline tag creation,
  filtering, sorting, search, activity timeline.
- **Media** — content-addressed local media store: image gallery with zoom viewer,
  audio studio (record with live waveform, playback, seek, speed), file library,
  Smart Inbox for unfiled items, storage overview. Identical files are stored once.
- **Local sync (Windows host ↔ Android client)** — authenticated HTTP/WebSocket on
  port 8080, manual IP + pairing token, pull/push, automatic propagation of local
  edits, last-writer-wins conflict resolution, offline pending queue.
- **UI** — premium dark/light themes with six accents, desktop sidebar shell,
  responsive layout that collapses to an icon rail on phones, keyboard shortcuts,
  context menus, empty states, toasts.

## Requirements

- Flutter **3.50.1 stable** (Dart 3.14.0)
- Windows: Visual Studio 2022/2026 Build Tools + Windows 10/11 SDK
- Android: Android SDK + accepted licenses

## Quick start

```sh
flutter pub get
dart run build_runner build

# Windows (see docs/BUILD.md for the plugin-junction workaround)
flutter run -d windows

# Android
flutter build apk --release --target-platform android-arm64
```

## Connect Windows and Android

1. On Windows launch NoteLink — the sync host starts automatically and listens on
   port **8080**. Allow NoteLink through the Windows firewall for private
   networks if asked.
2. Open **Connected Devices** in NoteLink and note the **pairing token** and the
   Windows **LAN address** (e.g. `192.168.1.23`).
3. Install the APK on the Android device and put both devices on the same Wi-Fi
   (an access point bridged to the same router also works; a repeater in a
   different isolation mode may block direct connections).
4. On Android open **Connected Devices**, press **Scan network** (the address is
   filled automatically) or type it, enter the token, press **Connect**. Existing
   notes are pulled and local notes are pushed.
5. Edits on either device then propagate automatically while connected. Use
   **Pull changes** / **Push pending** for a manual resync.

## Docs

- [Build](docs/BUILD.md) — including the Windows plugin repair script
- [Architecture](docs/ARCHITECTURE.md) · [Sync protocol](docs/SYNC.md)
- [Testing](docs/TESTING.md) · [Backup](docs/BACKUP.md)
- [Status tracker](DEVELOPMENT_PROGRESS.md) · [Changelog](CHANGELOG.md)

## Project structure

```
lib/
  app/          app root, shell, navigation sections
  core/         constants, device identity, formatting, logging
  design/       tokens, themes, component library
  data/         drift database + DAOs, repositories, media store, sync client/server
  domain/       entities + repository interfaces
  features/     home, notes, editor, inbox, images, audio, files, tags,
                activity, devices, settings
  providers/    Riverpod wiring
  services/     audio, notifications, backup, sync controller
  windows/      runner and generated plugin registrant
```

## License

See [LICENSE](LICENSE).
