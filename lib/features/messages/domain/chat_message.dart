import 'package:flutter/foundation.dart';

enum ChatMessageKind {
  text,
  photo,
  video,
  document,
  audio,
  voiceNote,
  videoNote,
  sticker,
  animation,
  service,
  unsupported,
}

@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.text,
    required this.date,
    required this.isOutgoing,
    required this.kind,
    required this.canDeleteForSelf,
    required this.canDeleteForAll,
    required this.canEdit,
    required this.canForward,
    this.mediaFileId,
    this.mediaLocalPath,
    this.mediaFileName,
    this.mediaDurationSeconds,
    this.replyToMessageId,
    this.replyPreview,
  });

  final int id;
  final int chatId;
  final int senderId;
  final String text;
  final int date;
  final bool isOutgoing;
  final ChatMessageKind kind;
  final bool canDeleteForSelf;
  final bool canDeleteForAll;
  final bool canEdit;
  final bool canForward;
  final int? mediaFileId;
  final String? mediaLocalPath;
  final String? mediaFileName;
  final int? mediaDurationSeconds;
  final int? replyToMessageId;
  final String? replyPreview;

  bool get isService => kind == ChatMessageKind.service;
  bool get hasPhoto => kind == ChatMessageKind.photo;
  bool get hasVideo => kind == ChatMessageKind.video;
  bool get hasMedia =>
      kind == ChatMessageKind.photo ||
      kind == ChatMessageKind.video ||
      kind == ChatMessageKind.document ||
      kind == ChatMessageKind.animation;

  ChatMessage copyWith({
    int? id,
    int? chatId,
    int? senderId,
    String? text,
    int? date,
    bool? isOutgoing,
    ChatMessageKind? kind,
    bool? canDeleteForSelf,
    bool? canDeleteForAll,
    bool? canEdit,
    bool? canForward,
    int? mediaFileId,
    String? mediaLocalPath,
    String? mediaFileName,
    int? mediaDurationSeconds,
    int? replyToMessageId,
    String? replyPreview,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      text: text ?? this.text,
      date: date ?? this.date,
      isOutgoing: isOutgoing ?? this.isOutgoing,
      kind: kind ?? this.kind,
      canDeleteForSelf: canDeleteForSelf ?? this.canDeleteForSelf,
      canDeleteForAll: canDeleteForAll ?? this.canDeleteForAll,
      canEdit: canEdit ?? this.canEdit,
      canForward: canForward ?? this.canForward,
      mediaFileId: mediaFileId ?? this.mediaFileId,
      mediaLocalPath: mediaLocalPath ?? this.mediaLocalPath,
      mediaFileName: mediaFileName ?? this.mediaFileName,
      mediaDurationSeconds: mediaDurationSeconds ?? this.mediaDurationSeconds,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyPreview: replyPreview ?? this.replyPreview,
    );
  }
}
