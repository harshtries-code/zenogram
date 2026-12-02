import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/chats/domain/chat_discussion.dart';

void main() {
  group('parseDiscussionChatId', () {
    test('reads linked chat ids', () {
      expect(parseDiscussionChatId({'linked_chat_id': -1001}), -1001);
    });

    test('rejects missing and non-negative ids', () {
      expect(parseDiscussionChatId(null), isNull);
      expect(parseDiscussionChatId({}), isNull);
      expect(parseDiscussionChatId({'linked_chat_id': 0}), isNull);
      expect(parseDiscussionChatId({'linked_chat_id': 42}), isNull);
    });
  });

  group('lastMessageIdFromChat', () {
    test('reads the last message id', () {
      expect(
        lastMessageIdFromChat({
          'last_message': {'id': 123},
        }),
        123,
      );
    });

    test('rejects missing and non-positive ids', () {
      expect(lastMessageIdFromChat(null), isNull);
      expect(lastMessageIdFromChat({}), isNull);
      expect(
        lastMessageIdFromChat({
          'last_message': {'id': 0},
        }),
        isNull,
      );
      expect(lastMessageIdFromChat({'last_message': {}}), isNull);
    });
  });
}
