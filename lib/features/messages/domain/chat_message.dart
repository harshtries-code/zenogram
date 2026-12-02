import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:zenogram/core/telegram/message_call.dart';
import 'package:zenogram/features/messages/domain/link_preview.dart';
import 'package:zenogram/features/messages/domain/message_entity.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';
import 'package:zenogram/features/messages/domain/message_reaction.dart';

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
  poll,
  contact,
  location,
  call,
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
    this.minithumbnailBytes,
    this.replyToMessageId,
    this.replyPreview,
    this.forwardDate,
    this.isPending = false,
    this.linkPreview,
    this.entities = const [],
    this.poll,
    this.reactions = const [],
    this.viewCount = 0,
    this.contactName,
    this.contactPhone,
    this.contactUserId,
    this.latitude,
    this.longitude,
    this.call,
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

  /// Decoded TDLib minithumbnail (tiny blurred preview) for video/animation.
  final Uint8List? minithumbnailBytes;
  final int? replyToMessageId;
  final String? replyPreview;
  final int? forwardDate;
  final bool isPending;
  final LinkPreviewData? linkPreview;
  final List<MessageEntity> entities;
  final PollData? poll;
  final List<MessageReactionData> reactions;
  final int viewCount;
  final String? contactName;
  final String? contactPhone;
  final int? contactUserId;
  final double? latitude;
  final double? longitude;
  final CallContent? call;

  bool get isService => kind == ChatMessageKind.service;
  bool get isCall => kind == ChatMessageKind.call;
  bool get hasPhoto => kind == ChatMessageKind.photo;
  bool get hasVideo => kind == ChatMessageKind.video;
  bool get hasVideoNote => kind == ChatMessageKind.videoNote;
  bool get hasMedia =>
      kind == ChatMessageKind.photo ||
      kind == ChatMessageKind.video ||
      kind == ChatMessageKind.videoNote ||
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
    Uint8List? minithumbnailBytes,
    int? replyToMessageId,
    String? replyPreview,
    int? forwardDate,
    bool? isPending,
    LinkPreviewData? linkPreview,
    List<MessageEntity>? entities,
    PollData? poll,
    List<MessageReactionData>? reactions,
    int? viewCount,
    String? contactName,
    String? contactPhone,
    int? contactUserId,
    double? latitude,
    double? longitude,
    CallContent? call,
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
      minithumbnailBytes: minithumbnailBytes ?? this.minithumbnailBytes,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyPreview: replyPreview ?? this.replyPreview,
      forwardDate: forwardDate ?? this.forwardDate,
      isPending: isPending ?? this.isPending,
      linkPreview: linkPreview ?? this.linkPreview,
      entities: entities ?? this.entities,
      poll: poll ?? this.poll,
      reactions: reactions ?? this.reactions,
      viewCount: viewCount ?? this.viewCount,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      contactUserId: contactUserId ?? this.contactUserId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      call: call ?? this.call,
    );
  }
}
