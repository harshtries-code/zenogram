import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stories/domain/story_interactions.dart';

void main() {
  group('parseStoryInteractions', () {
    test('parses viewers, forwards, and reposts', () {
      final page = parseStoryInteractions({
        '@type': 'storyInteractions',
        'total_count': 3,
        'total_forward_count': 1,
        'total_reaction_count': 0,
        'next_offset': 'next',
        'interactions': [
          {
            'actor_id': {'@type': 'messageSenderUser', 'user_id': 7},
            'interaction_date': 100,
            'type': {'@type': 'storyInteractionTypeView'},
          },
          {
            'actor_id': {'@type': 'messageSenderChat', 'chat_id': -100},
            'interaction_date': 200,
            'type': {'@type': 'storyInteractionTypeForward'},
          },
          {
            'actor_id': {'@type': 'messageSenderUser', 'user_id': 9},
            'interaction_date': 300,
            'type': {'@type': 'storyInteractionTypeRepost'},
          },
        ],
      });

      expect(page.totalCount, 3);
      expect(page.nextOffset, 'next');
      expect(page.entries.length, 3);
      expect(page.entries[0].userId, 7);
      expect(page.entries[0].actionLabel, 'Viewed');
      expect(page.entries[1].chatId, -100);
      expect(page.entries[1].actionLabel, 'Forwarded');
      expect(page.entries[2].actionLabel, 'Reposted');
    });

    test('tolerates missing data', () {
      expect(parseStoryInteractions(null).entries, isEmpty);
      final empty = parseStoryInteractions({'total_count': 0});
      expect(empty.entries, isEmpty);
      expect(empty.nextOffset, '');
    });
  });
}
