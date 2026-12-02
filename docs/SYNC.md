# Sync protocol

Local Wi-Fi only. No cloud. No internet required. Authenticated.

## Transports

- **WebSocket** (real-time): `ws://<host>:8080/ws?token=<pairingToken>`
- **REST fallback**: `POST /api/notes`, `GET /api/notes`, `Authorization: Bearer <token>`

Windows host binds `0.0.0.0:8080` (`AppConstants.syncPort`, `syncBindAddress`).
Auto-reconnect; pending queue; REST fallback when WebSocket cannot be established.

## SyncOp

```json
{
  "id": "uuid",
  "type": "upsert | remove",
  "title": "...",
  "content": "...",
  "created_at": 1234567890123,
  "updated_at": 1234567890123,
  "device_id": "uuid"
}
```

## Conflict resolution

Last-writer-wins on `updatedAt`; only strictly newer overwrites; equal timestamps
idempotent; stale older never overwrites newer; stale delete never overwrites newer
edit; tombstone carries delete timestamp; no resurrection; duplicate ops safe.
Host applies conflict-resolved op then rebroadcasts to other clients. Clients push
pending (`syncStatus != synced` or deleted) and requeue on failure; offline writes
are never lost; duplicate prevention via UUID id + `insertOnConflictUpdate`.

## Pending queue

`getPendingNotes()` returns notes with `syncStatus` pending or failed. On success
`markSynced`; on failure `markSyncFailed` (stays queued). On reconnect, flush.

## Discovery

mDNS / Bonjour `_notelink._tcp.local`; manual IP fallback. See PAIRING.md.
