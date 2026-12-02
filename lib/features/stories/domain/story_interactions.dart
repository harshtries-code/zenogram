import 'package:flutter/foundation.dart';

/// One story viewer/interactor row.
@immutable
class StoryViewerEntry {
  const StoryViewerEntry({
    required this.displayName,
    required this.isChat,
    required this.dateSeconds,
    required this.actionLabel,
  });

  final String displayName;
  final bool isChat;
  final int dateSeconds;

  /// `Viewed`, `Forwarded`, or `Reposted`.
  final String actionLabel;
}

/// One page of `getStoryInteractions`.
@immutable
class StoryInteractionsPage {
  const StoryInteractionsPage({
    required this.entries,
    required this.totalCount,
    required this.nextOffset,
  });

  /// Raw interaction rows with unresolved actor names.
  final List<StoryInteractionRow> entries;
  final int totalCount;

  /// Offset for the next page; empty when exhausted.
  final String nextOffset;
}

/// One raw interaction with its actor reference.
@immutable
class StoryInteractionRow {
  const StoryInteractionRow({
    required this.userId,
    required this.chatId,
    required this.dateSeconds,
    required this.actionLabel,
  });

  final int? userId;
  final int? chatId;
  final int dateSeconds;
  final String actionLabel;
}

/// One page of story viewers with resolved display names.
@immutable
class StoryViewersPage {
  const StoryViewersPage({
    required this.viewers,
    required this.totalCount,
    required this.nextOffset,
  });

  final List<StoryViewerEntry> viewers;
  final int totalCount;
  final String nextOffset;
}

/// Parses a `getStoryInteractions` response.
StoryInteractionsPage parseStoryInteractions(Map<String, dynamic>? response) {
  final total = response?['total_count'] as int? ?? 0;
  final nextOffset = response?['next_offset'] as String? ?? '';
  final raw = response?['interactions'];
  if (raw is! List) {
    return StoryInteractionsPage(
      entries: const [],
      totalCount: total,
      nextOffset: nextOffset,
    );
  }
  final entries = <StoryInteractionRow>[];
  for (final item in raw.whereType<Map<String, dynamic>>()) {
    final actor = item['actor_id'] as Map<String, dynamic>?;
    final type = item['type'] as Map<String, dynamic>?;
    entries.add(
      StoryInteractionRow(
        userId: actor?['user_id'] as int?,
        chatId: actor?['chat_id'] as int?,
        dateSeconds: item['interaction_date'] as int? ?? 0,
        actionLabel: switch (type?['@type'] as String?) {
          'storyInteractionTypeForward' => 'Forwarded',
          'storyInteractionTypeRepost' => 'Reposted',
          _ => 'Viewed',
        },
      ),
    );
  }
  return StoryInteractionsPage(
    entries: entries,
    totalCount: total,
    nextOffset: nextOffset,
  );
}
