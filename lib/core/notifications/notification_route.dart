import 'package:flutter/foundation.dart';

/// Where a tapped notification should navigate.
@immutable
class NotificationRoute {
  const NotificationRoute.chat(this.chatId) : transferId = null;

  const NotificationRoute.transfer(this.transferId) : chatId = null;

  final int? chatId;
  final String? transferId;

  bool get isChat => chatId != null;
}

/// Parses `chat:<id>` and `transfer:<id>` notification payloads.
NotificationRoute? parseNotificationRoute(String? payload) {
  if (payload == null || payload.isEmpty) {
    return null;
  }
  final separator = payload.indexOf(':');
  if (separator <= 0) {
    return null;
  }
  final kind = payload.substring(0, separator);
  final value = payload.substring(separator + 1);
  if (value.isEmpty) {
    return null;
  }
  switch (kind) {
    case 'chat':
      final chatId = int.tryParse(value);
      if (chatId == null) {
        return null;
      }
      return NotificationRoute.chat(chatId);
    case 'transfer':
      return NotificationRoute.transfer(value);
    default:
      return null;
  }
}
