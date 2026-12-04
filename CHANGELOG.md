# Changelog

## Unreleased — Stage 3k (import & export)

### Added
- **Export a note** from the editor menu as **Markdown** or **plain text** (native
  save dialog, sanitised file name).
- **Export all notes** (Settings → Data) into one Markdown bundle separated by
  rules.
- **Import notes** (Settings → Data) from `.md` / `.markdown` / `.txt` files:
  a leading heading becomes the title, otherwise the filename is used.
- `test/note_io_test.dart`: Markdown/plain generation, file parsing (heading and
  fallback), bundle separator, safe filenames.

### Verified
- `dart analyze` clean · `flutter test` → **108/108** · Windows release + APK
  built; release exe launches.

## Unreleased — Stage 3j (global search)

### Added
- **Search everywhere**: typing in the top bar now opens a Search section with
  grouped results across note titles/bodies, image/audio/file names, tags and
  categories (counts included). Clearing the query returns to the previous
  section.
- Phone layout got a search icon that opens a dedicated search page with its own
  field.
- `test/search_test.dart`: note matching (case-insensitive, deleted excluded) and
  media filename matching.

### Verified
- `dart analyze` clean · `flutter test` → **102/102** · Windows release + APK
  built; release exe launches.

## Unreleased — Stage 6i (template sync)

### Added
- **`/api/templates`** (GET/POST, token-protected, 2 MB body cap): the host lists
  its custom templates and accepts the client's.
- Client pulls/merges host templates and pushes the ones the host lacks; merge is
  by **id then case-insensitive name**, so independently created duplicates are
  avoided and re-merging is idempotent.
- Template sync runs after connecting (best effort, never blocks note/media sync).
- `test/template_sync_test.dart`: both directions over a real socket + idempotent
  merge.

### Verified
- `dart analyze` clean · `flutter test` → **100/100** · Windows release + APK
  built; release exe launches.

## Unreleased — Stage 6h (linked notes in sync)

### Added
- Sync operations carry `linked_note_ids`; the host replaces the note's outgoing
  links (`NoteLinksDao.replaceLinks`), the client applies them on inbound ops and
  outbound ops include the current links.
- Orphan-safe: links are stored by id and only shown when the target note exists.
- `test/sync_metadata_test.dart` proves a linked pair arrives over a real socket.

### Verified
- `dart analyze` clean · `flutter test` → **99/99** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 3i (quick capture)

### Added
- **Quick capture dialog** (`Ctrl+Shift+N`, ⚡ in the top bar, ⚡ in the mobile app
  bar): type a thought, `Save` to stay where you are or `Save & open` for the full
  editor; the first line becomes the title.
- `Ctrl+N` still opens the full editor; the shortcut list in Settings documents
  both.
- `test/quick_capture_test.dart`: title derivation and dialog → save flow.

### Verified
- `dart analyze` clean · `flutter test` → **98/98** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 6g (tags in sync)

### Added
- Sync operations now carry **tag names**; the receiving side creates missing tags
  (case-insensitive match) and links them to the note, so Android-created tags
  appear on Windows and vice versa.
- Host applies tags via `onTagsReceived`; client applies them on inbound ops;
  outbound ops (auto-propagation and "Push pending") include the note's tags.
- `test/sync_metadata_test.dart` now also proves names travel and are created on
  the host; `note_meta_test.dart` covers name-based application (dedupe by name).

### Fixed
- `setTagNamesForNote` no longer mutates a fixed-length list
  (`Unsupported operation: Cannot add to a fixed-length list`).
- `SyncController._propagate` guards against being called after disposal.

### Verified
- `dart analyze` clean · `flutter test` → **96/96** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 6f (full note metadata in sync)

### Added
- `SyncOp` now carries **pin, favorite, archive, color, category and reminder**
  (plus the reminder-notified flag), so organization changes propagate between
  Windows and Android instead of being dropped.
- Server applies the metadata on upsert; REST manifest and WebSocket frames include
  it; the conflict resolver applies it on last-writer-wins.
- `test/sync_metadata_test.dart`: real loopback push + REST pull verifying pin,
  favorite, archive, color, category and the reminder timestamp survive.

### Verified
- `dart analyze` clean · `flutter test` → **94/94** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 3h (note reminders)

### Added
- **Lightweight note reminders** (schema v9): set/change/clear a reminder from the
  editor details panel (date + time picker).
- Dashboard **Reminders** section listing upcoming reminders, soonest first.
- `ReminderService` checks every 30 s while the app runs, shows a local
  notification, records an in-app notification and marks the reminder as shown.
- `test/reminders_test.dart`: persistence, due filtering (past/unnotified) and
  upcoming ordering.

### Verified
- `dart analyze` clean · `flutter test` → **93/93** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 3g (duplicate notes review)

