import 'package:flutter/foundation.dart';

/// One group/channel member row.
@immutable
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.displayName,
    required this.roleLabel,
  });

  final int userId;
  final String displayName;

  /// Owner, Admin, Restricted, Banned, or empty for plain members.
  final String roleLabel;
}

/// Which group flavor a chat id resolved to.
enum GroupFlavor { supergroup, basicGroup }

/// Resolves a `getChat` response to its group flavor and id.
///
/// Returns null for non-group chats.
({GroupFlavor flavor, int id, bool isChannel})? parseGroupIdentity(
  Map<String, dynamic>? response,
) {
  final type = response?['type'] as Map<String, dynamic>?;
  switch (type?['@type'] as String?) {
    case 'chatTypeSupergroup':
      final id = type?['supergroup_id'] as int?;
      if (id == null) {
        return null;
      }
      return (
        flavor: GroupFlavor.supergroup,
        id: id,
        isChannel: type?['is_channel'] as bool? ?? false,
      );
    case 'chatTypeBasicGroup':
      final id = type?['basic_group_id'] as int?;
      if (id == null) {
        return null;
      }
      return (flavor: GroupFlavor.basicGroup, id: id, isChannel: false);
    default:
      return null;
  }
}

/// Extracts member user ids with role labels from `chatMembers` entries
/// (supergroups) or `basicGroupFullInfo.members`.
List<({int userId, String roleLabel})> parseMemberEntries(
  List<dynamic>? entries,
) {
  if (entries == null) {
    return const [];
  }
  final members = <({int userId, String roleLabel})>[];
  for (final raw in entries.whereType<Map<String, dynamic>>()) {
    final memberId = raw['member_id'] as Map<String, dynamic>?;
    final userId = memberId?['user_id'] as int?;
    if ((memberId?['@type'] as String?) != 'messageSenderUser' ||
        userId == null) {
      continue;
    }
    final status = raw['status'] as Map<String, dynamic>?;
    members.add((userId: userId, roleLabel: _roleLabel(status)));
  }
  return members;
}

String _roleLabel(Map<String, dynamic>? status) {
  return switch (status?['@type'] as String?) {
    'chatMemberStatusCreator' => 'Owner',
    'chatMemberStatusAdministrator' => 'Admin',
    'chatMemberStatusRestricted' => 'Restricted',
    'chatMemberStatusBanned' => 'Banned',
    _ => '',
  };
}

/// Admin actions the group info screen can apply to a member.
enum GroupAdminAction { promote, dismiss, ban, unban }

/// Slow-mode delays Telegram accepts, in seconds.
const List<int> slowModeOptions = [0, 10, 30, 60, 300, 900, 3600];

/// Human label for a slow-mode delay, e.g. `Off`, `30s`, `5m`, `1h`.
String formatSlowMode(int seconds) {
  if (seconds <= 0) {
    return 'Off';
  }
  if (seconds < 60) {
    return '${seconds}s';
  }
  if (seconds < 3600) {
    final minutes = seconds ~/ 60;
    return '${minutes}m';
  }
  final hours = seconds ~/ 3600;
  return '${hours}h';
}

/// What the current user is allowed to do with other members.
@immutable
class OwnGroupRights {
  const OwnGroupRights({
    required this.ownUserId,
    required this.isOwner,
    required this.canPromote,
    required this.canRestrict,
    this.canChangeInfo = false,
    this.canInviteUsers = false,
  });

  const OwnGroupRights.none({required this.ownUserId})
    : isOwner = false,
      canPromote = false,
      canRestrict = false,
      canChangeInfo = false,
      canInviteUsers = false;

  final int ownUserId;
  final bool isOwner;
  final bool canPromote;
  final bool canRestrict;
  final bool canChangeInfo;
  final bool canInviteUsers;

  bool get canManageAnyone => isOwner || canPromote || canRestrict;
}

/// Parses a `getChatMember` status into the current user's management rights.
OwnGroupRights parseOwnRights({
  required int ownUserId,
  required Map<String, dynamic>? status,
}) {
  switch (status?['@type'] as String?) {
    case 'chatMemberStatusCreator':
      return OwnGroupRights(
        ownUserId: ownUserId,
        isOwner: true,
        canPromote: true,
        canRestrict: true,
        canChangeInfo: true,
        canInviteUsers: true,
      );
    case 'chatMemberStatusAdministrator':
      final rights =
          (status?['rights'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{};
      return OwnGroupRights(
        ownUserId: ownUserId,
        isOwner: false,
        canPromote: rights['can_promote_members'] as bool? ?? false,
        canRestrict: rights['can_restrict_members'] as bool? ?? false,
        canChangeInfo: rights['can_change_info'] as bool? ?? false,
        canInviteUsers: rights['can_invite_users'] as bool? ?? false,
      );
    default:
      return OwnGroupRights.none(ownUserId: ownUserId);
  }
}

/// Builds the `status` argument for `setChatMemberStatus`.
///
/// Promote grants the full admin right set (Telegram's default when adding an
/// administrator); granular per-right editing is intentionally out of scope.
Map<String, dynamic> buildMemberStatus(
  GroupAdminAction action, {
  String customTitle = '',
}) {
  switch (action) {
    case GroupAdminAction.promote:
      final title = customTitle.trim();
      return {
        '@type': 'chatMemberStatusAdministrator',
        'custom_title': title.length > 16 ? title.substring(0, 16) : title,
        'can_be_edited': false,
        'rights': const {
          'can_manage_chat': true,
          'can_change_info': true,
          'can_post_messages': true,
          'can_edit_messages': true,
          'can_delete_messages': true,
          'can_invite_users': true,
          'can_restrict_members': true,
          'can_pin_messages': true,
          'can_manage_topics': true,
          'can_promote_members': true,
          'can_manage_video_chats': true,
          'can_post_stories': true,
          'can_edit_stories': true,
          'can_delete_stories': true,
          'is_anonymous': false,
        },
      };
    case GroupAdminAction.dismiss:
    case GroupAdminAction.unban:
      return const {'@type': 'chatMemberStatusMember'};
    case GroupAdminAction.ban:
      return const {'@type': 'chatMemberStatusBanned', 'banned_until_date': 0};
  }
}
