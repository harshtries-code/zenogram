import 'package:flutter/foundation.dart';

/// Telegram API credentials come only from `--dart-define` build flags.
///
/// There is intentionally no fallback key in source: a build without
/// credentials fails closed into the "not ready" screen instead of
/// shipping someone else's API identity.
@immutable
class TelegramAppConfig {
  const TelegramAppConfig({
    required this.apiId,
    required this.apiHash,
    required this.useTestDc,
  });

  factory TelegramAppConfig.fromEnvironment() {
    final apiIdRaw = const String.fromEnvironment('TELEGRAM_API_ID');
    final apiHash = const String.fromEnvironment('TELEGRAM_API_HASH');
    final useTestDc =
        const String.fromEnvironment('TELEGRAM_USE_TEST_DC') == 'true';

    return TelegramAppConfig(
      apiId: int.tryParse(apiIdRaw),
      apiHash: apiHash.trim(),
      useTestDc: useTestDc,
    );
  }

  final int? apiId;
  final String apiHash;
  final bool useTestDc;

  bool get isConfigured => validationIssue == null;

  String? get validationIssue {
    if (apiId == null || apiId! <= 0) {
      return 'Missing TELEGRAM_API_ID dart-define.';
    }

    if (apiHash.isEmpty) {
      return 'Missing TELEGRAM_API_HASH dart-define.';
    }

    return null;
  }
}
