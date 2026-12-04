# Stage 1 — Project Analysis (NoteLink)

Date: 2026-12-02 · Analyst: DSH coding agent · Project: `C:\Users\werlist99\Desktop\NoteLink`

This is a factual audit of the existing project. Nothing in this document was inferred
without reading the code or running the toolchain.

## 1. Verified environment

| Item | Result |
|---|---|
| Flutter | 3.50.1 stable (`C:\src\flutter`), Dart 3.14.0 |
| Windows toolchain | Visual Studio Build Tools 2026 18.5.1 — available |
| Android toolchain | `cmdline-tools` component missing (doctor reports `[X]`); a debug APK was built earlier from a different setup |
| Static analysis | `dart analyze` → **No issues found** |
| Test suite | `flutter test` → **52/52 passed** (03 s) |
| Windows binary | `build\windows\x64\runner\Debug\NoteLink.exe` (1.16 MB, built 2026-12-02 15:43) |
| Android binary | `dist\NoteLink-android.apk` (55.2 MB, built 2026-12-02 20:38, debug-signed) |
| Repo state | branch `master`, 1 commit `cba488e`; 9 modified + 3 untracked paths (uncommitted work in progress) |
| Repo size | ~2.0 GB (build output + `.dart_tool`), of which the source is ~4 MB |

## 2. What exists today (real, working)

**Product**: a single Flutter app named NoteLink, tagline “Your Notes. Your Media. All
Connected.”, Material 3, dark default + light theme, red/blue brand colors.
Package id `com.note_link.app`, Windows binary `NoteLink.exe`, version `1.0.0+1`.

**Screens (3 + editor)**:
- `NotesListScreen` — app bar, search field, one filter chip (“All”), responsive square
  grid (default) / list toggle, hover scale animation, FAB to create, shortcuts
  `Ctrl+Shift+N` (new) and `Ctrl+F` (focus search).
- `NoteEditorScreen` — title + plain-text body, Markdown *insert* buttons
  (bold/italic/H1/bullet/checklist), in-note search box (only reports match/no-match),
  word/char count, autosave (500 ms debounce) and `Ctrl+S`, copy content.
- `SettingsScreen` — theme (system/light/dark), two notification toggles, a sync toggle,
  device name/ID, sync port, JSON backup export/restore, about.
- `SyncScreen` — manual host IP + pairing-token fields, connect/disconnect, “push pending”.

**Data**: Drift + SQLite (`notes` table: id UUID, title, content, created_at, updated_at,
device_id, sync_status 0/1/2, deleted_at), schema v2 with a 1→2 migration, transactions,
reactive `watchActiveNotes`. `NoteRepository` interface + `AppRepositoryImpl` (also
implements settings and paired-device storage through SharedPreferences).

**Sync logic (library-level, tested)**: `LocalSyncServer` (HTTP + WebSocket, token auth,
last-writer-wins, tombstone handling, rebroadcast), `LocalSyncClient` (WS with REST
fallback), `LocalSyncEngine`, `SyncConflictResolver`, plus mDNS discovery helper. 52 tests
cover DAO CRUD, pending queue, conflict resolution scenarios A–E, server `applyOp`, backup,
pairing payloads, rate limiter and one widget test.

**Docs/CI**: `docs/ARCHITECTURE.md`, `SYNC.md`, `PAIRING.md`, `BUILD.md`, `INSTALL.md`,
`TESTING.md`, `NOTIFICATIONS.md`, `BACKUP.md`, `VERSIONING.md`, `WINDOWS.md`;
`DEVELOPMENT_PROGRESS.md` (an honest gap list from the previous pass);
4 GitHub workflows, `scripts/build_windows.ps1`, `scripts/build_android.sh`,
`scripts/generate_icons.ps1`.

## 3. Problems and bugs found

### 3.1 Blocking / misleading

