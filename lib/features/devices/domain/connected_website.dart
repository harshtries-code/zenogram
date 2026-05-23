import 'package:flutter/foundation.dart';

@immutable
class ConnectedWebsite {
  const ConnectedWebsite({
    required this.websiteId,
    required this.domainName,
    required this.botUserId,
    required this.browser,
    required this.platform,
    required this.loginDate,
    required this.lastActiveDate,
    required this.ipAddress,
    required this.location,
  });

  final int websiteId;
  final String domainName;
  final int botUserId;
  final String browser;
  final String platform;
  final int loginDate;
  final int lastActiveDate;
  final String ipAddress;
  final String location;

  String get displayTitle =>
      domainName.trim().isEmpty ? 'Website' : domainName.trim();

  String get displaySubtitle {
    final parts = [
      if (browser.trim().isNotEmpty) browser.trim(),
      if (platform.trim().isNotEmpty) platform.trim(),
    ];
    return parts.isEmpty ? 'Connected with Telegram Login' : parts.join(' - ');
  }
}
