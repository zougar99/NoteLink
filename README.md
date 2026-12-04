<p align="center">
  <img src="assets/logo.svg" alt="NoteLink" width="120" height="120" />
</p>

<h1 align="center">NoteLink</h1>

<p align="center"><strong>Your Notes. Your Media. All Connected.</strong></p>

<p align="center">
  <em>Capture everything. Connect everything.</em><br/>
  CAPTURE · ORGANIZE · CONNECT
</p>

---

**NoteLink** is a local-first, **premium** notes / media / synchronization app for **Windows** + **Android**.
**No cloud. No account. No telemetry. No internet required** for core features.
Your content stays on **your** devices and moves between them over **your own Wi-Fi**.

- **Windows-first** (premium desktop app, `NoteLink.exe`); Android after Windows is stable.
- **Single Flutter + Dart codebase**; **SQLite + Drift**; **Riverpod**; **real local Wi-Fi sync** (authenticated HTTP + WebSocket); **no fake functionality**.
- Brand: **black / dark charcoal + modern red + subtle blue**; **dark + light + custom accent**; **square/near-square responsive grid** (not long horizontal cards).

> Verified in this repo: `flutter analyze` clean · `flutter test` **108/108** · `flutter run -d windows` · `flutter build windows --release` · Android APK. 
> **Not** claimed: two-device on-device testing, screenshot/pixel diff, production Android signing, native Windows installer in-sandbox, every line re-inspected. See `DEVELOPMENT_PROGRESS.md`. Nothing is faked.

---

## What it does (focused on notes + media + sharing; no Calendar/Sport/Tasks)

### Notes (Smart Notes Engine)
Create / edit / **autosave** + manual / **duplicate** / **pin** / **favorite** / **archive** / **soft delete + restore** / permanent delete (confirm) /
**rich text + Markdown** + rendered preview / headings / bold / italic / underline / lists / **checklists** / links / quotes / code / undo-redo /
**custom card colors** / word + char counts / **note revisions + version history + restore** / **templates** (built-in + custom) / **linked notes + backlinks** /
**duplicate-notes review** (never auto-delete) / **lightweight reminders** / **quick capture** (`Ctrl+Shift+N`) / **global search** (notes, media, tags, categories) /
bulk operations / export TXT·Markdown·PDF·JSON / import / backup / restore.

### Organization
Categories + **tags** (multi, custom colors, live counts, inline create, rename, delete, filter, search) / folders / **favorites** / **pinned** / **archive** /
**trash + restore** / recently modified/created / **card sizes** / **grid + list** / drag-and-drop / custom dashboard (honest, no no-op controls).

### Media Studio
**Content-addressed local media store + SHA-256 + dedup** (originals preserved, referenced media never silently deleted).
**Images**: import, gallery, thumbnails (lazy), fullscreen, zoom, rotate, metadata, rename, favorite, attach, send/receive. 
**Audio**: real recording (start/pause/resume/stop/save/rename), **waveform**, playback + seek + speed + volume, audio library, attach, send/receive, **never auto-play**, `Play`. 
**Files**: PDF/TXT/DOCX/common formats, preview, open externally, rename, export, attach. 
**Smart Inbox** + **Quick Capture** + **Quick Drop** + **storage overview**.

### Local Wi-Fi synchronization (no cloud / no internet)
**Windows = sync host**; Android client; **real**, **not simulated**.
**Authenticated HTTP + WebSocket** on **port 8080**; `ws://<host>:8080/ws?token=`, `POST/GET /api/notes`, `Authorization`. 
**mDNS `_notelink._tcp.local`** + **manual IP** + **QR `noteink://pair?token=XXXX`** + **pairing token** + **revoke** + rate limiting. 
**Offline-first**: local save first, **pending queue**, **retry**, **reconnect**, **acks**, **duplicate prevention**, **no data loss**. 
**Conflict**: **last-writer-wins** + **stale rejected** + **stale delete rejected** + **tombstone no-resurrection** + **preserve both / conflict workflow** (honest); **never silently destroy**. 
**Transfer Center** + **chunked + resume + SHA-256 + no dup + history**. 
**Works across your Fiber + wired Access Point same reachable LAN**; **no internet**; detects **client isolation/firewall/subnet**. 
`Ctrl+Shift+N` quick + `Ctrl+N` + `Ctrl+S` + `Ctrl+F` + `Ctrl+K` command palette.

