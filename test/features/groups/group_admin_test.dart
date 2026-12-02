import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/groups/application/group_info_controller.dart';
import 'package:zenogram/features/groups/data/group_info_repository.dart';
import 'package:zenogram/features/groups/domain/group_info.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';

void main() {
  group('formatSlowMode', () {
    test('labels delays', () {
      expect(formatSlowMode(0), 'Off');
      expect(formatSlowMode(-5), 'Off');
      expect(formatSlowMode(10), '10s');
      expect(formatSlowMode(60), '1m');
      expect(formatSlowMode(300), '5m');
      expect(formatSlowMode(3600), '1h');
    });
  });

  group('parseOwnRights', () {
    test('creator gets full rights', () {
      final rights = parseOwnRights(
        ownUserId: 1,
        status: {'@type': 'chatMemberStatusCreator'},
      );
      expect(rights.isOwner, isTrue);
      expect(rights.canPromote, isTrue);
      expect(rights.canRestrict, isTrue);
      expect(rights.canManageAnyone, isTrue);
    });

    test('administrator mirrors its granted flags', () {
      final rights = parseOwnRights(
        ownUserId: 1,
        status: {
          '@type': 'chatMemberStatusAdministrator',
          'rights': {
            'can_promote_members': true,
            'can_restrict_members': false,
            'can_change_info': true,
          },
        },
      );
      expect(rights.isOwner, isFalse);
      expect(rights.canPromote, isTrue);
      expect(rights.canRestrict, isFalse);
      expect(rights.canChangeInfo, isTrue);
      expect(rights.canManageAnyone, isTrue);
    });

    test('plain members and missing status get nothing', () {
      final member = parseOwnRights(
        ownUserId: 1,
        status: {'@type': 'chatMemberStatusMember'},
      );
      expect(member.canManageAnyone, isFalse);

      final missing = parseOwnRights(ownUserId: 1, status: null);
      expect(missing.canManageAnyone, isFalse);
    });
  });

  group('buildMemberStatus', () {
    test('promote grants full rights with trimmed title', () {
      final status = buildMemberStatus(
        GroupAdminAction.promote,
        customTitle: '  mod  ',
      );
      expect(status['@type'], 'chatMemberStatusAdministrator');
      expect(status['custom_title'], 'mod');
      final rights = status['rights'] as Map<String, dynamic>;
      expect(rights['can_promote_members'], isTrue);
      expect(rights['can_restrict_members'], isTrue);
      expect(rights['is_anonymous'], isFalse);
    });

    test('promote clamps long titles to 16 chars', () {
      final status = buildMemberStatus(
        GroupAdminAction.promote,
        customTitle: 'a very long admin title here',
      );
      expect((status['custom_title'] as String).length, 16);
    });

    test('dismiss and unban restore plain membership', () {
      expect(
        buildMemberStatus(GroupAdminAction.dismiss)['@type'],
        'chatMemberStatusMember',
      );
      expect(
        buildMemberStatus(GroupAdminAction.unban)['@type'],
        'chatMemberStatusMember',
      );
    });

    test('ban is permanent', () {
      final status = buildMemberStatus(GroupAdminAction.ban);
      expect(status['@type'], 'chatMemberStatusBanned');
      expect(status['banned_until_date'], 0);
    });
  });

  group('GroupInfoController admin actions', () {
    test('refresh loads rights and action reloads the list', () async {
      final repository = _FakeGroupInfoRepository();
      final controller = GroupInfoController(
        repository: repository,
        chatId: 10,
      );

      await controller.refresh();
      expect(controller.ownRights.canPromote, isTrue);
      expect(controller.members.length, 1);

      await controller.applyAdminAction(
        controller.members.first,
        GroupAdminAction.ban,
      );
      expect(repository.actions.single.action, GroupAdminAction.ban);
      expect(repository.actions.single.userId, 42);
      // The list is reloaded after the action.
      expect(repository.pageLoads, 2);
      expect(controller.isApplyingAction, isFalse);

      controller.dispose();
    });

    test('setDescription applies and reloads', () async {
      final repository = _FakeGroupInfoRepository();
      final controller = GroupInfoController(
        repository: repository,
        chatId: 10,
      );
      await controller.refresh();
      expect(controller.canEditDescription, isTrue);

      await controller.setDescription('  hello  ');
      expect(repository.descriptions, [(chatId: 10, description: 'hello')]);
      expect(controller.isApplyingAction, isFalse);

      controller.dispose();
    });

    test('setSlowMode applies and reloads', () async {
      final repository = _FakeGroupInfoRepository();
      final controller = GroupInfoController(
        repository: repository,
        chatId: 10,
      );
      await controller.refresh();
      expect(controller.slowModeDelaySeconds, 30);
      expect(controller.canSetSlowMode, isTrue);

      await controller.setSlowMode(300);
      expect(repository.slowModeSets, [(chatId: 10, seconds: 300)]);
      expect(controller.isApplyingAction, isFalse);

      controller.dispose();
    });

    test('failed action reports and leaves the list intact', () async {
      final repository = _FakeGroupInfoRepository()..failNextAction = true;
      final controller = GroupInfoController(
        repository: repository,
        chatId: 10,
      );
      await controller.refresh();

      await expectLater(
        controller.applyAdminAction(
          controller.members.first,
          GroupAdminAction.promote,
        ),
        throwsStateError,
      );
      expect(controller.isApplyingAction, isFalse);

      controller.dispose();
    });
  });
}

class _FakeGroupInfoRepository implements GroupInfoRepository {
  int pageLoads = 0;
  bool failNextAction = false;
  final actions =
      <({int userId, GroupAdminAction action, String customTitle})>[];
  final slowModeSets = <({int chatId, int seconds})>[];
  final descriptions = <({int chatId, String description})>[];

  @override
  Future<GroupInfoPage> loadPage({
    required int chatId,
    required int offset,
  }) async {
    pageLoads += 1;
    return const GroupInfoPage(
      description: '',
      memberCount: 1,
      isChannel: false,
      members: [GroupMember(userId: 42, displayName: 'Ada', roleLabel: '')],
      totalMembers: 1,
      hasMore: false,
      slowModeDelaySeconds: 30,
      supportsSlowMode: true,
    );
  }

  @override
  Future<OwnGroupRights> loadOwnRights({required int chatId}) async {
    return const OwnGroupRights(
      ownUserId: 7,
      isOwner: false,
      canPromote: true,
      canRestrict: true,
      canChangeInfo: true,
    );
  }

  @override
  Future<void> applyAdminAction({
    required int chatId,
    required int userId,
    required GroupAdminAction action,
    String customTitle = '',
  }) async {
    if (failNextAction) {
      failNextAction = false;
      throw StateError('not enough rights');
    }
    actions.add((userId: userId, action: action, customTitle: customTitle));
  }

  @override
  Future<void> setSlowMode({required int chatId, required int seconds}) async {
    slowModeSets.add((chatId: chatId, seconds: seconds));
  }

  @override
  Future<void> setDescription({
    required int chatId,
    required String description,
  }) async {
    descriptions.add((chatId: chatId, description: description));
  }

  @override
  Future<List<JoinRequestEntry>> joinRequests({
    required int chatId,
    String query = '',
  }) async {
    return const [];
  }

  @override
  Future<void> processJoinRequest({
    required int chatId,
    required int userId,
    required bool approve,
  }) async {}
}
