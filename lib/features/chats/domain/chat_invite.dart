import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

/// Preview of a chat behind an invite link.
@immutable
class ChatInvitePreview {
  const ChatInvitePreview({
    required this.chatId,
    required this.title,
    required this.description,
    required this.memberCount,
    required this.createsJoinRequest,
    required this.kindLabel,
  });

  final int chatId;
  final String title;
  final String description;
  final int memberCount;

  /// True when joining sends an approval request instead of joining.
  final bool createsJoinRequest;

  /// `Group`, `Channel`, or empty when unknown.
  final String kindLabel;
}

/// Parses a `checkChatInviteLink` response.
///
/// Returns null for error responses (expired or revoked links).
ChatInvitePreview? parseInviteInfo(Map<String, dynamic>? response) {
  if (response == null || response['@type'] == 'error') {
    return null;
  }
  final chatId = response['chat_id'] as int?;
  if (chatId == null) {
    return null;
  }
  final type = response['type'] as Map<String, dynamic>?;
  return ChatInvitePreview(
    chatId: chatId,
    title: (response['title'] as String?)?.trim() ?? '',
    description: (response['description'] as String?)?.trim() ?? '',
    memberCount: response['member_count'] as int? ?? 0,
    createsJoinRequest: response['creates_join_request'] as bool? ?? false,
    kindLabel: switch (type?['@type'] as String?) {
      'inviteLinkChatTypeChannel' => 'Channel',
      'inviteLinkChatTypeBasicGroup' ||
      'inviteLinkChatTypeSupergroup' => 'Group',
      _ => '',
    },
  );
}

/// Builds a [ChatSummary] from a `joinChatByInviteLink` chat response.
ChatSummary? inviteSummaryFromChat(Map<String, dynamic>? response) {
  if (response == null || response['@type'] == 'error') {
    return null;
  }
  final chatId = response['id'] as int?;
  if (chatId == null) {
    return null;
  }
  final title = (response['title'] as String?)?.trim() ?? '';
  final type = response['type'] as Map<String, dynamic>?;
  final typeId = type?['@type'] as String?;
  final conversationType =
      typeId == 'chatTypeSupergroup' && (type?['is_channel'] as bool? ?? false)
      ? TelegramConversationType.channel
      : TelegramConversationType.group;
  return ChatSummary(
    chatId: chatId,
    title: title,
    preview: '',
    timestampLabel: '',
    unreadCount: 0,
    avatarLabel: _avatarLabelForTitle(title),
    avatarColor: _colorForChat(chatId, conversationType),
    type: conversationType,
    isMuted: false,
    isPinned: false,
    isArchived: false,
    folderIds: const [],
  );
}

String _avatarLabelForTitle(String title) {
  final words = title
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList(growable: false);
  if (words.isEmpty) {
    return '?';
  }
  if (words.length == 1) {
    return words.first.substring(0, 1).toUpperCase();
  }
  return '${words.first[0]}${words[1][0]}'.toUpperCase();
}

Color _colorForChat(int chatId, TelegramConversationType type) {
  const palette = [
    Color(0xFF2AABEE),
    Color(0xFF7B5CF0),
    Color(0xFF34C759),
    Color(0xFFFF9500),
    Color(0xFFFF3B30),
    Color(0xFF5C7CFA),
  ];
  return palette[(chatId.abs() + type.index) % palette.length];
}
