import 'package:flutter/foundation.dart';

/// Two-step verification state for the active account.
@immutable
class PasswordStateInfo {
  const PasswordStateInfo({
    required this.hasPassword,
    required this.hint,
    required this.hasRecoveryEmailAddress,
    this.pendingRecoveryEmailPattern,
    this.pendingRecoveryCodeLength = 0,
  });

  final bool hasPassword;
  final String hint;
  final bool hasRecoveryEmailAddress;

  /// Masked address (such as `a***@gmail.com`) while a confirmation
  /// code is outstanding, otherwise null.
  final String? pendingRecoveryEmailPattern;

  /// Expected confirmation code length while a code is outstanding.
  final int pendingRecoveryCodeLength;

  bool get hasPendingRecoveryCode => pendingRecoveryEmailPattern != null;
}

/// Parses a TDLib `passwordState` object.
PasswordStateInfo? parsePasswordState(Map<String, dynamic>? response) {
  if (response == null || response['@type'] == 'error') {
    return null;
  }
  final codeInfo =
      response['recovery_email_address_code_info'] as Map<String, dynamic>?;
  final pattern = (codeInfo?['email_address_pattern'] as String?)?.trim();
  return PasswordStateInfo(
    hasPassword: response['has_password'] as bool? ?? false,
    hint: (response['password_hint'] as String?)?.trim() ?? '',
    hasRecoveryEmailAddress:
        response['has_recovery_email_address'] as bool? ?? false,
    pendingRecoveryEmailPattern: pattern == null || pattern.isEmpty
        ? null
        : pattern,
    pendingRecoveryCodeLength: codeInfo?['length'] as int? ?? 0,
  );
}
