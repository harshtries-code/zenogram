import 'package:flutter/foundation.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';

/// One Telegram contact.
@immutable
class ContactEntry {
  const ContactEntry({
    required this.userId,
    required this.displayName,
    required this.phone,
    required this.isBot,
  });

  final int userId;
  final String displayName;
  final String phone;
  final bool isBot;
}

/// Parses a `getUser` response into a contact entry.
///
/// Returns null when the response is an error or lacks an id.
ContactEntry? parseContactEntry(Map<String, dynamic>? user) {
  if (user == null || user['@type'] == 'error') {
    return null;
  }
  final userId = user['id'] as int?;
  if (userId == null) {
    return null;
  }
  return ContactEntry(
    userId: userId,
    displayName: displayNameForUser(user),
    phone: (user['phone_number'] as String?)?.trim() ?? '',
    isBot: (user['type'] as Map<String, dynamic>?)?['@type'] == 'userTypeBot',
  );
}
