import 'package:flutter/material.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';

enum ChatListFilter {
  all(label: 'All'),
  contacts(label: 'Contacts'),
  nonContacts(label: 'Non-contacts'),
  groups(label: 'Groups'),
  bots(label: 'Bots'),
  channels(label: 'Channels');

  const ChatListFilter({required this.label});

  final String label;
}

@immutable
class ChatFolderSummary {
  const ChatFolderSummary({
    required this.folderId,
    required this.title,
    required this.iconName,
    required this.isArchived,
  });

  factory ChatFolderSummary.fromTelegram(TelegramChatFolderSummary folder) {
    return ChatFolderSummary(
      folderId: folder.folderId,
      title: folder.title,
      iconName: folder.iconName,
      isArchived: folder.isArchived,
    );
  }

  final int folderId;
  final String title;
  final String iconName;
  final bool isArchived;
}

@immutable
class ChatSummary {
  const ChatSummary({
    required this.chatId,
    required this.title,
    required this.preview,
    required this.timestampLabel,
    required this.unreadCount,
    required this.avatarLabel,
    required this.avatarColor,
    this.photoPath,
    required this.type,
    required this.isMuted,
    required this.isPinned,
    required this.isArchived,
    required this.folderIds,
    this.peerUserId,
    this.hasDraft = false,
  });

  factory ChatSummary.fromTelegram(TelegramChatSummary summary) {
    return ChatSummary(
      chatId: summary.chatId,
      title: summary.title,
      preview: summary.preview,
      timestampLabel: summary.timestampLabel,
      unreadCount: summary.unreadCount,
      avatarLabel: summary.avatarLabel,
      avatarColor: _colorForChat(summary.chatId, summary.type),
      photoPath: summary.photoPath,
      type: summary.type,
      isMuted: summary.isMuted,
      isPinned: summary.isPinned,
      isArchived: summary.isArchived,
      folderIds: summary.folderIds,
      peerUserId: summary.peerUserId,
      hasDraft: summary.hasDraft,
    );
  }

  final int chatId;
  final String title;
  final String preview;
  final String timestampLabel;
  final int unreadCount;
  final String avatarLabel;
  final Color avatarColor;
  final String? photoPath;
  final TelegramConversationType type;
  final bool isMuted;
  final bool isPinned;
  final bool isArchived;
  final List<int> folderIds;
  final int? peerUserId;
  final bool hasDraft;

  static Color _colorForChat(int chatId, TelegramConversationType type) {
    const palette = [
      Color(0xFF2AABEE),
      Color(0xFF7B5CF0),
      Color(0xFF34C759),
      Color(0xFFFF9500),
      Color(0xFFFF3B30),
      Color(0xFF5C7CFA),
    ];

    final baseIndex = (chatId.abs() + type.index) % palette.length;
    return palette[baseIndex];
  }
}
