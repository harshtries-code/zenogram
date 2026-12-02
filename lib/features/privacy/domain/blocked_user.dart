import 'package:flutter/foundation.dart';

/// One entry of the account blocklist.
@immutable
class BlockedUser {
  const BlockedUser({required this.userId, required this.displayName});

  final int userId;
  final String displayName;
}

/// Extracts blocked user ids from a `getBlockedMessageSenders` page.
///
/// Only user senders qualify; chat senders cannot be shown or managed
/// by the blocklist screen.
List<int> parseBlockedUserIds(Map<String, dynamic>? response) {
  final senders = response?['senders'];
  if (senders is! List) {
    return const [];
  }
  final ids = <int>[];
  for (final sender in senders.whereType<Map<String, dynamic>>()) {
    if ((sender['@type'] as String?) != 'messageSenderUser') {
      continue;
    }
    final userId = sender['user_id'] as int?;
    if (userId != null) {
      ids.add(userId);
    }
  }
  return ids;
}

/// Builds a display name from a TDLib `user` object.
String displayNameForUser(Map<String, dynamic>? user) {
  final first = (user?['first_name'] as String?)?.trim() ?? '';
  final last = (user?['last_name'] as String?)?.trim() ?? '';
  final full = '$first $last'.trim();
  if (full.isNotEmpty) {
    return full;
  }
  final username = (user?['username'] as String?)?.trim() ?? '';
  if (username.isNotEmpty) {
    return '@$username';
  }
  final phone = (user?['phone_number'] as String?)?.trim() ?? '';
  if (phone.isNotEmpty) {
    return phone;
  }
  return 'Telegram user';
}
