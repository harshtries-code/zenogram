import 'package:flutter/foundation.dart';
import 'package:zenogram/core/telegram/telegram_embedded_credentials.dart';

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
    final parsedApiId = int.tryParse(apiIdRaw);
    final normalizedApiHash = apiHash.trim();

    return TelegramAppConfig(
      apiId: parsedApiId ?? TelegramEmbeddedCredentials.apiId,
      apiHash: normalizedApiHash.isEmpty
          ? TelegramEmbeddedCredentials.apiHash
          : normalizedApiHash,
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
