import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/chats/domain/chat_history.dart';

void main() {
  group('supportsHistoryRevoke', () {
    test('allows revoke for private and bot chats', () {
      expect(
        supportsHistoryRevoke(TelegramConversationType.privateChat),
        isTrue,
      );
      expect(supportsHistoryRevoke(TelegramConversationType.bot), isTrue);
    });

    test('denies revoke for groups and channels', () {
      expect(supportsHistoryRevoke(TelegramConversationType.group), isFalse);
      expect(supportsHistoryRevoke(TelegramConversationType.channel), isFalse);
    });
  });

  group('shouldLeaveOnDelete', () {
    test('leaves groups and channels', () {
      expect(shouldLeaveOnDelete(TelegramConversationType.group), isTrue);
      expect(shouldLeaveOnDelete(TelegramConversationType.channel), isTrue);
    });

    test('deletes private and bot chats', () {
      expect(
        shouldLeaveOnDelete(TelegramConversationType.privateChat),
        isFalse,
      );
      expect(shouldLeaveOnDelete(TelegramConversationType.bot), isFalse);
    });
  });

  group('buildDeleteChatHistoryRequest', () {
    test('builds a clear-history request', () {
      expect(
        buildDeleteChatHistoryRequest(
          chatId: 7,
          removeFromChatList: false,
          revoke: false,
        ),
        {
          '@type': 'deleteChatHistory',
          'chat_id': 7,
          'remove_from_chat_list': false,
          'revoke': false,
        },
      );
    });

    test('builds a delete-chat request with revoke', () {
      final request = buildDeleteChatHistoryRequest(
        chatId: 9,
        removeFromChatList: true,
        revoke: true,
      );
      expect(request['@type'], 'deleteChatHistory');
      expect(request['chat_id'], 9);
      expect(request['remove_from_chat_list'], isTrue);
      expect(request['revoke'], isTrue);
    });
  });
}