1. **Synchronization is not reachable from the UI.** `LocalSyncServer` is never
   constructed anywhere; `syncEngineProvider` builds a client-only engine with
   `server: null, isHost: false`; `LocalSyncEngine.start()` is never called. The Sync
   screen’s “Pair & connect” can only ever fail, and the Settings “Local Wi-Fi sync”
   switch merely writes a `SharedPreferences` key. This is exactly the “fake control”
   case the product brief forbids.
2. **Device identity is not persisted.** `DeviceIdentity.id` generates a new UUID v4 in
   memory each launch (`core/device.dart`). Device identity changes on every app start,
   which breaks any meaningful pairing/sync attribution.
3. **Two conflicting paired-device stores.** `PairingManager` writes one
   newline-separated `paired_devices` blob; `AppRepositoryImpl` writes
   `pairing_token_<id>` / `device_name_<id>` keys. They never see each other’s data.
4. **`Ctrl+Z` in the editor is bound to `_scheduleSave`** — pressing undo silently saves
   instead of undoing. No undo/redo exists.

### 3.2 Correctness / consistency

5. `Note.fromMap`/`toMap` use integer epoch-millis while Drift stores `DateTime` as
   ISO-8601 text (`storeDateTimeAsText: true`). Both paths are used (tests, backup,
   server maps), so timestamp handling is inconsistent and fragile.
6. `SyncOp.toMap()` writes a hard-coded `status: synced` field that the parsers ignore.
7. `AppRepositoryImpl` accepts an `AppDatabase` it never uses (dead constructor arg).
8. `UpdateService` points at placeholder `owner: 'your-org'`, `repo: 'note-link'` and is
   never called — dead code that would fail if wired.
9. `MdnsDiscovery`, `PairingManager`, `RateLimiter`, `SyncSecurity` are implemented but
   never referenced by the app (dead wiring).
10. In-note search does not highlight, scroll to, or filter anything; it only prints a
    helper text. The Markdown toolbar inserts raw markers into a plain `TextField` with no
    rendered preview, so the toolbar’s promise is only half kept.
11. The notes grid card shows title, preview, date and a sync icon only — no favorite,
    pin, tag, attachment or custom-color indicators (the fields do not exist yet).
12. Empty state is a centered text line; no illustrations, no action, no skeleton loading.
13. `flutter doctor` reports the Android `cmdline-tools` component missing, so Android
    builds in this environment are not currently reproducible (the existing APK predates
    this state).

### 3.3 Product/UX gaps vs the brief

14. **No app shell**: no left navigation sidebar, no global search bar, no notification
    bell, no device/sync status indicator. Navigation is a plain `Navigator` stack.
15. Visual language is generic Material: `ColorScheme.fromSeed`, default cards, default
    typography, no spacing/radius/motion scale, no component library, no desktop hover
    affordances beyond one scale effect, no context menus, no toasts, no confirmation
    dialogs, no empty-state system.
16. No light/dark accent customization, no card-size options, no dashboard widgets, no
    layout persistence.
17. Uncommitted work-in-progress in the tree, and 2 GB of build output plus a 55 MB APK
    sitting in the repo working tree.

## 4. Missing features (the bulk of the brief)

Organisation: tags, categories, linked notes, templates, favorites, pinning, archive,
trash/recovery UI, note revisions + restore, duplicate detection, reminders.
Content: attachments (images, audio, files), image gallery + viewer, audio studio
(record/pause/resume/stop, playback, waveform, speed, seek), file library, document
scanner (Android), universal clipboard, quick drop.
Flow: smart inbox, notifications center + history, activity timeline, transfer center with
chunked/resumable transfers, connected-devices screen, global search (media, tags, dates),
quick capture + floating window, keyboard shortcut set, system tray.
Platform: Android mobile-first UI, share intents, camera, background sync.
Sync: real server wiring, discovery + pairing flow with approval, metadata/media sync,
conflict-resolution UI, acknowledgements, resumable file transfer.
Security: TLS/encrypted transport, pairing approval, token storage.
Quality: storage dashboard, performance (isolates, thumbnails, lazy grids), tests for all
of the above, packaging/installers.

## 5. Recommended architecture (evolution, not rewrite)

