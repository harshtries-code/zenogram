import 'package:flutter/foundation.dart';

@immutable
class StoryPreview {
  const StoryPreview({
    required this.senderChatId,
    required this.senderTitle,
    required this.senderAvatarLabel,
    required this.latestStoryId,
    required this.unreadCount,
    required this.storyCount,
    required this.storyIds,
  });

  final int senderChatId;
  final String senderTitle;
  final String senderAvatarLabel;
  final int latestStoryId;
  final int unreadCount;
  final int storyCount;
  final List<int> storyIds;
}

enum StoryContentKind { photo, video, unsupported }

@immutable
class StoryDetail {
  const StoryDetail({
    required this.senderChatId,
    required this.storyId,
    required this.senderTitle,
    required this.date,
    required this.kind,
    required this.caption,
    this.mediaFileId,
    this.mediaPath,
    this.isPostedToChatPage = false,
    this.canReply = false,
    this.canGetStatistics = false,
  });

  final int senderChatId;
  final int storyId;
  final String senderTitle;
  final int date;
  final StoryContentKind kind;
  final String caption;
  final int? mediaFileId;
  final String? mediaPath;
  final bool isPostedToChatPage;
  final bool canReply;
  final bool canGetStatistics;
}
