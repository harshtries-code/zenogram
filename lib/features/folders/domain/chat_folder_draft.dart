import 'package:flutter/foundation.dart';

/// An editable chat folder: title, chat-type filters, and explicit
/// include/exclude lists.
@immutable
class ChatFolderDraft {
  const ChatFolderDraft({
    required this.title,
    required this.includeContacts,
    required this.includeNonContacts,
    required this.includeBots,
    required this.includeGroups,
    required this.includeChannels,
    required this.excludeMuted,
    required this.excludeRead,
    required this.excludeArchived,
    this.includedChatIds = const [],
    this.excludedChatIds = const [],
  });

  factory ChatFolderDraft.blank() => const ChatFolderDraft(
    title: '',
    includeContacts: false,
    includeNonContacts: false,
    includeBots: false,
    includeGroups: false,
    includeChannels: false,
    excludeMuted: false,
    excludeRead: false,
    excludeArchived: false,
  );

  factory ChatFolderDraft.fromJson(Map<String, dynamic>? json) {
    return ChatFolderDraft(
      title: (json?['title'] as String?)?.trim() ?? '',
      includeContacts: json?['include_contacts'] as bool? ?? false,
      includeNonContacts: json?['include_non_contacts'] as bool? ?? false,
      includeBots: json?['include_bots'] as bool? ?? false,
      includeGroups: json?['include_groups'] as bool? ?? false,
      includeChannels: json?['include_channels'] as bool? ?? false,
      excludeMuted: json?['exclude_muted'] as bool? ?? false,
      excludeRead: json?['exclude_read'] as bool? ?? false,
      excludeArchived: json?['exclude_archived'] as bool? ?? false,
      includedChatIds:
          (json?['included_chat_ids'] as List<dynamic>?)
              ?.whereType<int>()
              .toList(growable: false) ??
          const [],
      excludedChatIds:
          (json?['excluded_chat_ids'] as List<dynamic>?)
              ?.whereType<int>()
              .toList(growable: false) ??
          const [],
    );
  }

  final String title;
  final bool includeContacts;
  final bool includeNonContacts;
  final bool includeBots;
  final bool includeGroups;
  final bool includeChannels;
  final bool excludeMuted;
  final bool excludeRead;
  final bool excludeArchived;
  final List<int> includedChatIds;
  final List<int> excludedChatIds;

  ChatFolderDraft copyWith({
    String? title,
    bool? includeContacts,
    bool? includeNonContacts,
    bool? includeBots,
    bool? includeGroups,
    bool? includeChannels,
    bool? excludeMuted,
    bool? excludeRead,
    bool? excludeArchived,
    List<int>? includedChatIds,
    List<int>? excludedChatIds,
  }) {
    return ChatFolderDraft(
      title: title ?? this.title,
      includeContacts: includeContacts ?? this.includeContacts,
      includeNonContacts: includeNonContacts ?? this.includeNonContacts,
      includeBots: includeBots ?? this.includeBots,
      includeGroups: includeGroups ?? this.includeGroups,
      includeChannels: includeChannels ?? this.includeChannels,
      excludeMuted: excludeMuted ?? this.excludeMuted,
      excludeRead: excludeRead ?? this.excludeRead,
      excludeArchived: excludeArchived ?? this.excludeArchived,
      includedChatIds: includedChatIds ?? this.includedChatIds,
      excludedChatIds: excludedChatIds ?? this.excludedChatIds,
    );
  }

  /// Serializes to a TDLib `chatFolder`, preserving the server-owned
  /// icon, color, shareability, and pins from [existing].
  Map<String, dynamic> toJson({Map<String, dynamic>? existing}) {
    return {
      '@type': 'chatFolder',
      'title': title.trim(),
      'icon': existing?['icon'],
      'color_id': existing?['color_id'] as int? ?? 0,
      'is_shareable': existing?['is_shareable'] as bool? ?? false,
      'pinned_chat_ids':
          (existing?['pinned_chat_ids'] as List<dynamic>?) ?? const [],
      'included_chat_ids': includedChatIds,
      'excluded_chat_ids': excludedChatIds,
      'exclude_muted': excludeMuted,
      'exclude_read': excludeRead,
      'exclude_archived': excludeArchived,
      'include_contacts': includeContacts,
      'include_non_contacts': includeNonContacts,
      'include_bots': includeBots,
      'include_groups': includeGroups,
      'include_channels': includeChannels,
    };
  }
}

/// Folder titles are 1-12 characters on the server.
String? validateFolderTitle(String title) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) {
    return 'Give the folder a name.';
  }
  if (trimmed.length > 12) {
    return 'Folder names hold 12 characters at most.';
  }
  return null;
}
