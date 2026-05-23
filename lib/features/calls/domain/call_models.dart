import 'package:flutter/foundation.dart';

@immutable
class DirectCallSession {
  const DirectCallSession({
    required this.callId,
    required this.userId,
    required this.title,
    required this.isOutgoing,
    required this.isVideo,
    required this.stateLabel,
    required this.canAccept,
    required this.isEnded,
    required this.requiresMediaBridge,
    this.debugInfo,
  });

  final int callId;
  final int userId;
  final String title;
  final bool isOutgoing;
  final bool isVideo;
  final String stateLabel;
  final bool canAccept;
  final bool isEnded;
  final bool requiresMediaBridge;
  final String? debugInfo;
}

@immutable
class VideoChatSummary {
  const VideoChatSummary({
    required this.chatId,
    required this.chatTitle,
    required this.groupCallId,
    required this.title,
    required this.participantCount,
    required this.isActive,
    required this.isRtmpStream,
    required this.isJoined,
    required this.canBeManaged,
    required this.statusLabel,
  });

  final int chatId;
  final String chatTitle;
  final int groupCallId;
  final String title;
  final int participantCount;
  final bool isActive;
  final bool isRtmpStream;
  final bool isJoined;
  final bool canBeManaged;
  final String statusLabel;
}

@immutable
class VideoChatRtmpCredentials {
  const VideoChatRtmpCredentials({
    required this.url,
    required this.streamKey,
  });

  final String url;
  final String streamKey;
}
