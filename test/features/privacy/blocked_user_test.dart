import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';

void main() {
  group('parseBlockedUserIds', () {
    test('collects user sender ids only', () {
      final ids = parseBlockedUserIds({
        'total_count': 3,
        'senders': [
          {'@type': 'messageSenderUser', 'user_id': 11},
          {'@type': 'messageSenderChat', 'chat_id': 22},
          {'@type': 'messageSenderUser', 'user_id': 33},
        ],
      });

      expect(ids, [11, 33]);
    });

    test('tolerates missing and malformed payloads', () {
      expect(parseBlockedUserIds(null), isEmpty);
      expect(parseBlockedUserIds({}), isEmpty);
      expect(parseBlockedUserIds({'senders': []}), isEmpty);
      expect(
        parseBlockedUserIds({
          'senders': [
            {'@type': 'messageSenderUser'},
            'not-a-map',
          ],
        }),
        isEmpty,
      );
    });
  });

  group('displayNameForUser', () {
    test('prefers the full name', () {
      expect(
        displayNameForUser({'first_name': 'Ada', 'last_name': 'Lovelace'}),
        'Ada Lovelace',
      );
      expect(displayNameForUser({'first_name': ' Bo '}), 'Bo');
    });

    test('falls back to username, phone, then placeholder', () {
      expect(displayNameForUser({'username': 'ada'}), '@ada');
      expect(displayNameForUser({'phone_number': '+1000'}), '+1000');
      expect(displayNameForUser({}), 'Telegram user');
      expect(displayNameForUser(null), 'Telegram user');
    });
  });
}
