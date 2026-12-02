import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/reaction_choice.dart';

void main() {
  group('parseAvailableReactions', () {
    test('merges top, recent, and popular without duplicates', () {
      final choices = parseAvailableReactions({
        'top_reactions': [
          {
            'type': {'@type': 'reactionTypeEmoji', 'emoji': '❤️'},
            'needs_premium': false,
          },
        ],
        'recent_reactions': [
          {
            'type': {'@type': 'reactionTypeEmoji', 'emoji': '❤️'},
            'needs_premium': false,
          },
          {
            'type': {'@type': 'reactionTypeEmoji', 'emoji': '👍'},
            'needs_premium': false,
          },
        ],
        'popular_reactions': [
          {
            'type': {'@type': 'reactionTypeCustomEmoji', 'custom_emoji_id': 42},
            'needs_premium': true,
          },
          {
            'type': {'@type': 'reactionTypePaid'},
            'needs_premium': false,
          },
        ],
      });

      expect(choices.map((choice) => choice.key), [
        'emoji:❤️',
        'emoji:👍',
        'custom:42',
      ]);
      expect(choices.last.isCustom, isTrue);
      expect(choices.last.needsPremium, isTrue);
    });

    test('accepts string custom emoji ids', () {
      final choices = parseAvailableReactions({
        'top_reactions': [
          {
            'type': {
              '@type': 'reactionTypeCustomEmoji',
              'custom_emoji_id': '99',
            },
            'needs_premium': false,
          },
        ],
      });

      expect(choices.length, 1);
      expect(choices.single.customEmojiId, 99);
    });

    test('tolerates missing and malformed lists', () {
      expect(parseAvailableReactions(null), isEmpty);
      expect(parseAvailableReactions({}), isEmpty);
      expect(
        parseAvailableReactions({
          'top_reactions': [
            {
              'type': {'@type': 'reactionTypeEmoji', 'emoji': '  '},
            },
            {
              'type': {'@type': 'reactionTypeCustomEmoji'},
            },
            {'type': null},
          ],
        }),
        isEmpty,
      );
    });
  });

  group('ReactionChoice', () {
    test('serializes emoji and custom types', () {
      expect(const ReactionChoice.emoji('🔥').toJson(), {
        '@type': 'reactionTypeEmoji',
        'emoji': '🔥',
      });
      expect(const ReactionChoice.custom(7).toJson(), {
        '@type': 'reactionTypeCustomEmoji',
        'custom_emoji_id': 7,
      });
    });
  });
}
