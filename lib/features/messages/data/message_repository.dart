import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';

enum MessageSearchFilter {
  any,
  media,
  files,
}

enum AttachmentSendKind {
  image,
  video,
  document,
}

abstract class MessageRepository {
  Stream<List<ChatMessage>> watchMessages(int chatId);
  List<ChatMessage> currentMessages(int chatId);
  Stream<ChatDraft?> watchDraft(int chatId);
  ChatDraft? currentDraft(int chatId);
  Future<void> openChat(int chatId);
  Future<void> closeChat(int chatId);
  Future<void> loadInitialMessages(int chatId);
  Future<void> loadOlderMessages(int chatId, {required int fromMessageId});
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
  });
  Future<void> sendAttachment({
    required int chatId,
    required String filePath,
    required AttachmentSendKind kind,
    int? replyToMessageId,
    String? caption,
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
  Future<void> forwardMessage({
    required int fromChatId,
    required int toChatId,
    required int messageId,
  });
  Future<void> downloadMedia(ChatMessage message);
}
