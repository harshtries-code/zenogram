import 'package:flutter/foundation.dart';

@immutable
class TelegramAccountSlot {
  const TelegramAccountSlot({
    required this.slotId,
    required this.databaseDirectoryName,
    this.accountId,
    this.displayName,
    this.isPremium = false,
  });

  final String slotId;
  final String databaseDirectoryName;
  final int? accountId;
  final String? displayName;
  final bool isPremium;

  bool get isAuthorized => accountId != null;

  TelegramAccountSlot copyWith({
    String? slotId,
    String? databaseDirectoryName,
    int? accountId,
    bool clearAccountId = false,
    String? displayName,
    bool clearDisplayName = false,
    bool? isPremium,
  }) {
    return TelegramAccountSlot(
      slotId: slotId ?? this.slotId,
      databaseDirectoryName:
          databaseDirectoryName ?? this.databaseDirectoryName,
      accountId: clearAccountId ? null : accountId ?? this.accountId,
      displayName:
          clearDisplayName ? null : displayName ?? this.displayName,
      isPremium: isPremium ?? this.isPremium,
    );
  }
}
