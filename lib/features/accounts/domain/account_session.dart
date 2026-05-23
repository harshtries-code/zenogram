import 'package:flutter/foundation.dart';

@immutable
class AccountSession {
  const AccountSession({
    required this.accountId,
    required this.displayName,
    required this.isPremium,
    required this.isSelected,
  });

  final int accountId;
  final String displayName;
  final bool isPremium;
  final bool isSelected;

  AccountSession copyWith({
    int? accountId,
    String? displayName,
    bool? isPremium,
    bool? isSelected,
  }) {
    return AccountSession(
      accountId: accountId ?? this.accountId,
      displayName: displayName ?? this.displayName,
      isPremium: isPremium ?? this.isPremium,
      isSelected: isSelected ?? this.isSelected,
    );
  }
}
