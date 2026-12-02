# Backup & restore

`BackupService` produces a versioned local JSON document (no cloud).

## Format

```json
{
  "format": "note_link_backup",
  "version": 1,
  "exported_at": "ISO-8601",
  "device_id": "...",
  "notes": [ { "id", "title", "content", "created_at", "updated_at", "device_id", "sync_status", "deleted_at" } ]
}
```

`version` = `AppConstants.backupFormatVersion` (1). Importing a backup with a
newer `version` throws `FormatException`. Notes without ids are skipped. Restore
saves notes; duplicate ids upsert. 

## UI

Settings -> Backup -> **Export backup** writes `note_link_backup.json` in the app
support directory; **Restore backup** reads it back. 
