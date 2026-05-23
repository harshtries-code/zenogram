import 'package:flutter/foundation.dart';

@immutable
class LinkedDevice {
  const LinkedDevice({
    required this.sessionId,
    required this.applicationName,
    required this.applicationVersion,
    required this.deviceModel,
    required this.platform,
    required this.systemVersion,
    required this.location,
    required this.ipAddress,
    required this.isCurrent,
    required this.isOfficialApplication,
    required this.canAcceptCalls,
    required this.canAcceptSecretChats,
    required this.lastActiveDate,
    required this.loginDate,
  });

  final int sessionId;
  final String applicationName;
  final String applicationVersion;
  final String deviceModel;
  final String platform;
  final String systemVersion;
  final String location;
  final String ipAddress;
  final bool isCurrent;
  final bool isOfficialApplication;
  final bool canAcceptCalls;
  final bool canAcceptSecretChats;
  final int lastActiveDate;
  final int loginDate;

  LinkedDevice copyWith({
    int? sessionId,
    String? applicationName,
    String? applicationVersion,
    String? deviceModel,
    String? platform,
    String? systemVersion,
    String? location,
    String? ipAddress,
    bool? isCurrent,
    bool? isOfficialApplication,
    bool? canAcceptCalls,
    bool? canAcceptSecretChats,
    int? lastActiveDate,
    int? loginDate,
  }) {
    return LinkedDevice(
      sessionId: sessionId ?? this.sessionId,
      applicationName: applicationName ?? this.applicationName,
      applicationVersion: applicationVersion ?? this.applicationVersion,
      deviceModel: deviceModel ?? this.deviceModel,
      platform: platform ?? this.platform,
      systemVersion: systemVersion ?? this.systemVersion,
      location: location ?? this.location,
      ipAddress: ipAddress ?? this.ipAddress,
      isCurrent: isCurrent ?? this.isCurrent,
      isOfficialApplication:
          isOfficialApplication ?? this.isOfficialApplication,
      canAcceptCalls: canAcceptCalls ?? this.canAcceptCalls,
      canAcceptSecretChats:
          canAcceptSecretChats ?? this.canAcceptSecretChats,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      loginDate: loginDate ?? this.loginDate,
    );
  }

  String get displayTitle {
    final name =
        applicationName.trim().isEmpty ? 'Session' : applicationName.trim();
    final version = applicationVersion.trim();
    return version.isEmpty ? name : '$name $version';
  }

  String get displaySubtitle {
    final parts = [
      if (deviceModel.trim().isNotEmpty) deviceModel.trim(),
      if (platform.trim().isNotEmpty) platform.trim(),
      if (systemVersion.trim().isNotEmpty) systemVersion.trim(),
    ];
    return parts.join(' - ');
  }
}
