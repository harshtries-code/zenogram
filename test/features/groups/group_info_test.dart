import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/groups/domain/group_info.dart';

void main() {
  group('parseGroupIdentity', () {
    test('resolves supergroups and basic groups', () {
      final supra = parseGroupIdentity({
        'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 7},
      });
      expect(supra?.flavor, GroupFlavor.supergroup);
      expect(supra?.id, 7);

      final basic = parseGroupIdentity({
        'type': {'@type': 'chatTypeBasicGroup', 'basic_group_id': 9},
      });
      expect(basic?.flavor, GroupFlavor.basicGroup);
      expect(basic?.id, 9);
    });

    test('rejects private chats and malformed types', () {
      expect(
        parseGroupIdentity({
          'type': {'@type': 'chatTypePrivate', 'user_id': 1},
        }),
        isNull,
      );
      expect(parseGroupIdentity(null), isNull);
      expect(
        parseGroupIdentity({
          'type': {'@type': 'chatTypeSupergroup'},
        }),
        isNull,
      );
    });
  });

  group('parseMemberEntries', () {
    test('labels roles and skips non-user senders', () {
      final members = parseMemberEntries([
        {
          'member_id': {'@type': 'messageSenderUser', 'user_id': 1},
          'status': {'@type': 'chatMemberStatusCreator'},
        },
        {
          'member_id': {'@type': 'messageSenderUser', 'user_id': 2},
          'status': {'@type': 'chatMemberStatusAdministrator'},
        },
        {
          'member_id': {'@type': 'messageSenderUser', 'user_id': 3},
          'status': {'@type': 'chatMemberStatusMember'},
        },
        {
          'member_id': {'@type': 'messageSenderChat', 'chat_id': 4},
          'status': {'@type': 'chatMemberStatusMember'},
        },
      ]);

      expect(members.length, 3);
      expect(members[0].roleLabel, 'Owner');
      expect(members[1].roleLabel, 'Admin');
      expect(members[2].roleLabel, '');
    });

    test('tolerates missing data', () {
      expect(parseMemberEntries(null), isEmpty);
      expect(parseMemberEntries([]), isEmpty);
    });
  });
}