### Added
- **Find duplicate notes**: toolbar action lists groups of notes whose text is
  identical (whitespace/case-insensitive), largest groups first, with open and
  move-to-trash actions per copy. Nothing is deleted automatically.
- `groupDuplicateNotes` pure helper plus `test/duplicates_test.dart`
  (grouping, empty/single exclusion, ordering).

### Verified
- `dart analyze` clean · `flutter test` → **90/90** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 3f (linked notes)

### Added
- **Linked notes** (schema v8, `note_links`): link the open note to any other note
  from the editor ("Link note" chip → searchable picker), tap a chip to jump to
  the related note, × to unlink.
- **Backlinks** ("Referenced by") in the editor details panel.
- Purging or emptying the trash removes links in both directions.
- `test/note_links_test.dart`: both directions, duplicate/self-link rejection,
  unlink, deletion cleanup and repository purge cleanup.

### Verified
- `dart analyze` clean · `flutter test` → **87/87** · Windows release + APK built;
  release exe launches.

## Unreleased — Stage 3e (note templates)

### Added
- **7 built-in templates** (general, meeting, project, idea, shopping list,
  research, journal) plus **custom templates** stored in SQLite (schema v7).
- **New note from template** action in the notes browser toolbar and on the
  dashboard; picking a template creates the note and opens the editor.
- Settings → **Note templates**: list built-ins and custom templates, create a new
  one (name, initial title, Markdown content), delete custom ones.
- `test/templates_test.dart`: built-in completeness, ordering, custom template
  persistence and deletion.

### Verified
- `dart analyze` clean · `flutter test` → **82/82** · Windows release + APK built
  and the release exe launches.

## Unreleased — Stage 5b (Android share sheet)

### Added
- **Receive shared content from other Android apps** via `receive_sharing_intent`:
  - shared **text/URL** becomes a note (first line as title, full text as body),
  - shared **images/audio/files** are imported into the managed media store and
    land in the **Smart Inbox**,
  - a notification is recorded and the app switches to Inbox/Notes.
- Manifest SEND + SEND_MULTIPLE filters for `*/*`; listener starts once in the
  app shell and is inert on Windows.
- `test/share_intent_test.dart` covers title derivation and media-kind mapping.

### Verified
- Release APK builds with the Kotlin plugin (21.0 MB); merged manifest contains
  the SEND/SEND_MULTIPLE filters (`*/*`).
- `dart analyze` clean · `flutter test` → **79/79** · Windows release rebuilt.

## Unreleased — Stage 6e (LAN auto-discovery)

### Added
- **UDP discovery** (no plugin): the Windows host broadcasts its name, port and an
  instance id on UDP **41234** every 3 s; the phone listens and fills the address
  automatically. The pairing token is **never** broadcast.
- **Scan network** button in Connected Devices with a found-hosts list; tap a host
  to fill the address, then paste the token.
- `test/discovery_test.dart`: packet parsing/validation plus a real UDP
  advertise→discover round trip.
- Verified with the running release build: an external UDP listener received
  `NoteLink/1|<instance>|NoteLink-143A|8081`.

### Verified
- `dart analyze` clean · `flutter test` → **77/77** · release Windows + APK built.

## Unreleased — Stage 6d (chunked, resumable uploads)

### Added
- **Chunked upload sessions** on the host: `POST /api/media/session` (start or
  resume by content hash), `PATCH /api/media/session/<id>?offset=N` (append a
  chunk, 409 on a gap), `POST …/finish` (import), `DELETE` (abort). All
  authenticated, capped at 512 MB.
- The client uploads in 256 KB chunks with live progress and **resumes from the
  stored offset** after an interruption instead of restarting.
- Finished uploads are imported from a temporary file, so the host no longer
  buffers whole media files in memory (legacy single-shot POST kept for small
  files).
- New `test/chunked_upload_test.dart`: 600 KB multi-chunk upload with monotonic
  progress, and an interrupted upload resumed from a 128 KB server offset.

### Verified
- `dart analyze` clean · `flutter test` → **75/75** · Windows release + APK built;
  release exe launches and listens on the sync port.

## Unreleased — Stage 7/8 (security hardening + release packaging)

### Added
- **Brute-force lockout**: 40 failed authentications in a minute → `429` with
  `Retry-After`; successful auth resets the counter.
- **Constant-time token comparison** in the host authorization callback.
- **Token regeneration** in Connected Devices (restarts the host, drops clients).
- **Payload limits**: WS frames ≤ 256 K chars, note ids ≤ 64, titles ≤ 500,
  content ≤ 2 M chars, media uploads ≤ 512 MB (`413`), malformed JSON rejected.
- `docs/SECURITY.md` (threat model + what is *not* protected) and
  `docs/RELEASE.md` (artifacts, install, known limitations).
- **Portable Windows release zip** (`dist/NoteLink-windows-1.0.0.zip`) and a
  refreshed release APK.
