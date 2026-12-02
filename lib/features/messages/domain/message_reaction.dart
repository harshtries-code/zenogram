import 'package:flutter/foundation.dart';

/// One reaction summary on a message.
///
/// Emoji reactions carry [emoji]; custom-emoji reactions carry
/// [customEmojiId] with an empty [emoji] and render from downloaded
/// sticker thumbnails.
@immutable
class MessageReactionData {
  const MessageReactionData({
    required this.emoji,
    required this.count,
    required this.isChosen,
    this.customEmojiId,
  });

  final String emoji;
  final int count;
  final bool isChosen;
  final int? customEmojiId;

  bool get isCustom => customEmojiId != null;
}

/// Extracts reactions from a TDLib `messageInteractionInfo` object.
///
/// Paid (star) reactions are skipped.
List<MessageReactionData> parseReactions(Map<String, dynamic>? info) {
  final reactions = info?['reactions'] as Map<String, dynamic>?;
  final list = reactions?['reactions'];
  if (list is! List || list.isEmpty) {
    return const [];
  }
  final parsed = <MessageReactionData>[];
  for (final raw in list.whereType<Map<String, dynamic>>()) {
    final type = raw['type'] as Map<String, dynamic>?;
    final typeName = type?['@type'] as String?;
    if (typeName == 'reactionTypeCustomEmoji') {
      final id = _customEmojiId(type?['custom_emoji_id']);
      if (id == null) {
        continue;
      }
      parsed.add(
        MessageReactionData(
          emoji: '',
          count: raw['total_count'] as int? ?? 0,
          isChosen: raw['is_chosen'] as bool? ?? false,
          customEmojiId: id,
        ),
      );
      continue;
    }
    if (typeName != 'reactionTypeEmoji') {
      continue;
    }
    final emoji = (type?['emoji'] as String?)?.trim() ?? '';
    if (emoji.isEmpty) {
      continue;
    }
    parsed.add(
      MessageReactionData(
        emoji: emoji,
        count: raw['total_count'] as int? ?? 0,
        isChosen: raw['is_chosen'] as bool? ?? false,
      ),
    );
  }
  return parsed;
}

int? _customEmojiId(Object? raw) {
  if (raw is int) {
    return raw;
  }
  if (raw is String) {
    return int.tryParse(raw);
  }
  return null;
}
