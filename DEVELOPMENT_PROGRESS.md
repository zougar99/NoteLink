# DEVELOPMENT_PROGRESS.md

Honest status tracker. Nothing is marked done unless it was implemented AND verified.
Latest update: **note import/export (Markdown + text) so content is never locked in.**

## Verified in this environment (2026-12-03)

- Flutter **3.50.1** stable (`C:\src\flutter`), Dart **3.14.0**.
- `dart analyze` → **No issues found**.
- `flutter test` → **108/108 passed** (notes, sync, media + resume, chunked upload
  resume, LAN discovery, metadata + tag + link + template sync, security
  401/429/413, share-intent mapping, templates, linked notes, duplicate review,
  reminders, quick capture, global search, import/export, activity, desktop +
  mobile shells).
- `flutter build windows --release` → release exe launches and listens on the sync
  port; packaged as `dist\NoteLink-windows-1.0.0.zip`.
- `flutter build apk --release --target-platform android-arm64` → **20.9 MB APK**
  at `dist\NoteLink-android.apk`.

## Implemented and verified

### Stage 3k — import & export (this pass)
- Editor → export as Markdown or plain text through the native save dialog.
- Settings → Data → export all active notes as one Markdown bundle; import notes
  from `.md`/`.txt` files (heading or filename as title).
- `test/note_io_test.dart` covers the pure conversion/parsing logic.

### Stage 3j — global search (previous pass)
- Top-bar search opens a grouped Search section: notes (title/body), image/audio/
  file names, tag and category names with counts. Clearing restores the previous
  section. Phone search page with its own field.
- `test/search_test.dart` covers the matching helpers.

### Stage 6i — template sync (previous pass)
- `/api/templates` GET/POST (authenticated, body cap); client pulls/merges and
  pushes missing templates; merge by id then case-insensitive name, idempotent.
- Runs after connecting, best effort; `test/template_sync_test.dart` covers both
  directions over a real socket.

### Stage 6h — links in sync (previous pass)
- Ops carry `linked_note_ids`; host replaces outgoing links, client applies them
  inbound, outbound ops include the current links. Targets appear once the linked
  note exists (join-based, orphan-safe).
- Real-socket test in `sync_metadata_test.dart`.

### Stage 3i — quick capture (previous pass)
- Dialog to capture a note from anywhere (`Ctrl+Shift+N`, ⚡ in desktop/mobile app
  bars): Save (stay) or Save & open; first line becomes the title.
- `test/quick_capture_test.dart` covers the title helper and the save flow.

### Stage 6g — tags in sync (previous pass)
- `SyncOp` carries tag names; the host creates missing tags (case-insensitive) and
  links them; the client applies inbound tags; outbound ops include the note's
  tags.
- Fixed `setTagNamesForNote` (fixed-length list) and a post-dispose guard in the
  propagation path.
- Tests: real-socket tag creation on the host + DAO name-based application.

### Stage 6f — metadata sync (previous pass)
- `SyncOp` carries pin/favorite/archive/color/category/reminder (+notified); the
  server applies it on upsert, REST manifest and WS frames include it, and the
  conflict resolver applies it under last-writer-wins.
- `test/sync_metadata_test.dart` proves the round trip over a real socket.

### Stage 3h — reminders (previous pass)
- Reminder date/time per note (editor details panel), shown on the dashboard
  sorted by time, with change/clear actions.
- 30-second checker while the app runs: local notification + in-app notification,
  then marked shown. Schema v9 with migration.
- `test/reminders_test.dart` covers persistence, due filtering and ordering.

### Stage 3g — duplicate review (previous pass)
- Notes toolbar → **Find duplicate notes**: groups of identical text (case and
  whitespace insensitive), sorted by group size, with open / move-to-trash per
  copy. Never deletes automatically.
- `groupDuplicateNotes` helper + `test/duplicates_test.dart`.

### Stage 3f — linked notes (previous pass)
- Editor shows linked-note chips with a searchable picker; tap to navigate, × to
  unlink. Details panel lists backlinks ("Referenced by").
- Schema v8 (`note_links`), composite key, links removed when a note is purged or
  the trash is emptied.
- `test/note_links_test.dart` covers both directions, duplicates/self-links,
  unlink and cleanup.

### Stage 3e — note templates (previous pass)
- 7 built-in templates + custom templates in SQLite (schema v7, migration).
- "New note from template" in the notes toolbar and dashboard; creates the note
  and opens the editor.
- Settings → Note templates: browse, create (name/title/Markdown), delete custom.
- `test/templates_test.dart` covers built-ins, ordering and DAO persistence.

### Stage 5b — Android share sheet (previous pass)
- Shared text/URL → a new note (first line becomes the title).
- Shared images/audio/files → imported into the media store and placed in the
  Smart Inbox; a notification is recorded and the app switches there.
