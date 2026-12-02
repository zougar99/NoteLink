# Architecture

NoteLink is a single Flutter codebase targeting Android + Windows.

## Layers

- **core**: constants (ports, mDNS type, QR scheme, backup version, sync statuses),
  device identity (UUID v4), logger, version.
- **domain**: entities (`Note`, `SyncOp`, `SyncStatus`, `PairedDevice`, `PairingPayload`)
  and repository interfaces (`NoteRepository`, `SettingsRepository`, `SyncRepository`).
- **data**: Drift `AppDatabase` + `NotesDao`, `AppRepositoryImpl`, local sync
  (`LocalSyncServer`, `LocalSyncClient`, `LocalSyncEngine`, `SyncConflictResolver`,
  `MdnsDiscovery`).
- **features**: notes list, editor, search, settings, sync/pairing, QR.
- **providers**: Riverpod wiring; `appDatabaseProvider` + `sharedPreferencesProvider`
  overridden in app bootstrap.
- **services**: `LocalNotificationService`, `BackupService`, `UpdateService`.
- **theme**: `NoteLinkTheme.light/dark`, `AppTheme`, `NoteLinkColors`.

## Persistence

Drift + SQLite. Table `notes`: `id` (UUID PK), `title`, `content`, `created_at`,
`updated_at`, `device_id`, `sync_status` (0 pending / 1 synced / 2 failed),
`deleted_at` (soft-delete tombstone). `schemaVersion = 2`; migration `1 -> 2` adds
sync columns; DateTime stored as ISO-8601 text to preserve millisecond precision
for conflict resolution; transactions; generated code via `drift_dev` + `build_runner`.

## Bootstrap

`main()` initializes Flutter, SharedPreferences, `AppDatabase`, notifications, and
`ProviderScope` overriding `appDatabaseProvider` + `sharedPreferencesProvider`.