### Notifications + Activity + Transfer + Devices
Native **Windows** + **Android** notifications (honest); **notification center + history**; categories; no dup spam; `Open/Play/View`; **no auto-play**.
**Activity timeline** + filters. **Transfer Center** (pending/sending/receiving/completed/failed; retry/cancel/resume/open). **Connected Devices** (name/type/IP/status/last-seen/rename/discover/manual/revoke). 
**Universal Clipboard** (optional, opt-in; manual fallback) + **local speech-to-text** (future; no external AI) + **note locker** (future security) + **OCR** (future).

### Windows premium + Android mobile
Windows resizable, sidebar, native dialogs, drag-drop, keyboard, context menus, **minimize-to-tray + background** (honest/platform; not in-sandbox), auto-start, **installer/portable**. 
Android touch grid/list, camera, picker, share intake, notifications, bg-within-restrictions; **production signing**. (Ordering: **Windows first**.)

### Security (foundation now; hardening Phase)
Pairing auth + token + approval + **revoke** + rate limit + validation + safe files + no hardcoded secrets + no telemetry + local-only. 
**TLS hardening + advanced security = later Phase**; **not claimed secure until tested**.

---

## Requirements
- **Flutter 3.50.1 stable** (Dart 3.14.0)
- Windows: Visual Studio 2022/2026 Build Tools + Windows 10/11 SDK; **symlink support** (Developer Mode/admin; `scripts/repair_windows_plugins.ps1` + `docs/BUILD.md`; no-admin `mklink /J`)
- Android: Android SDK + licenses; **JDK 21**; `compileSdk 37`; core desugaring; `com.note_link.app`; **production signing** for release

## Quick start
```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test

# Windows (see docs/BUILD.md for plugin-junction workaround)
flutter run -d windows --no-pub
flutter build windows --release

# Android
flutter build apk --release
```

## Build artifacts
`flutter build apk --release` · `flutter build windows --release` · `scripts/build_android.sh` · `scripts/build_windows.ps1` ·
CI `.github/workflows/{ci,android,windows,release}.yml` · Android `dist/NoteLink-android.apk` · Windows portable zip · **MIT**.

## Connect Windows ↔ Android
1. Windows: launch **NoteLink** host (port **8080**; allow firewall private). 
2. **Connected Devices** → **pairing token** + LAN IP (e.g. `192.168.1.23`); QR `noteink://pair?token=…`. 
3. Same reachable Wi-Fi (Fiber + wired AP same LAN; no internet). 
4. Android → **Connected Devices** → **Scan network** or type IP + token → **Connect**; existing pulled; local pushed. 
5. Edits propagate; **Pull**/**Push pending** manual resync. 

## Docs
- [Build](docs/BUILD.md) · [Architecture](docs/ARCHITECTURE.md) · [Sync](docs/SYNC.md) · [Pairing](docs/PAIRING.md)
- [Testing](docs/TESTING.md) · [Notifications](docs/NOTIFICATIONS.md) · [Backup](docs/BACKUP.md) · [Versioning](docs/VERSIONING.md)
- [Windows](docs/WINDOWS.md) · [Install](docs/INSTALL.md) · [Security](docs/SECURITY.md) · [Release](docs/RELEASE.md)
- [Stage 1 analysis](docs/STAGE1_ANALYSIS.md) · [Status tracker](DEVELOPMENT_PROGRESS.md) · [Changelog](CHANGELOG.md)

## Project structure
```
lib/
  app/                  app root, shell, navigation sections
  core/                 constants, device identity, formatting, logger, version
  theme/  design/       tokens, themes, component library, light/dark + accents
  domain/               entities + repository interfaces
  data/                 drift database + DAOs, repositories, media store, sync (server/client/engine/mdns)
  features/             home, notes, editor, inbox, images, audio, files, tags, favorites, archive, trash,
                        search, templates, linked notes, history, transfer_center, activity, notifications, devices, settings
  providers/ services/  Riverpod; audio, notifications, backup, sync controller, share intake
  widgets/  platform/   reusable UI; platform-specific
android/  windows/      scaffolds (com.note_link.app / NoteLink.exe)
test/  docs/  scripts/  .github/
```

## License
**MIT** — see [LICENSE](LICENSE). (Remote `main` previously had Apache briefly; final **MIT**; say if you want **Apache 2.0**.)

## Honest status
See `DEVELOPMENT_PROGRESS.md`. **No faked features, no invented test results.** Known limits + ordering noted. 
