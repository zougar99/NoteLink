# Testing

```sh
flutter test
flutter analyze
```

## Coverage areas

- **CRUD**: insert/read/update/delete, auto-save semantics, soft delete, purge,
  ordering, duplicate-id upsert (no duplicates).
- **Sync**: conflict resolution last-writer-wins, strictly-newer-only, equal
  idempotent, stale delete rejected, tombstone no-resurrection, pending queue,
  markSynced/markSyncFailed, offline pending then reconnect, transactions.
- **Disconnect/reconnect**: client disconnect resets; reconnect; REST fallback;
  stale ops rejected.
- **Conflicts**: order-independent last-writer-wins; newer wins regardless of order.
- **Auth**: pairing token generate/parse; `noteink://pair?token=...`; `isAuthorized`;
  invalid token rejected; QR payload validation.
- **Backup/restore**: versioned JSON roundtrip; unknown ids skipped; newer backup
  version rejected; stable re-export.
- **Scenarios A–E** (`test/scenarios_test.dart`):
  - A create + sync
  - B edit + propagation
  - C offline pending + reconnect flush + no data loss
  - C2 offline-newer not overwritten
  - D concurrent conflict + order independence
  - E delete tombstone + no resurrection + stale delete rejected
  - E2 newer-after-delete + stale delete rejected

Widget test: `NoteLinkApp` renders + create note flow.