- New `test/security_test.dart`: 401 → 429 lockout and 413 oversized upload.

### Verified
- `dart analyze` clean · `flutter test` → **73/73** · Windows release + APK built;
  the release `NoteLink.exe` launches and listens on the sync port.

## Unreleased — Stage 6c (Transfer Centre + resumable downloads)

### Added
- **Transfer Centre** section: live list of media uploads/downloads with direction,
  progress bar, transferred size, active/completed/failed state, error reason,
  **Retry failed** and **Clear finished**; active transfers counted in the sidebar.
- **Resumable downloads**: the host now supports HTTP `Range` (206 +
  `Content-Range`, 416 handling) and the client keeps a `<sha>.part` file, so an
  interrupted download continues from where it stopped instead of restarting.
- Upload/download report progress through streamed chunks (throttled to ~32 KB).

### Verified
- `test/media_transfer_test.dart` now also checks a real `Range` request (206 with
  `bytes 5-9/10`) and that a partially downloaded file resumes to the full bytes.
- `dart analyze` clean · `flutter test` → **71/71** · Windows + Android builds.

## Unreleased — Stage 5a (Android mobile-first shell)

### Added
- **Mobile shell below 820 px**: bottom `NavigationBar` (Home, Notes, Inbox, Images,
  More), navigation drawer with every section and device status, floating
  "New note" button, compact app bar with the notifications badge.
- **Compact editor header** below 640 px: back, title, save status and a menu with
  Preview / Pin / Favorite / History / Save version / Copy / Archive / Delete
  (no more overflowing icon row).
- **Responsive settings rows**: on narrow screens the control moves below the
  label instead of squeezing the text.
- New widget test `test/mobile_shell_test.dart` at 400×820: bottom navigation
  switching, drawer contents, FAB → editor → back, with no overflow.

### Verified
- `dart analyze` clean · `flutter test` → **71/71** · Windows + Android builds.

## Unreleased — Stage 3d (notification centre + editor attachments)

### Added
- **Notification centre screen**: unread badge on the top-bar bell, list with
  type icons, unread highlighting, tap-to-read, remove one, mark all read, clear
  all, relative timestamps. Sidebar shows the unread count.
- **Attachment chips inside the editor**: the note now lists its images, audio and
  files as chips (tap = open with the system app, × = move back to the Smart
  Inbox) plus an **Attach** action that either files an existing inbox item or
  imports a file directly into the note.
- Media received through sync raises a notification that now has a real screen.

## Unreleased — Stage 6b (media transfer + port conflict handling)

### Added
- **Media transfer over the LAN** (authenticated):
  - `GET /api/media` manifest, `GET /api/media/<id>` streamed file download,
    `POST /api/media` streamed upload — all token-protected.
  - Client sync is content-hash based: only files missing on the other side move,
    identical bytes are never duplicated or re-sent.
  - Pulled media keeps its kind, duration and note link (when that note exists
    locally); uploaded media lands in the host library and raises a notification.
  - **Sync media** action in Connected Devices; media sync also runs automatically
    after connecting.
- **Port conflict handling**: the host tries 8080, 8081, 8082, 8083, 8090 and
  reports the port it actually opened (this machine already had a Python process
  on 8080). Client accepts `IP` or `IP:port`.
- New test `test/media_transfer_test.dart`: real upload/download over loopback,
  manifest correctness and 401 for a wrong token.

### Verified
- `dart analyze` clean · `flutter test` → **70/70** · Windows build + APK build.
- Real app check: with 8080 occupied, NoteLink listens on **8081** and returns
  **401** for `/api/media` and `/api/notes` without a token.

## Unreleased — Stage 6 (Windows ↔ Android local sync, first working version)

### Added
- Sync wiring that runs: Windows host auto-starts, pairing by IP + token, pull /
  push notes, automatic propagation of local edits, last-writer-wins conflicts.
- Connected Devices screen, persistent device identity, in-app notifications
  storage (schema v6), responsive sidebar for phones.


## Unreleased — Stage 3 audio (Audio Studio)

- Record/pause/resume/stop with live dBFS waveform, playback with seek and speed,
  attach/rename/remove, media-store import with duration.

## Unreleased — Stage 3 media (images, files, Smart Inbox)

- Content-addressed media store, attachments table (schema v5), image gallery
  with viewer, file library, Smart Inbox, storage overview.

## Unreleased — Stage 3 organization (tags, categories, history, activity)

- Categories/tags with counts, note revisions with restore, activity timeline,
  schema v4.

## Unreleased — Stage 2 (Windows UI/UX rebuild)

- Design system, desktop shell, dashboard, notes browser, editor, settings,
  schema v3.

## 1.0.0 — initial

- Text notes, Drift persistence, local Wi-Fi sync library, pairing, backup,
  notifications scaffolding, Android + Windows scaffolds.

