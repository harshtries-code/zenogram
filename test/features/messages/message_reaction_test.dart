import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/message_reaction.dart';

void main() {
  group('parseReactions', () {
    test('parses emoji reactions with counts', () {
      final reactions = parseReactions({
        'view_count': 5,
        'reactions': {
          'reactions': [
            {
              'type': {'@type': 'reactionTypeEmoji', 'emoji': '❤️'},
              'total_count': 4,
              'is_chosen': true,
            },
            {
              'type': {'@type': 'reactionTypeEmoji', 'emoji': '👍'},
              'total_count': 2,
              'is_chosen': false,
            },
          ],
        },
      });

      expect(reactions.length, 2);
      expect(reactions.first.emoji, '❤️');
      expect(reactions.first.count, 4);
      expect(reactions.first.isChosen, isTrue);
      expect(reactions.last.isChosen, isFalse);
    });

    test('parses custom emoji ids in int and string form', () {
      final reactions = parseReactions({
        'reactions': {
          'reactions': [
            {
              'type': {
                '@type': 'reactionTypeCustomEmoji',
                'custom_emoji_id': '123',
              },
              'total_count': 9,
              'is_chosen': true,
            },
            {
              'type': {
                '@type': 'reactionTypeCustomEmoji',
                'custom_emoji_id': 456,
              },
              'total_count': 1,
              'is_chosen': false,
            },
          ],
        },
      });

      expect(reactions.length, 2);
      expect(reactions.first.customEmojiId, 123);
      expect(reactions.first.isCustom, isTrue);
      expect(reactions.first.isChosen, isTrue);
      expect(reactions.last.customEmojiId, 456);
    });

    test('skips paid and malformed entries', () {
      final reactions = parseReactions({
        'reactions': {
          'reactions': [
            {
              'type': {'@type': 'reactionTypePaid'},
              'total_count': 9,
            },
            {
              'type': {
                '@type': 'reactionTypeCustomEmoji',
                'custom_emoji_id': 'not-a-number',
              },
              'total_count': 1,
            },
            {
              'type': {'@type': 'reactionTypeEmoji', 'emoji': '  '},
              'total_count': 1,
            },
            'not-a-map',
          ],
        },
      });

      expect(reactions, isEmpty);
    });

    test('returns empty for missing info', () {
      expect(parseReactions(null), isEmpty);
      expect(parseReactions({'view_count': 1}), isEmpty);
      expect(
        parseReactions({
          'reactions': {'reactions': []},
        }),
        isEmpty,
      );
    });
  });
}