- Manifest has SEND + SEND_MULTIPLE `*/*` filters; the listener is Android-only.
- `test/share_intent_test.dart` covers title truncation and media-kind mapping.
- Merged release manifest verified to contain the share filters.

### Stage 6e — LAN discovery (previous pass)
- Windows host broadcasts `NoteLink/1|<instance>|<name>|<port>` on UDP 41234 every
  3 s (token never leaves the host); Android listens and lists found hosts.
- **Scan network** in Connected Devices; tapping a result fills `IP:port`.
- `test/discovery_test.dart` (parse + real UDP round trip) and an external UDP
  listener confirmed the release build advertises `NoteLink-143A|8081`.

### Stage 6d — chunked uploads (previous pass)
- Host upload sessions: start/resume by content hash, append chunks (409 on a
  gap), finish (import from temp file), abort. Authenticated, capped at 512 MB.
- Client uploads in 256 KB chunks with live progress and resumes from the stored
  offset after an interruption.
- Finished uploads are imported straight from the temp file, so the host no
  longer buffers whole media files in memory.
- `test/chunked_upload_test.dart`: 600 KB multi-chunk upload with monotonic
  progress, and a 400 KB upload resumed from a server-side 128 KB offset.

### Stage 7/8 — security + packaging (previous pass)
- 40 failed authentications/minute → `429` with `Retry-After`; success resets.
- Constant-time token comparison; token regeneration from Connected Devices drops
  all clients.
- Limits: WS frames ≤ 256 K chars, note id ≤ 64, title ≤ 500, content ≤ 2 M,
  uploads ≤ 512 MB (`413`), malformed payloads rejected.
- Portable Windows release zip + refreshed release APK.
- `docs/SECURITY.md` (threat model, explicitly listing what is NOT protected) and
  `docs/RELEASE.md` (artifacts, install, known limitations).
- `test/security_test.dart`: 401 → 429 lockout, 413 oversized upload.

### Stage 6c — Transfer Centre + resume (previous pass)
- Transfer Centre section: direction, progress bar, transferred size,
  active/completed/failed, error reason, **Retry failed**, **Clear finished**;
  active transfers counted in the sidebar.
- Host supports HTTP `Range` (206 + `Content-Range`, 416 for invalid ranges).
- Client resumes downloads from a `<sha>.part` file; uploads stream with progress.
- `media_transfer_test.dart` verifies a real 206 range request and a resumed
  partial download.

### Stage 5a — mobile-first shell (previous pass)
- Below 820 px the app switches to a phone layout: bottom navigation
  (Home / Notes / Inbox / Images / More), navigation drawer with all sections,
  floating "New note", compact app bar with the notifications badge.
- Editor header becomes compact below 640 px (actions move into the menu), so it
  no longer overflows on a phone.
- Settings rows stack their control below the label on narrow screens.
- `test/mobile_shell_test.dart` exercises the 400×820 layout: tab switching,
  drawer contents, FAB → editor → back, with zero render overflows.

### Stage 3d — notifications + editor attachments (previous pass)
- Notification centre screen: unread badge on the bell, type icons, unread
  highlight, tap to read, remove, mark all read, clear all, unread count in the
  sidebar.
- Editor attachment chips: shows the note's media; tap opens it, × moves it back
  to the Smart Inbox; Attach files an inbox item or imports a file straight into
  the note.

### Stage 6b — media transfer (previous pass)
- Host endpoints: `GET /api/media` (manifest), `GET /api/media/<id>` (streamed
  file), `POST /api/media` (streamed upload), all bearer/query token protected.
- Content-hash based client sync: only missing files transfer, no duplicates.
  Pulled media keeps kind/duration/note link; uploads land in the host library.
- **Sync media** action; media sync also runs automatically after connecting.
- Port fallback 8080→8081→8082→8083→8090 with the chosen port shown; client
  accepts `IP` or `IP:port`.
- `test/media_transfer_test.dart` proves upload, download, manifest and 401.



### Stage 3 — media (previous pass)
- Content-addressed media store with streaming SHA-256 and dedupe; bytes live in
  the app support folder under `media/`, never in SQLite.
- **Images**: native multi-file import, square thumbnail grid, zoomable viewer,
  favorite, rename, remove (with undo), attach to note, open in system viewer.
- **Files**: import anything, type icons, name/size/date, attach, rename,
  favorite, remove, open with the system application.
- **Smart Inbox**: unfiled media list with attach/rename/favorite/remove.
- Storage overview in Settings and image/file tiles on the dashboard.
- Schema v5 (`attachments`) with a 4→5 migration; activity records media imports
  and deletions.


