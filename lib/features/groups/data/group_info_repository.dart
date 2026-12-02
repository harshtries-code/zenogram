import 'package:zenogram/features/groups/domain/group_info.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';

/// One page of a group info screen.
class GroupInfoPage {
  const GroupInfoPage({
    required this.description,
    required this.memberCount,
    required this.isChannel,
    required this.members,
    required this.totalMembers,
    required this.hasMore,
    this.slowModeDelaySeconds = 0,
    this.supportsSlowMode = false,
  });

  final String description;
  final int memberCount;
  final bool isChannel;
  final List<GroupMember> members;
  final int totalMembers;
  final bool hasMore;

  /// Current slow-mode delay; meaningful only when [supportsSlowMode].
  final int slowModeDelaySeconds;
  final bool supportsSlowMode;
}

abstract class GroupInfoRepository {
  Future<GroupInfoPage> loadPage({required int chatId, required int offset});

  Future<OwnGroupRights> loadOwnRights({required int chatId});

  Future<void> applyAdminAction({
    required int chatId,
    required int userId,
    required GroupAdminAction action,
    String customTitle,
  });

  Future<void> setSlowMode({required int chatId, required int seconds});

  Future<void> setDescription({
    required int chatId,
    required String description,
  });

  Future<List<JoinRequestEntry>> joinRequests({
    required int chatId,
    String query,
  });

  Future<void> processJoinRequest({
    required int chatId,
    required int userId,
    required bool approve,
  });
}
