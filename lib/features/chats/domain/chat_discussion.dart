/// Extracts the discussion-group chat id from a
/// `getSupergroupFullInfo` response.
///
/// Returns null for missing, zero, or negative ids (no linked group).
int? parseDiscussionChatId(Map<String, dynamic>? fullInfo) {
  final linked = fullInfo?['linked_chat_id'] as int?;
  if (linked == null || linked >= 0) {
    return null;
  }
  return linked;
}

/// Extracts the last message id from a `getChat` response.
///
/// Returns null when the chat has no messages.
int? lastMessageIdFromChat(Map<String, dynamic>? chat) {
  final last = chat?['last_message'];
  if (last is! Map) {
    return null;
  }
  final id = last['id'] as int?;
  if (id == null || id <= 0) {
    return null;
  }
  return id;
}
