import 'package:flutter/foundation.dart';

/// One reaction the user can send from the picker.
@immutable
class ReactionChoice {
  const ReactionChoice.emoji(this.emoji)
    : customEmojiId = null,
      needsPremium = false;

  const ReactionChoice.custom(this.customEmojiId, {this.needsPremium = false})
    : emoji = null;

  final String? emoji;
  final int? customEmojiId;
  final bool needsPremium;

  bool get isCustom => customEmojiId != null;

  String get key => isCustom ? 'custom:$customEmojiId' : 'emoji:$emoji';

  Map<String, dynamic> toJson() => isCustom
      ? {'@type': 'reactionTypeCustomEmoji', 'custom_emoji_id': customEmojiId}
      : {'@type': 'reactionTypeEmoji', 'emoji': emoji};
}

/// Flattens a `getMessageAvailableReactions` response into picker options.
///
/// Top, recent, and popular lists are merged in order with duplicates
/// removed. Paid (star) reactions are skipped.
List<ReactionChoice> parseAvailableReactions(Map<String, dynamic>? response) {
  final choices = <ReactionChoice>[];
  final seen = <String>{};
  for (final listName in [
    'top_reactions',
    'recent_reactions',
    'popular_reactions',
  ]) {
    final list = response?[listName];
    if (list is! List) {
      continue;
    }
    for (final raw in list.whereType<Map<String, dynamic>>()) {
      final type = raw['type'] as Map<String, dynamic>?;
      final typeName = type?['@type'] as String?;
      ReactionChoice? choice;
      if (typeName == 'reactionTypeEmoji') {
        final emoji = (type?['emoji'] as String?)?.trim() ?? '';
        if (emoji.isEmpty) {
          continue;
        }
        choice = ReactionChoice.emoji(emoji);
      } else if (typeName == 'reactionTypeCustomEmoji') {
        final id = _customEmojiId(type?['custom_emoji_id']);
        if (id == null) {
          continue;
        }
        choice = ReactionChoice.custom(
          id,
          needsPremium: raw['needs_premium'] as bool? ?? false,
        );
      } else {
        continue;
      }
      if (seen.add(choice.key)) {
        choices.add(choice);
      }
    }
  }
  return choices;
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