Keep the existing `core / domain / data / features / providers / services / theme` split
and add the missing layers:

```
lib/
  app/            bootstrap, app widget, router, shell, window/tray wiring
  design/         tokens, themes, component library (buttons, cards, dialogs, empty
                  states, toasts, menus, skeletons, motion)
  core/           constants, errors/result, utils (dates, ids, files, hashing), logging
  domain/         entities (note, revision, attachment, tag, category, inbox item,
                  notification, activity, device, transfer), repository interfaces
  data/
    db/           Drift tables, migrations, DAOs
    repositories/ implementations
    storage/      content-addressed media store, thumbnails, temp uploads
    sync/         protocol, server, client, discovery, transfer engine
  features/       shell, home, notes, editor, inbox, images, audio, files, tags,
                  archive, trash, activity, notifications, transfers, devices, search,
                  settings, quick_capture
  services/       audio recorder/player, notifications, backup, import/export,
                  clipboard, tray, device identity
  providers/      Riverpod wiring
```

**Data model (schema v3+)**:
`notes` (+ `is_pinned`, `is_favorite`, `is_archived`, `color`, `category_id`, `reminder_at`),
`note_revisions`, `categories`, `tags`, `note_tags`, `note_links`, `attachments`
(kind, mime, size, sha256, relative path, thumbnail path, width/height, duration),
`inbox_items`, `notifications`, `activities`, `devices`, `transfers`, `sync_state`,
`settings`. Media bytes live under the app-support `media/` folder, never in SQLite.

**Rules kept**: UUIDs, LWW with explicit conflict records (never silent overwrite),
idempotent ops, tombstones, chunked + resumable transfers, ACK-based completion, no cloud.

## 6. Roadmap (stages and acceptance criteria)

**Stage 2 — Windows frontend**
Design tokens + light/dark + accent; component library; app shell with sidebar, top bar,
global search, quick actions, status area; dashboard with real widgets; notes grid with
small/medium/large/list modes and hover/context actions; rebuilt editor; rebuilt settings
(only implemented options). Acceptance: `dart analyze` clean, widget tests for shell,
grid and editor pass, UI runs on Windows without placeholder controls.

**Stage 3 — Windows backend**
Schema v3 + migrations; pin/favorite/archive/trash/revisions; tags & categories; link
notes; media store + attachments; image gallery; audio studio; file library; smart inbox;
notifications center; activity timeline; global search; storage dashboard; import/export
(TXT/MD/PDF-ready), backup v2. Acceptance: each control in each screen performs a real
persisted action; unit tests per repository.

**Stage 4 — Windows testing/stabilization**
Full test sweep, error states, performance pass (lazy grids, isolates for hashing/import),
Windows manual run checklist, bug fixing. Acceptance: documented test results, no known
blocking bug.

**Stage 5 — Android** mobile-first UI, share sheet, camera/scanner, audio recording,
permissions, notifications.

**Stage 6 — Synchronization** real server wiring (host starts with the app), discovery +
pairing approval, metadata and media sync, transfer center with chunked/resumable
uploads, conflict UI, reconnection/recovery tests.

**Stage 7 — Security** pairing approval, encrypted transport or token-protected session
keys, validation, safe file handling, secure storage.

**Stage 8 — Release** Windows build/installer, Android APK/signing, docs, install/backup
instructions, known limitations, version info.

## 7. Risks / constraints

- Two-device LAN testing cannot be done from this machine; sync will be verified with
  loopback/integration tests and documented as such.
- Android builds need `cmdline-tools` installed (doctor currently fails); will be handled
  at Stage 5.
- Adding media plugins requires `pub get` network access and a Windows plugin build.
- The pre-existing untracked `dist/` APK and 2 GB build tree should be cleaned before a
  release commit.

## 8. Immediate next step

Stage 2 as approved: design system, app shell, dashboard, notes grid/list with real
actions, editor, settings — then Stage 3 data model and media. The existing notes/sync
core and its 52 passing tests are preserved.