### Stage 3 — organization (previous pass)
- Categories & tags with live counts, editor assignment, inline tag creation.
- Note revisions with automatic snapshots, dedupe/throttle, history dialog and
  restore, manual "Save version".
- Activity timeline with filters and clear history. Schema v4.

### Stage 2 — Windows UI/UX
- Design system (`lib/design/`), desktop shell with sidebar/top bar/shortcuts,
  dashboard, notes browser (grid + list, scopes, menus, trash), editor with
  Markdown toolbar/preview, rebuilt settings. Schema v3.

### Core (pre-existing, preserved)
- Drift/SQLite notes with migrations and transactions; autosave; soft delete.
- Local sync library (server/client/engine, conflict resolver, mDNS, pairing,
  rate limiter) with its 52-test coverage.

## NOT implemented / NOT verified (honest; not faked)

### Media still missing / not exercised
- **Audio recording and playback were not exercised end-to-end**: the screen and
  plugin registration were verified, but no automated test can press Record and
  use a real microphone headlessly. Manual check on Windows is still required.
- No audio trimming, no waveform stored with the file, no background recording.
- Thumbnails are generated at display time (`cacheWidth`); no cached thumbnail
  files, no EXIF metadata, no PDF/text previews.
- Native picker flow was not driven by an automated test; imports are tested at
  repository level.

### Flow / platform
- **Notification centre screen** is built; desktop-native toast notifications on
  Windows are still the in-app list only.
- Transfer Centre exists for media; there is no persisted transfer history across
  app restarts (the list is in memory).
- **Transfers resume**: downloads continue from a `.part` file (HTTP Range) and
  uploads continue from the server-side chunk offset. The host imports finished
  uploads from a temp file instead of buffering them in memory.
- **Templates sync by merge on connect** (id, then case-insensitive name); edits to
  an existing template are only exchanged when the ids match, so renaming on one
  device can leave the other untouched. A linked note only shows once the target
  note is present on that device.
- **Reminders fire only while NoteLink is running** (no background scheduler). The
  reminder time itself syncs; the Windows toast was not visually verified (the
  in-app entry is).
- **No QR pairing**: discovery is UDP broadcast; the pairing token is typed once.
- **No TLS**: token and content travel in plain text on the LAN; the token lives in
  the app preferences file (OS user ACL), not a hardware keystore. One shared
  token for all devices; revoke by regenerating it. See `docs/SECURITY.md`.
- **Media sync is client-driven**: the Windows host serves files; a Windows →
  Android push happens when the phone connects or presses "Sync media".
  Android-created media reaches Windows the same way.
- **Two-device test was not performed** (no Android device here); the protocol is
  proven with real sockets on loopback.
- Quick note floating window, Quick Drop, tray, drag & drop: not built.
- Android now has a phone layout and the **share sheet**; a mobile-first redesign
  of every screen, the document scanner and a background sync service are still
  open (Stage 5).
- APK is release-built but **debug-signed**; Play Store signing not set up.

### Known issues / technical debt
- `build_windows` on machines without Developer Mode needs the `.plugin_symlinks`
  junctions (documented below); the build prints a symlink warning otherwise.
- Activity/revision hooks also run for sync-applied remote notes (revisit later).
- `services/update_service.dart` remains an unused placeholder.
- `docs/ARCHITECTURE.md` still describes the pre-Stage-2 layout.
- Repo working tree contains the `build/` folder.

## Build note (Windows, this machine)

Symlink creation is unavailable (no Developer Mode/admin), so Flutter would
silently build without plugins. Use the repair script after `pub get` and build
with serialized compile:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/repair_windows_plugins.ps1
$env:CMAKE_BUILD_PARALLEL_LEVEL = '1'
$env:CXXFLAGS = '/FS'
flutter build windows --debug --no-pub
```

Environment problems that were fixed and are documented in `docs/BUILD.md`:

- `%APPDATA%\NuGet\NuGet.Config` had been overwritten with plain text (a backup
  was kept) → NuGet restores failed for `audioplayers_windows` /
  `record_windows`; the file was restored to valid XML.
- MSVC `C1041` (shared PDB) while compiling `record_windows` → fixed with
  `CMAKE_BUILD_PARALLEL_LEVEL=1` + `CXXFLAGS=/FS`.

## Test inventory
70 tests: notes DAO CRUD/pending queue, backup roundtrip, pairing payloads, rate
limiter, conflict resolver, server `applyOp` + auth, sync scenarios A–E2, tag/
category/revision/activity integration, media store & attachments lifecycle,
real-socket note sync, real-socket media upload/download, and a widget test
covering shell → editor → autosave → notes browser.

## Next stage
**Remaining release work**: camera document scanner (Android), background sync,
system tray, and a real two-device validation pass. The shared data model is now
covered; the next gaps are platform/UX features.
