import '../entities/paired_device.dart';

/// Pairing state between this device and its local peers.
abstract class SyncRepository {
  Future<PairedDevice?> getPairedDevice(String deviceId);

  Future<void> savePairedDevice(PairedDevice device);

  Future<void> removePairedDevice(String deviceId);

  Future<List<PairedDevice>> listPairedDevices();
}
