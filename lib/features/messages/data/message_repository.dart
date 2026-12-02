import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/attachment_content.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';
import 'package:zenogram/features/messages/domain/poll_composer.dart';
import 'package:zenogram/features/messages/domain/reaction_choice.dart';

export 'package:zenogram/features/messages/domain/attachment_content.dart'
    show AttachmentSendKind;

enum MessageSearchFilter { any, media, files }

abstract class MessageRepository {
  Stream<List<ChatMessage>> watchMessages(int chatId);
  Stream<String> watchSendErrors();
  List<ChatMessage> currentMessages(int chatId);
  Stream<ChatDraft?> watchDraft(int chatId);
  ChatDraft? currentDraft(int chatId);
  Future<void> openChat(int chatId);
  Future<void> closeChat(int chatId);
  Future<void> loadInitialMessages(int chatId);
  Future<List<ChatMessage>> loadOlderMessages(
    int chatId, {
    required int fromMessageId,
  });
  Future<List<ChatMessage>> loadMessagesAround(int chatId, int messageId);
  Future<List<ChatMessage>> searchMessages({
    int? chatId,
    required String query,
    MessageSearchFilter filter = MessageSearchFilter.any,
  });
  Future<ChatMessage?> loadPinnedMessage(int chatId);
  Future<ChatDraft?> loadDraft(int chatId);
  Future<void> saveDraft({
    required int chatId,
    required String text,
    int? replyToMessageId,
  });
  Future<void> clearDraft(int chatId);
  Future<void> sendTextMessage({
    required int chatId,
    required String text,
    int? replyToMessageId,
    DateTime? scheduledAt,
  });
  Future<void> sendStickerMessage({
    required int chatId,
    required int stickerFileId,
    required int width,
    required int height,
    required String emoji,
  });
  Future<void> sendPollMessage({required int chatId, required PollDraft draft});
  Future<void> stopPoll({required int chatId, required int messageId});

  /// Resolves a channel's linked discussion group, or null when none.
  Future<ChatSummary?> discussionChatFor(int chatId);

  /// Lists voters for one poll option (public polls only).
  Future<ResolvedPollVoters> pollVoters({
    required int chatId,
    required int messageId,
    required int optionId,
  });
  Future<int> loadAutoDeleteSeconds(int chatId);
  Future<void> setAutoDeleteSeconds({
    required int chatId,
    required int seconds,
  });
  Future<List<ChatMessage>> loadScheduledMessages(int chatId);
  Future<void> deleteScheduledMessage({
    required int chatId,
    required int messageId,
  });
  Future<void> editScheduledMessage({
    required int chatId,
    required int messageId,
    required String text,
  });

  /// Moves a scheduled message to [sendAt], or sends it immediately
  /// when [sendAt] is null.
  Future<void> rescheduleMessage({
    required int chatId,
    required int messageId,
    DateTime? sendAt,
  });
  Future<void> sendAttachment({
    required int chatId,
    required String filePath,
    required AttachmentSendKind kind,
    int? replyToMessageId,
    String? caption,
  });
  Future<void> sendContactMessage({
    required int chatId,
    required String phoneNumber,
    required String firstName,
    String lastName = '',
    int? replyToMessageId,
  });
  Future<void> editTextMessage({
    required int chatId,
    required int messageId,
    required String text,
  });
  Future<void> deleteMessage({
    required int chatId,
    required int messageId,
    required bool revoke,
  });
  Future<void> deleteMessages({
    required int chatId,
    required List<int> messageIds,
    required bool revoke,
  });
  Future<void> forwardMessage({
    required int fromChatId,
    required int toChatId,
    required int messageId,
  });
  Future<void> forwardMessages({
    required int fromChatId,
    required int toChatId,
    required List<int> messageIds,
  });
  Future<void> downloadMedia(ChatMessage message);
  Future<String> downloadMediaAndWait(ChatMessage message);
  Future<String> loadChatSubtitle(int chatId);
  int lastReadOutboxId(int chatId);
  Stream<String?> watchTypingText(int chatId);
  Future<void> sendTypingAction(int chatId, {required bool typing});
  Future<void> voteInPoll({
    required int chatId,
    required int messageId,
    required List<int> optionIds,
  });
  Future<void> toggleReaction({
    required int chatId,
    required int messageId,
    required ReactionChoice reaction,
    required bool activeNow,
  });
  Future<List<ReactionChoice>> getAvailableReactions({
    required int chatId,
    required int messageId,
  });
  Future<Map<int, String>> getCustomEmojiPaths(List<int> customEmojiIds);
  String? cachedSenderName(int userId);
  Future<void> clearChatHistory(int chatId, {bool revoke = false});
  Future<void> deleteChat(int chatId, {bool revoke = false});
  Future<void> leaveChat(int chatId);
  Future<void> setUserBlocked(int userId, bool blocked);
  Future<bool> isUserBlocked(int userId);
  Future<String> translateMessageText({
    required int chatId,
    required int messageId,
    required String toLanguageCode,
  });
}
