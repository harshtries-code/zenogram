import 'package:flutter/foundation.dart';

@immutable
class ChatDraft {
  const ChatDraft({
    required this.chatId,
    required this.text,
    this.replyToMessageId,
  });

  final int chatId;
  final String text;
  final int? replyToMessageId;

  bool get isEmpty => text.trim().isEmpty;

  ChatDraft copyWith({
    int? chatId,
    String? text,
    int? replyToMessageId,
  }) {
    return ChatDraft(
      chatId: chatId ?? this.chatId,
      text: text ?? this.text,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
    );
  }
}
