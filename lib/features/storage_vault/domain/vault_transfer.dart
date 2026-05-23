import 'package:flutter/foundation.dart';

enum VaultTransferKind {
  upload,
  download,
}

enum VaultTransferStatus {
  preparing,
  running,
  completed,
  failed,
}

@immutable
class VaultTransfer {
  const VaultTransfer({
    required this.id,
    required this.kind,
    required this.label,
    required this.status,
    required this.totalBytes,
    required this.completedBytes,
    this.detail,
    this.errorMessage,
  });

  final String id;
  final VaultTransferKind kind;
  final String label;
  final VaultTransferStatus status;
  final int totalBytes;
  final int completedBytes;
  final String? detail;
  final String? errorMessage;

  double get progress {
    if (totalBytes <= 0) {
      return status == VaultTransferStatus.completed ? 1 : 0;
    }
    final value = completedBytes / totalBytes;
    if (value < 0) {
      return 0;
    }
    if (value > 1) {
      return 1;
    }
    return value;
  }

  VaultTransfer copyWith({
    String? id,
    VaultTransferKind? kind,
    String? label,
    VaultTransferStatus? status,
    int? totalBytes,
    int? completedBytes,
    String? detail,
    bool clearDetail = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return VaultTransfer(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      label: label ?? this.label,
      status: status ?? this.status,
      totalBytes: totalBytes ?? this.totalBytes,
      completedBytes: completedBytes ?? this.completedBytes,
      detail: clearDetail ? null : detail ?? this.detail,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
