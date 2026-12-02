import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/chats/domain/chat_invite.dart';

void main() {
  group('parseInviteInfo', () {
    test('parses group and channel previews', () {
      final group = parseInviteInfo({
        '@type': 'chatInviteLinkInfo',
        'chat_id': -1001,
        'type': {'@type': 'inviteLinkChatTypeSupergroup'},
        'title': '  Devs  ',
        'description': 'Chat about code',
        'member_count': 42,
        'creates_join_request': false,
      });
      expect(group?.chatId, -1001);
      expect(group?.title, 'Devs');
      expect(group?.memberCount, 42);
      expect(group?.createsJoinRequest, isFalse);
      expect(group?.kindLabel, 'Group');

      final channel = parseInviteInfo({
        'chat_id': -1002,
        'type': {'@type': 'inviteLinkChatTypeChannel'},
        'title': 'News',
        'creates_join_request': true,
      });
      expect(channel?.kindLabel, 'Channel');
      expect(channel?.createsJoinRequest, isTrue);
      expect(channel?.description, '');
      expect(channel?.memberCount, 0);
    });

    test('rejects errors and malformed info', () {
      expect(
        parseInviteInfo({'@type': 'error', 'message': 'INVITE_LINK_EMPTY'}),
        isNull,
      );
      expect(parseInviteInfo(null), isNull);
      expect(parseInviteInfo({'title': 'no id'}), isNull);
    });
  });

  group('inviteSummaryFromChat', () {
    test('builds summaries for groups and channels', () {
      final group = inviteSummaryFromChat({
        'id': -1001,
        'title': 'Devs United',
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
      });
      expect(group?.chatId, -1001);
      expect(group?.type, TelegramConversationType.group);
      expect(group?.avatarLabel, 'DU');

      final channel = inviteSummaryFromChat({
        'id': -1002,
        'title': 'News',
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': true},
      });
      expect(channel?.type, TelegramConversationType.channel);
    });

    test('rejects errors and malformed chats', () {
      expect(inviteSummaryFromChat({'@type': 'error', 'message': 'x'}), isNull);
      expect(inviteSummaryFromChat(null), isNull);
      expect(inviteSummaryFromChat({'title': 'no id'}), isNull);
    });
  });
}
