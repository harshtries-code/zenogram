import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/groups/data/group_info_repository.dart';
import 'package:zenogram/features/groups/domain/group_info.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';

class TelegramGroupInfoRepository implements GroupInfoRepository {
  TelegramGroupInfoRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static GroupInfoRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedGroupInfoRepository.instance();
    }
    return _instance ??= TelegramGroupInfoRepository._(bridge: bridge);
  }

  static TelegramGroupInfoRepository? _instance;

  final TdlibBridge _bridge;
  final Map<int, ({GroupFlavor flavor, int id, bool isChannel})>
  _identityCache = {};

  @override
  Future<GroupInfoPage> loadPage({
    required int chatId,
    required int offset,
  }) async {
    final identity = await _resolveIdentity(chatId);
    if (identity == null) {
      throw StateError('This chat has no group info.');
    }
    if (identity.flavor == GroupFlavor.basicGroup) {
      return _loadBasicGroupPage(identity.id);
    }
    return _loadSupergroupPage(identity, offset);
  }

  Future<({GroupFlavor flavor, int id, bool isChannel})?> _resolveIdentity(
    int chatId,
  ) async {
    final cached = _identityCache[chatId];
    if (cached != null) {
      return cached;
    }
    final chat = await _bridge.request({'@type': 'getChat', 'chat_id': chatId});
    _throwIfError(chat);
    final identity = parseGroupIdentity(chat);
    if (identity != null) {
      _identityCache[chatId] = identity;
    }
    return identity;
  }

  Future<GroupInfoPage> _loadSupergroupPage(
    ({GroupFlavor flavor, int id, bool isChannel}) identity,
    int offset,
  ) {
    return _loadSupergroup(identity: identity, offset: offset);
  }

  Future<GroupInfoPage> _loadSupergroup({
    required ({GroupFlavor flavor, int id, bool isChannel}) identity,
    required int offset,
  }) async {
    final results = await Future.wait([
      _bridge.request({
        '@type': 'getSupergroupFullInfo',
        'supergroup_id': identity.id,
      }),
      _bridge.request({
        '@type': 'getSupergroupMembers',
        'supergroup_id': identity.id,
        'offset': offset,
        'limit': 50,
      }),
    ]);
    final fullInfo = results[0];
    _throwIfError(fullInfo);
    final membersResponse = results[1];
    List<({int userId, String roleLabel})> entries = const [];
    var total = 0;
    if (membersResponse['@type'] != 'error') {
      total = membersResponse['total_count'] as int? ?? 0;
      entries = parseMemberEntries(
        membersResponse['members'] as List<dynamic>?,
      );
    }
    return GroupInfoPage(
      description: (fullInfo['description'] as String?)?.trim() ?? '',
      memberCount: fullInfo['member_count'] as int? ?? total,
      isChannel: identity.isChannel,
      members: await _resolveNames(entries),
      totalMembers: total,
      hasMore: entries.length >= 50,
      slowModeDelaySeconds: fullInfo['slow_mode_delay'] as int? ?? 0,
      supportsSlowMode:
          identity.flavor == GroupFlavor.supergroup && !identity.isChannel,
    );
  }

  Future<GroupInfoPage> _loadBasicGroupPage(int groupId) async {
    final fullInfo = await _bridge.request({
      '@type': 'getBasicGroupFullInfo',
      'basic_group_id': groupId,
    });
    _throwIfError(fullInfo);
    final entries = parseMemberEntries(fullInfo['members'] as List<dynamic>?);
    return GroupInfoPage(
      description: (fullInfo['description'] as String?)?.trim() ?? '',
      memberCount: fullInfo['members'] is List
          ? (fullInfo['members'] as List).length
          : entries.length,
      isChannel: false,
      members: await _resolveNames(entries),
      totalMembers: entries.length,
      hasMore: false,
    );
  }

  Future<List<GroupMember>> _resolveNames(
    List<({int userId, String roleLabel})> entries,
  ) async {
    final names = await Future.wait([
      for (final entry in entries) _displayName(entry.userId),
    ]);
    return [
      for (var index = 0; index < entries.length; index++)
        GroupMember(
          userId: entries[index].userId,
          displayName: names[index],
          roleLabel: entries[index].roleLabel,
        ),
    ];
  }

  Future<String> _displayName(int userId) async {
    try {
      final user = await _bridge.request({
        '@type': 'getUser',
        'user_id': userId,
      });
      if (user['@type'] == 'error') {
        return 'Telegram user';
      }
      return displayNameForUser(user);
    } on Object {
      return 'Telegram user';
    }
  }

  @override
  Future<OwnGroupRights> loadOwnRights({required int chatId}) async {
    final me = await _bridge.request({'@type': 'getMe'});
    _throwIfError(me);
    final ownId = me['id'] as int? ?? 0;
    try {
      final member = await _bridge.request({
        '@type': 'getChatMember',
        'chat_id': chatId,
        'member_id': {'@type': 'messageSenderUser', 'user_id': ownId},
      });
      if (member['@type'] == 'error') {
        return OwnGroupRights.none(ownUserId: ownId);
      }
      return parseOwnRights(
        ownUserId: ownId,
        status: member['status'] as Map<String, dynamic>?,
      );
    } on Object {
      return OwnGroupRights.none(ownUserId: ownId);
    }
  }

  @override
  Future<void> applyAdminAction({
    required int chatId,
    required int userId,
    required GroupAdminAction action,
    String customTitle = '',
  }) async {
    final response = await _bridge.request({
      '@type': 'setChatMemberStatus',
      'chat_id': chatId,
      'member_id': {'@type': 'messageSenderUser', 'user_id': userId},
      'status': buildMemberStatus(action, customTitle: customTitle),
    });
    _throwIfError(response);
  }

  @override
  Future<void> setSlowMode({required int chatId, required int seconds}) async {
    final response = await _bridge.request({
      '@type': 'setChatSlowModeDelay',
      'chat_id': chatId,
      'slow_mode_delay': seconds,
    });
    _throwIfError(response);
  }

  @override
  Future<void> setDescription({
    required int chatId,
    required String description,
  }) async {
    final response = await _bridge.request({
      '@type': 'setChatDescription',
      'chat_id': chatId,
      'description': description,
    });
    _throwIfError(response);
  }

  @override
  Future<List<JoinRequestEntry>> joinRequests({
    required int chatId,
    String query = '',
  }) async {
    final response = await _bridge.request({
      '@type': 'getChatJoinRequests',
      'chat_id': chatId,
      'invite_link': '',
      'query': query,
      'limit': 100,
    });
    _throwIfError(response);
    final parsed = parseJoinRequests(response);
    final names = await Future.wait([
      for (final row in parsed.rows) _displayName(row.userId),
    ]);
    return [
      for (var index = 0; index < parsed.rows.length; index++)
        JoinRequestEntry(
          userId: parsed.rows[index].userId,
          displayName: names[index],
          dateSeconds: parsed.rows[index].dateSeconds,
          bio: parsed.rows[index].bio,
        ),
    ];
  }

  @override
  Future<void> processJoinRequest({
    required int chatId,
    required int userId,
    required bool approve,
  }) async {
    final response = await _bridge.request({
      '@type': 'processChatJoinRequest',
      'chat_id': chatId,
      'user_id': userId,
      'approve': approve,
    });
    _throwIfError(response);
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedGroupInfoRepository implements GroupInfoRepository {
  UnsupportedGroupInfoRepository._();

  static UnsupportedGroupInfoRepository? _instance;

  static UnsupportedGroupInfoRepository instance() {
    return _instance ??= UnsupportedGroupInfoRepository._();
  }

  @override
  Future<GroupInfoPage> loadPage({
    required int chatId,
    required int offset,
  }) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<OwnGroupRights> loadOwnRights({required int chatId}) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<void> applyAdminAction({
    required int chatId,
    required int userId,
    required GroupAdminAction action,
    String customTitle = '',
  }) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<void> setSlowMode({required int chatId, required int seconds}) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<void> setDescription({
    required int chatId,
    required String description,
  }) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<List<JoinRequestEntry>> joinRequests({
    required int chatId,
    String query = '',
  }) async {
    throw UnsupportedError('Group info is not available here.');
  }

  @override
  Future<void> processJoinRequest({
    required int chatId,
    required int userId,
    required bool approve,
  }) async {
    throw UnsupportedError('Group info is not available here.');
  }
}
