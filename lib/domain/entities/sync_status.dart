/// Logical state of a note through its local lifecycle and synchronization.
enum SyncStatus {
  pending('pending'),
  synced('synced'),
  failed('failed');

  const SyncStatus(this.label);

  final String label;

  static SyncStatus fromValue(int value) {
    switch (value) {
      case 0:
        return SyncStatus.pending;
      case 2:
        return SyncStatus.failed;
      case _:
        return SyncStatus.synced;
    }
  }

  int get value => index;
}

extension SyncStatusX on SyncStatus {
  bool get isPending => this == SyncStatus.pending;
  bool get isSynced => this == SyncStatus.synced;
  bool get isFailed => this == SyncStatus.failed;
}
