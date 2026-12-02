import 'package:zenogram/core/telegram/telegram_client.dart';

/// Whether the "also delete for the other side" option applies.
///
/// TDLib's `revoke` flag on `deleteChatHistory` only takes effect for
/// private and bot chats; offering it elsewhere would silently do nothing.
bool supportsHistoryRevoke(TelegramConversationType type) {
  return type == TelegramConversationType.privateChat ||
      type == TelegramConversationType.bot;
}

/// Whether removing this chat type means leaving it.
///
/// Groups and channels must be left via `leaveChat`; passing them to
/// `deleteChatHistory` with `remove_from_chat_list` fails.
bool shouldLeaveOnDelete(TelegramConversationType type) {
  return type == TelegramConversationType.group ||
      type == TelegramConversationType.channel;
}

/// Builds a `deleteChatHistory` request.
///
/// [removeFromChatList] distinguishes "delete chat" (true) from
/// "clear history" (false).
Map<String, dynamic> buildDeleteChatHistoryRequest({
  required int chatId,
  required bool removeFromChatList,
  required bool revoke,
}) {
  return {
    '@type': 'deleteChatHistory',
    'chat_id': chatId,
    'remove_from_chat_list': removeFromChatList,
    'revoke': revoke,
  };
}
