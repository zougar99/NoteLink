import 'package:flutter/foundation.dart';

/// Direction of a media transfer.
enum TransferDirection { upload, download }

/// Lifecycle of a transfer.
enum TransferStatus { active, completed, failed }

/// One media transfer shown in the Transfer Centre.
@immutable
class TransferEntry {
  const TransferEntry({
    required this.id,
    required this.fileName,
    required this.direction,
    required this.totalBytes,
    required this.startedAt,
    this.transferredBytes = 0,
    this.status = TransferStatus.active,
    this.error,
  });

  final String id;
  final String fileName;
  final TransferDirection direction;
  final int totalBytes;
  final int transferredBytes;
  final TransferStatus status;
  final String? error;
  final DateTime startedAt;

  double get progress {
    if (totalBytes <= 0) {
      return 0.0;
    }
    return (transferredBytes / totalBytes).clamp(0.0, 1.0);
  }

  String get sizeLabel {
    if (totalBytes <= 0) {
      return '—';
    }
    final int mb = (totalBytes / (1024 * 1024)).round();
    if (mb >= 1) {
      return '$mb MB';
    }
    return '${(totalBytes / 1024).round()} KB';
  }

  TransferEntry copyWith({
    int? transferredBytes,
    int? totalBytes,
    TransferStatus? status,
    String? error,
    bool clearError = false,
  }) {
    return TransferEntry(
      id: id,
      fileName: fileName,
      direction: direction,
      totalBytes: totalBytes ?? this.totalBytes,
      transferredBytes: transferredBytes ?? this.transferredBytes,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      startedAt: startedAt,
    );
  }
}
