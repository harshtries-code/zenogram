import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:zenogram/core/collections/bounded_cache.dart';
import 'package:zenogram/core/notifications/zenogram_notifications.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_discussion.dart';
import 'package:zenogram/features/chats/domain/chat_history.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/chats/domain/chat_invite.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/core/telegram/message_call.dart';
import 'package:zenogram/features/messages/domain/attachment_content.dart';
import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/messages/domain/link_preview.dart';
import 'package:zenogram/features/messages/domain/auto_delete_timer.dart';
import 'package:zenogram/features/messages/domain/message_entity.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';
import 'package:zenogram/features/messages/domain/poll_composer.dart';
import 'package:zenogram/features/messages/domain/video_note_content.dart';
import 'package:zenogram/features/messages/domain/message_reaction.dart';
import 'package:zenogram/features/messages/domain/message_scheduling.dart';
import 'package:zenogram/features/messages/domain/message_translation.dart';
import 'package:zenogram/features/messages/domain/reaction_choice.dart';
import 'package:zenogram/features/messages/domain/typing_text.dart';

class TelegramMessageRepository implements MessageRepository {
  TelegramMessageRepository._({required TdlibBridge bridge})
    : _bridge = bridge {
    _updatesSubscription = _bridge.updates.listen(_handleUpdate);
    TelegramServiceLocator.instance.runtime.addListener(_handleRuntimeChanged);
  }

  static MessageRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedMessageRepository.instance();
    }
    return _instance ??= TelegramMessageRepository._(bridge: bridge);
  }

  static TelegramMessageRepository? _instance;

  final TdlibBridge _bridge;

  /// Recently opened threads and drafts. Bounded: reopening an evicted
  /// chat reloads from TDLib, so the cap only trades memory for refetch.
  final BoundedCache<int, _ThreadState> _threads = BoundedCache(
    25,
    onEvict: (state) => state.controller.close(),
  );
  final BoundedCache<int, _DraftState> _drafts = BoundedCache(
    25,
    onEvict: (state) => state.controller.close(),
  );
  final Set<int> _openChatIds = {};
  final Map<int, int> _lastReadOutbox = {};
  final Map<int, Map<int, _TypingSender>> _typingSenders = {};
  final Map<int, StreamController<String?>> _typingControllers = {};
  final Map<int, Timer?> _typingTimers = {};
  final Map<int, DateTime> _lastTypingSent = {};
  final Map<int, _CachedName> _senderNames = {};
  final Map<int, Completer<String>> _pendingDownloads = {};
  final StreamController<String> _sendErrorsController =
      StreamController<String>.broadcast();
  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;

  @override
  Stream<String> watchSendErrors() => _sendErrorsController.stream;

  @override
  Stream<List<ChatMessage>> watchMessages(int chatId) async* {
    final state = _thread(chatId);
    yield state.messages;
    yield* state.controller.stream;
  }

  @override
  List<ChatMessage> currentMessages(int chatId) => _thread(chatId).messages;

  @override
  Stream<ChatDraft?> watchDraft(int chatId) async* {
    final state = _draft(chatId);
    yield state.draft;
    yield* state.controller.stream;
  }

  @override
  Stream<String?> watchTypingText(int chatId) async* {
    yield _typingTextFor(chatId);
    yield* _typingController(chatId).stream;
  }

  @override
  Future<void> sendTypingAction(int chatId, {required bool typing}) async {
    final now = DateTime.now();
    if (typing) {
      final last = _lastTypingSent[chatId];
      if (last != null && now.difference(last) < const Duration(seconds: 4)) {
        return;
      }
      _lastTypingSent[chatId] = now;
    } else {
      _lastTypingSent.remove(chatId);
    }
    try {
      _bridge.send({
        '@type': 'sendChatAction',
        'chat_id': chatId,
        'message_thread_id': 0,
        'business_connection_id': '',
        'action': typing ? {'@type': 'chatActionTyping'} : null,
      });
    } catch (_) {}
  }

  String? _typingTextFor(int chatId) {
    final senders = _typingSenders[chatId];
    if (senders == null || senders.isEmpty) {
      return null;
    }
    final now = DateTime.now();
    final names = [
      for (final entry in senders.values)
        if (!entry.expiresAt.isBefore(now)) entry.name,
    ];
    if (names.isEmpty) {
      return null;
    }
    return typingText(names);
  }

  StreamController<String?> _typingController(int chatId) {
    return _typingControllers.putIfAbsent(
      chatId,
      () => StreamController<String?>.broadcast(),
    );
  }

  void _emitTypingText(int chatId) {
    final senders = _typingSenders[chatId];
    final now = DateTime.now();
    senders?.removeWhere((_, entry) => entry.expiresAt.isBefore(now));
    if (senders != null && senders.isEmpty) {
      _typingSenders.remove(chatId);
    }
    _typingController(chatId).add(_typingTextFor(chatId));
  }

  Future<void> _handleChatAction(Map<String, dynamic> update) async {
    final chatId = update['chat_id'] as int?;
    final action = update['action'] as Map<String, dynamic>?;
    final sender = update['sender_id'] as Map<String, dynamic>?;
    if (chatId == null || action == null || sender == null) {
      return;
    }
    final actionType = action['@type'] as String?;
    final senders = _typingSenders.putIfAbsent(chatId, () => {});
    if (actionType == null || actionType == 'chatActionCancel') {
      senders.remove(_senderKey(sender));
    } else {
      final name = await _resolveSenderName(sender);
      senders[_senderKey(sender)] = _TypingSender(
        name: name,
        expiresAt: DateTime.now().add(const Duration(seconds: 6)),
      );
    }
    _emitTypingText(chatId);
    _typingTimers[chatId]?.cancel();
    _typingTimers[chatId] = Timer(
      const Duration(seconds: 6),
      () => _emitTypingText(chatId),
    );
  }

  int _senderKey(Map<String, dynamic> sender) {
    if ((sender['@type'] as String?) == 'messageSenderUser') {
      return sender['user_id'] as int? ?? 0;
    }
    return -(sender['chat_id'] as int? ?? 0);
  }

  Future<String> _resolveSenderName(Map<String, dynamic> sender) async {
    if ((sender['@type'] as String?) != 'messageSenderUser') {
      return 'Someone';
    }
    final userId = sender['user_id'] as int?;
    if (userId == null) {
      return 'Someone';
    }
    final cached = _senderNames[userId];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(minutes: 5)) {
      return cached.name;
    }
    try {
      final user = await _bridge.request({
        '@type': 'getUser',
        'user_id': userId,
      });
      if (user['@type'] != 'error') {
        final name = (user['first_name'] as String?)?.trim();
        if (name != null && name.isNotEmpty) {
          _senderNames[userId] = _CachedName(
            name: name,
            fetchedAt: DateTime.now(),
          );
          return name;
        }
      }
    } catch (_) {}
    return 'Someone';
  }

  @override
  ChatDraft? currentDraft(int chatId) => _draft(chatId).draft;

  @override
  Future<void> openChat(int chatId) async {
    _openChatIds.add(chatId);
    _bridge.send({'@type': 'openChat', 'chat_id': chatId});
  }

  @override
  Future<void> closeChat(int chatId) async {
    _openChatIds.remove(chatId);
    _bridge.send({'@type': 'closeChat', 'chat_id': chatId});
  }

  @override
  Future<void> loadInitialMessages(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getChatHistory',
      'chat_id': chatId,
      'from_message_id': 0,
      'offset': 0,
      'limit': 50,
      'only_local': false,
    });
    _throwIfError(response);
    _applyHistory(chatId, response);
    _markLatestAsRead(chatId);
  }

  @override
  Future<List<ChatMessage>> loadOlderMessages(
    int chatId, {
    required int fromMessageId,
  }) async {
    final response = await _bridge.request({
      '@type': 'getChatHistory',
      'chat_id': chatId,
      'from_message_id': fromMessageId,
      'offset': 0,
      'limit': 50,
      'only_local': false,
    });
    _throwIfError(response);
    return _applyHistory(chatId, response);
  }

  @override
  Future<List<ChatMessage>> loadMessagesAround(
    int chatId,
    int messageId,
  ) async {
    final response = await _bridge.request({
      '@type': 'getChatHistory',
      'chat_id': chatId,
      'from_message_id': messageId,
      'offset': -25,
      'limit': 50,
      'only_local': false,
    });
    _throwIfError(response);
    return _applyHistory(chatId, response);
  }

  @override
  Future<List<ChatMessage>> searchMessages({
    int? chatId,
    required String query,
    MessageSearchFilter filter = MessageSearchFilter.any,
  }) async {
    final normalized = query.trim();
    if (normalized.isEmpty) {
      return const [];
    }

    final response = chatId == null
        ? await _bridge.request({
            '@type': 'searchMessages',
            'chat_list': null,
            'only_in_channels': false,
            'query': normalized,
            'offset': '',
            'limit': 50,
            'filter': _searchFilterJson(filter),
            'min_date': 0,
            'max_date': 0,
          })
        : await _bridge.request({
            '@type': 'searchChatMessages',
            'chat_id': chatId,
            'query': normalized,
            'sender_id': null,
            'from_message_id': 0,
            'offset': 0,
            'limit': 50,
            'filter': _searchFilterJson(filter),
            'message_thread_id': 0,
            'saved_messages_topic_id': 0,
          });

    _throwIfError(response);
    return _messagesFromResponse(response);
  }

  @override
  Future<ChatMessage?> loadPinnedMessage(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getChatPinnedMessage',
      'chat_id': chatId,
    });
    if (response['@type'] == 'error') {
      final code = response['code'] as int? ?? 0;
      if (code == 404) {
        return null;
      }
      _throwIfError(response);
    }
    final message = _parseMessage(response);
    if (message != null) {
      _upsertMessage(chatId, message);
    }
    return message;
  }

  @override
  Future<ChatDraft?> loadDraft(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getChat',
      'chat_id': chatId,
    });
    _throwIfError(response);
    final draft = _parseDraft(
      chatId,
      response['draft_message'] as Map<String, dynamic>?,
    );
    _setDraft(chatId, draft);
    return draft;
  }

  @override
  Future<void> saveDraft({
    required int chatId,
    required String text,
    int? replyToMessageId,
  }) async {
    if (text.trim().isEmpty) {
      await clearDraft(chatId);
      return;
    }

    final response = await _bridge.request({
      '@type': 'setChatDraftMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'draft_message': {
        '@type': 'draftMessage',
        'reply_to': replyToMessageId == null
            ? null
            : {
                '@type': 'inputMessageReplyToMessage',
                'message_id': replyToMessageId,
                'quote': null,
              },
        'date': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'input_message_text': {
          '@type': 'inputMessageText',
          'text': {'@type': 'formattedText', 'text': text},
          'link_preview_options': null,
          'clear_draft': false,
        },
        'effect_id': 0,
      },
    });
    _throwIfError(response);
    _setDraft(
      chatId,
      ChatDraft(chatId: chatId, text: text, replyToMessageId: replyToMessageId),
      localWrite: true,
    );
  }

  @override
  Future<void> clearDraft(int chatId) async {
    final response = await _bridge.request({
      '@type': 'setChatDraftMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'draft_message': null,
    });
    _throwIfError(response);
    _setDraft(chatId, null, localWrite: true);
  }

  @override
  Future<void> sendTextMessage({
    required int chatId,
    required String text,
    int? replyToMessageId,
    DateTime? scheduledAt,
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'reply_to': _replyToJson(replyToMessageId),
      'options': schedulingOptionsJson(scheduledAt),
      'input_message_content': {
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text},
        'link_preview_options': null,
        'clear_draft': true,
      },
    });
    _throwIfError(response);
    if (scheduledAt == null) {
      _upsertMessage(chatId, _parseMessage(response));
    }
    _setDraft(chatId, null, localWrite: true);
  }

  @override
  Future<void> sendStickerMessage({
    required int chatId,
    required int stickerFileId,
    required int width,
    required int height,
    required String emoji,
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'input_message_content': {
        '@type': 'inputMessageSticker',
        'sticker': {'@type': 'inputFileId', 'id': stickerFileId},
        'width': width,
        'height': height,
        'emoji': emoji,
      },
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
  }

  @override
  Future<void> sendPollMessage({
    required int chatId,
    required PollDraft draft,
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'input_message_content': draft.toInputJson(),
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
  }

  @override
  Future<int> loadAutoDeleteSeconds(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getChat',
      'chat_id': chatId,
    });
    _throwIfError(response);
    return parseAutoDeleteSeconds(response);
  }

  @override
  Future<void> setAutoDeleteSeconds({
    required int chatId,
    required int seconds,
  }) async {
    final response = await _bridge.request({
      '@type': 'setChatMessageAutoDeleteTime',
      'chat_id': chatId,
      'message_auto_delete_time': seconds,
    });
    _throwIfError(response);
  }

  @override
  Future<List<ChatMessage>> loadScheduledMessages(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getChatScheduledMessages',
      'chat_id': chatId,
    });
    _throwIfError(response);
    final raw = response['messages'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(_parseMessage)
        .whereType<ChatMessage>()
        .toList(growable: false);
  }

  @override
  Future<void> deleteScheduledMessage({
    required int chatId,
    required int messageId,
  }) async {
    final response = await _bridge.request({
      '@type': 'deleteMessages',
      'chat_id': chatId,
      'message_ids': [messageId],
      'revoke': false,
    });
    _throwIfError(response);
  }

  @override
  Future<void> editScheduledMessage({
    required int chatId,
    required int messageId,
    required String text,
  }) async {
    final response = await _bridge.request({
      '@type': 'editMessageText',
      'chat_id': chatId,
      'message_id': messageId,
      'input_message_content': {
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text},
        'link_preview_options': null,
        'clear_draft': false,
      },
    });
    _throwIfError(response);
  }

  @override
  Future<void> rescheduleMessage({
    required int chatId,
    required int messageId,
    DateTime? sendAt,
  }) async {
    final response = await _bridge.request({
      '@type': 'editMessageSchedulingState',
      'chat_id': chatId,
      'message_id': messageId,
      'scheduling_state': rescheduleStateJson(sendAt),
    });
    _throwIfError(response);
  }

  @override
  Future<void> sendAttachment({
    required int chatId,
    required String filePath,
    required AttachmentSendKind kind,
    int? replyToMessageId,
    String? caption,
  }) async {
    final normalizedCaption = caption?.trim();
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'reply_to': _replyToJson(replyToMessageId),
      'input_message_content': _attachmentContentJson(
        filePath: filePath,
        kind: kind,
        caption: normalizedCaption,
      ),
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
    _setDraft(chatId, null, localWrite: true);
  }

  @override
  Future<void> sendContactMessage({
    required int chatId,
    required String phoneNumber,
    required String firstName,
    String lastName = '',
    int? replyToMessageId,
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'reply_to': _replyToJson(replyToMessageId),
      'input_message_content': contactContentJson(
        phoneNumber: phoneNumber,
        firstName: firstName,
        lastName: lastName,
      ),
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
  }

  @override
  Future<void> editTextMessage({
    required int chatId,
    required int messageId,
    required String text,
  }) async {
    final response = await _bridge.request({
      '@type': 'editMessageText',
      'chat_id': chatId,
      'message_id': messageId,
      'input_message_content': {
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text},
        'link_preview_options': null,
        'clear_draft': false,
      },
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
  }

  @override
  Future<void> deleteMessage({
    required int chatId,
    required int messageId,
    required bool revoke,
  }) {
    return deleteMessages(
      chatId: chatId,
      messageIds: [messageId],
      revoke: revoke,
    );
  }

  @override
  Future<void> deleteMessages({
    required int chatId,
    required List<int> messageIds,
    required bool revoke,
  }) async {
    if (messageIds.isEmpty) {
      return;
    }
    final response = await _bridge.request({
      '@type': 'deleteMessages',
      'chat_id': chatId,
      'message_ids': messageIds,
      'revoke': revoke,
    });
    _throwIfError(response);
    for (final messageId in messageIds) {
      _removeMessage(chatId, messageId);
    }
  }

  @override
  Future<void> forwardMessage({
    required int fromChatId,
    required int toChatId,
    required int messageId,
  }) {
    return forwardMessages(
      fromChatId: fromChatId,
      toChatId: toChatId,
      messageIds: [messageId],
    );
  }

  @override
  Future<void> forwardMessages({
    required int fromChatId,
    required int toChatId,
    required List<int> messageIds,
  }) async {
    if (messageIds.isEmpty) {
      return;
    }
    final response = await _bridge.request({
      '@type': 'forwardMessages',
      'chat_id': toChatId,
      'message_thread_id': 0,
      'from_chat_id': fromChatId,
      'message_ids': messageIds,
      'send_copy': false,
      'remove_caption': false,
    });
    _throwIfError(response);
  }

  @override
  Future<void> stopPoll({required int chatId, required int messageId}) async {
    final response = await _bridge.request({
      '@type': 'stopPoll',
      'chat_id': chatId,
      'message_id': messageId,
    });
    _throwIfError(response);
  }

  @override
  Future<ChatSummary?> discussionChatFor(int chatId) async {
    final chat = await _bridge.request({'@type': 'getChat', 'chat_id': chatId});
    if (chat['@type'] == 'error') {
      return null;
    }
    final type = chat['type'] as Map<String, dynamic>?;
    final supergroupId = type?['supergroup_id'] as int?;
    final isChannel =
        (type?['@type'] as String?) == 'chatTypeSupergroup' &&
        (type?['is_channel'] as bool? ?? false);
    if (!isChannel || supergroupId == null) {
      return null;
    }
    final fullInfo = await _bridge.request({
      '@type': 'getSupergroupFullInfo',
      'supergroup_id': supergroupId,
    });
    if (fullInfo['@type'] == 'error') {
      return null;
    }
    final linkedChatId = parseDiscussionChatId(fullInfo);
    if (linkedChatId == null) {
      return null;
    }
    final linked = await _bridge.request({
      '@type': 'getChat',
      'chat_id': linkedChatId,
    });
    return inviteSummaryFromChat(linked);
  }

  @override
  Future<ResolvedPollVoters> pollVoters({
    required int chatId,
    required int messageId,
    required int optionId,
  }) async {
    final response = await _bridge.request({
      '@type': 'getPollVoters',
      'chat_id': chatId,
      'message_id': messageId,
      'option_id': optionId,
      'offset': 0,
      'limit': 50,
    });
    _throwIfError(response);
    final page = parsePollVoters(response);
    final names = await Future.wait([
      for (final row in page.rows) _voterName(row),
    ]);
    return ResolvedPollVoters(
      voters: [
        for (var index = 0; index < page.rows.length; index++)
          PollVoterEntry(
            displayName: names[index],
            isChat: page.rows[index].chatId != null,
          ),
      ],
      totalCount: page.totalCount,
    );
  }

  Future<String> _voterName(PollVoterRow row) async {
    try {
      if (row.chatId != null) {
        final chat = await _bridge.request({
          '@type': 'getChat',
          'chat_id': row.chatId,
        });
        if (chat['@type'] != 'error') {
          final title = (chat['title'] as String?)?.trim() ?? '';
          if (title.isNotEmpty) {
            return title;
          }
        }
        return 'Channel';
      }
      if (row.userId != null) {
        final user = await _bridge.request({
          '@type': 'getUser',
          'user_id': row.userId,
        });
        if (user['@type'] != 'error') {
          return displayNameForUser(user);
        }
      }
    } on Object {
      // Fall through to the placeholder below.
    }
    return 'Telegram user';
  }

  @override
  Future<void> voteInPoll({
    required int chatId,
    required int messageId,
    required List<int> optionIds,
  }) async {
    final response = await _bridge.request({
      '@type': 'setPollAnswer',
      'chat_id': chatId,
      'message_id': messageId,
      'option_ids': optionIds,
    });
    _throwIfError(response);
  }

  @override
  Future<void> toggleReaction({
    required int chatId,
    required int messageId,
    required ReactionChoice reaction,
    required bool activeNow,
  }) async {
    final response = await _bridge.request(
      activeNow
          ? {
              '@type': 'removeMessageReaction',
              'chat_id': chatId,
              'message_id': messageId,
              'reaction_type': reaction.toJson(),
            }
          : {
              '@type': 'addMessageReaction',
              'chat_id': chatId,
              'message_id': messageId,
              'reaction_type': reaction.toJson(),
              'is_big': false,
              'update_recent_reactions': true,
            },
    );
    _throwIfError(response);
  }

  @override
  Future<List<ReactionChoice>> getAvailableReactions({
    required int chatId,
    required int messageId,
  }) async {
    final response = await _bridge.request({
      '@type': 'getMessageAvailableReactions',
      'chat_id': chatId,
      'message_id': messageId,
      'row_size': 8,
    });
    _throwIfError(response);
    return parseAvailableReactions(response);
  }

  @override
  Future<Map<int, String>> getCustomEmojiPaths(List<int> customEmojiIds) async {
    if (customEmojiIds.isEmpty) {
      return const {};
    }
    final response = await _bridge.request({
      '@type': 'getCustomEmojiStickers',
      'custom_emoji_ids': customEmojiIds,
    });
    _throwIfError(response);
    final stickers = response['stickers'];
    if (stickers is! List) {
      return const {};
    }
    final paths = <int, String>{};
    for (final raw in stickers.whereType<Map<String, dynamic>>()) {
      final id = raw['custom_emoji_id'] as int?;
      final thumbnail = raw['thumbnail'] as Map<String, dynamic>?;
      final file = thumbnail?['file'] as Map<String, dynamic>?;
      final fileId = file?['id'] as int?;
      if (id == null || fileId == null) {
        continue;
      }
      final path = await _thumbnailPath(fileId, file);
      if (path != null) {
        paths[id] = path;
      }
    }
    return paths;
  }

  Future<String?> _thumbnailPath(int fileId, Map<String, dynamic>? file) async {
    final local = file?['local'] as Map<String, dynamic>?;
    final currentPath = local?['path'] as String?;
    if (local?['is_downloading_completed'] == true &&
        currentPath != null &&
        currentPath.isNotEmpty) {
      return currentPath;
    }
    final completer = Completer<String>();
    _pendingDownloads[fileId] = completer;
    try {
      _bridge.send({
        '@type': 'downloadFile',
        'file_id': fileId,
        'priority': 16,
        'synchronous': false,
      });
      return await completer.future.timeout(const Duration(seconds: 8));
    } on TimeoutException {
      return null;
    } finally {
      _pendingDownloads.remove(fileId);
    }
  }

  @override
  Future<void> downloadMedia(ChatMessage message) async {
    if (message.mediaFileId == null || message.mediaLocalPath != null) {
      return;
    }

    _bridge.send({
      '@type': 'downloadFile',
      'file_id': message.mediaFileId,
      'priority': message.hasVideo ? 20 : 12,
      'synchronous': false,
    });
  }

  @override
  Future<void> clearChatHistory(int chatId, {bool revoke = false}) async {
    final response = await _bridge.request(
      buildDeleteChatHistoryRequest(
        chatId: chatId,
        removeFromChatList: false,
        revoke: revoke,
      ),
    );
    _throwIfError(response);
  }

  @override
  Future<void> deleteChat(int chatId, {bool revoke = false}) async {
    // TDLib's deleteChat has no revoke flag; deleting history for both
    // sides while removing the chat needs deleteChatHistory instead.
    final response = await _bridge.request(
      revoke
          ? buildDeleteChatHistoryRequest(
              chatId: chatId,
              removeFromChatList: true,
              revoke: true,
            )
          : {'@type': 'deleteChat', 'chat_id': chatId},
    );
    _throwIfError(response);
  }

  @override
  Future<void> leaveChat(int chatId) async {
    final response = await _bridge.request({
      '@type': 'leaveChat',
      'chat_id': chatId,
    });
    _throwIfError(response);
  }

  @override
  Future<String> translateMessageText({
    required int chatId,
    required int messageId,
    required String toLanguageCode,
  }) async {
    final response = await _bridge.request({
      '@type': 'translateMessageText',
      'chat_id': chatId,
      'message_id': messageId,
      'to_language_code': toLanguageCode,
    });
    _throwIfError(response);
    return parseTranslatedText(response);
  }

  @override
  Future<void> setUserBlocked(int userId, bool blocked) async {
    final response = await _bridge.request({
      '@type': 'setMessageSenderBlockList',
      'sender_id': {'@type': 'messageSenderUser', 'user_id': userId},
      'block_list': blocked ? {'@type': 'blockListMain'} : null,
    });
    _throwIfError(response);
  }

  @override
  Future<bool> isUserBlocked(int userId) async {
    var offset = 0;
    for (var page = 0; page < 10; page++) {
      final response = await _bridge.request({
        '@type': 'getBlockedMessageSenders',
        'offset': offset,
        'limit': 100,
      });
      _throwIfError(response);
      final senders = response['senders'] as List<dynamic>? ?? const [];
      for (final sender in senders.whereType<Map<String, dynamic>>()) {
        if ((sender['@type'] as String?) == 'messageSenderUser' &&
            sender['user_id'] == userId) {
          return true;
        }
      }
      final total = response['total_count'] as int? ?? 0;
      offset += senders.length;
      if (offset >= total || senders.isEmpty) {
        return false;
      }
    }
    return false;
  }

  @override
  Future<String> downloadMediaAndWait(ChatMessage message) async {
    if (message.mediaLocalPath != null) {
      return message.mediaLocalPath!;
    }
    final fileId = message.mediaFileId;
    if (fileId == null) {
      throw StateError('This attachment has no downloadable file.');
    }

    final current = await _bridge.request({
      '@type': 'getFile',
      'file_id': fileId,
    });
    final currentLocal = current['local'] as Map<String, dynamic>?;
    final currentPath = currentLocal?['path'] as String?;
    if (currentLocal?['is_downloading_completed'] == true &&
        currentPath != null &&
        currentPath.isNotEmpty) {
      return currentPath;
    }

    final completer = Completer<String>();
    _pendingDownloads[fileId] = completer;
    try {
      _bridge.send({
        '@type': 'downloadFile',
        'file_id': fileId,
        'priority': 16,
        'synchronous': false,
      });
      return await completer.future.timeout(const Duration(minutes: 10));
    } finally {
      _pendingDownloads.remove(fileId);
    }
  }

  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(
      _handleRuntimeChanged,
    );
    _updatesSubscription?.cancel();
    _sendErrorsController.close();
    for (final state in _threads.values) {
      state.controller.close();
    }
    for (final state in _drafts.values) {
      state.controller.close();
    }
    for (final controller in _typingControllers.values) {
      controller.close();
    }
    for (final timer in _typingTimers.values) {
      timer?.cancel();
    }
    _threads.clear();
    _drafts.clear();
    _typingControllers.clear();
    _typingSenders.clear();
    _typingTimers.clear();
    _lastTypingSent.clear();
    _openChatIds.clear();
  }

  void _markMessagesRead(int chatId, List<int> messageIds) {
    if (messageIds.isEmpty) {
      return;
    }
    try {
      _bridge.send({
        '@type': 'viewMessages',
        'chat_id': chatId,
        'message_ids': messageIds,
        'force_read': false,
      });
    } catch (_) {
      // Read marking must never break the thread.
    }
  }

  void _notifyForMessage(ChatMessage message) {
    var title = 'Telegram';
    try {
      final chats = TelegramChatRepository.instance().currentChats;
      for (final chat in chats) {
        if (chat.chatId == message.chatId) {
          title = chat.title;
          break;
        }
      }
    } catch (_) {}
    final body = message.text.trim().isNotEmpty
        ? message.text.trim()
        : (message.mediaFileName ?? 'New message');
    unawaited(
      ZenogramNotifications.instance.showChatMessage(
        chatId: message.chatId,
        title: title,
        body: body,
      ),
    );
  }

  void _markLatestAsRead(int chatId) {
    if (!_openChatIds.contains(chatId)) {
      return;
    }
    final state = _threads[chatId];
    if (state == null || state.messages.isEmpty) {
      return;
    }
    _markMessagesRead(
      chatId,
      state.messages
          .take(50)
          .map((message) => message.id)
          .toList(growable: false),
    );
  }

  void _handleSendFailed(Map<String, dynamic> update) {
    final oldMessageId = update['old_message_id'] as int?;
    final rawMessage = update['message'] as Map<String, dynamic>?;
    final chatId = rawMessage?['chat_id'] as int?;
    if (oldMessageId != null && chatId != null) {
      _removeMessage(chatId, oldMessageId);
    }
    final detail = update['error_message'] as String?;
    _sendErrorsController.add(
      detail == null || detail.trim().isEmpty
          ? 'Message could not be sent.'
          : 'Message could not be sent: ${detail.trim()}',
    );
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateNewMessage':
        final message = _parseMessage(
          update['message'] as Map<String, dynamic>?,
        );
        if (message != null) {
          _upsertMessage(message.chatId, message, insertAtTop: true);
          if (message.isOutgoing) {
            break;
          }
          if (_openChatIds.contains(message.chatId)) {
            _markMessagesRead(message.chatId, [message.id]);
          } else {
            _notifyForMessage(message);
          }
        }
        break;
      case 'updateMessageSendFailed':
        _handleSendFailed(update);
        break;
      case 'updateMessageSendSucceeded':
        final oldMessageId = update['old_message_id'] as int?;
        final message = _parseMessage(
          update['message'] as Map<String, dynamic>?,
        );
        if (message != null) {
          if (oldMessageId != null) {
            _removeMessage(message.chatId, oldMessageId, notify: false);
          }
          _upsertMessage(message.chatId, message, insertAtTop: true);
        }
        break;
      case 'updateMessageContent':
        _updateMessageContent(update);
        break;
      case 'updateDeleteMessages':
        _deleteMessagesFromUpdate(update);
        break;
      case 'updateFile':
        _handleFileUpdate(update['file'] as Map<String, dynamic>?);
        break;
      case 'updateChatReadOutbox':
        _handleReadOutbox(update);
        break;
      case 'updateChatAction':
        unawaited(_handleChatAction(update));
        break;
      case 'updateMessageInteractionInfo':
        _updateInteractionInfo(update);
        break;
      case 'updateChatDraftMessage':
        _handleDraftUpdate(update);
        break;
    }
  }

  void _handleRuntimeChanged() {
    _openChatIds.clear();
    _lastReadOutbox.clear();
    _typingSenders.clear();
    _lastTypingSent.clear();
    _senderNames.clear();
    for (final timer in _typingTimers.values) {
      timer?.cancel();
    }
    _typingTimers.clear();
    for (final pending in _pendingDownloads.values) {
      if (!pending.isCompleted) {
        pending.completeError(StateError('Account switched during download.'));
      }
    }
    _pendingDownloads.clear();
    for (final state in _threads.values) {
      state.messages = const [];
      state.controller.add(state.messages);
    }
    for (final state in _drafts.values) {
      state.draft = null;
      state.controller.add(null);
    }
  }

  List<ChatMessage> _applyHistory(int chatId, Map<String, dynamic> response) {
    final rawMessages = response['messages'] as List<dynamic>? ?? const [];
    final state = _thread(chatId);
    final knownIds = state.messages.map((message) => message.id).toSet();

    final merged = [...state.messages];
    for (final rawMessage in rawMessages.whereType<Map<String, dynamic>>()) {
      final message = _parseMessage(rawMessage);
      if (message == null || knownIds.contains(message.id)) {
        continue;
      }
      merged.add(message);
      knownIds.add(message.id);
      _downloadPreviewIfNeeded(message);
    }

    merged.sort((left, right) => right.id.compareTo(left.id));
    state.messages = merged;
    state.controller.add(state.messages);
    _prefetchSenderNames(chatId, merged);
    return state.messages;
  }

  @override
  String? cachedSenderName(int userId) {
    return _senderNames[userId]?.name;
  }

  void _prefetchSenderNames(int chatId, Iterable<ChatMessage> messages) {
    final unknown = <int>{};
    for (final message in messages) {
      if (message.senderId != 0 &&
          !_senderNames.containsKey(message.senderId)) {
        unknown.add(message.senderId);
      }
    }
    if (unknown.isEmpty) {
      return;
    }
    unawaited(_resolveAndEmit(chatId, unknown));
  }

  Future<void> _resolveAndEmit(int chatId, Set<int> userIds) async {
    var resolvedAny = false;
    for (final userId in userIds) {
      final name = await _resolveSenderName({
        '@type': 'messageSenderUser',
        'user_id': userId,
      });
      if (name != 'Someone') {
        resolvedAny = true;
      }
    }
    if (!resolvedAny) {
      return;
    }
    final state = _threads[chatId];
    if (state != null) {
      state.controller.add(state.messages);
    }
  }

  void _updateMessageContent(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    final messageId = update['message_id'] as int?;
    if (chatId == null || messageId == null) {
      return;
    }

    final state = _threads[chatId];
    if (state == null) {
      return;
    }

    final index = state.messages.indexWhere(
      (message) => message.id == messageId,
    );
    if (index == -1) {
      return;
    }

    final current = state.messages[index];
    final content = update['new_content'] as Map<String, dynamic>?;
    if (content == null) {
      return;
    }

    state.messages[index] = _messageWithContent(current, content);
    state.controller.add(List<ChatMessage>.unmodifiable(state.messages));
  }

  void _deleteMessagesFromUpdate(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    final messageIds = update['message_ids'] as List<dynamic>? ?? const [];
    if (chatId == null) {
      return;
    }

    final state = _threads[chatId];
    if (state == null) {
      return;
    }

    state.messages = state.messages
        .where((message) => !messageIds.contains(message.id))
        .toList(growable: false);
    state.controller.add(state.messages);
  }

  void _handleFileUpdate(Map<String, dynamic>? file) {
    if (file == null) {
      return;
    }

    final fileId = file['id'] as int?;
    final local = file['local'] as Map<String, dynamic>?;
    final path = local?['path'] as String?;
    final completed = local?['is_downloading_completed'] as bool? ?? false;
    if (fileId == null || !completed || path == null || path.isEmpty) {
      return;
    }

    final pending = _pendingDownloads[fileId];
    if (pending != null && !pending.isCompleted) {
      pending.complete(path);
    }

    for (final state in _threads.values) {
      var changed = false;
      final updatedMessages = <ChatMessage>[];
      for (final message in state.messages) {
        if (message.mediaFileId == fileId) {
          updatedMessages.add(message.copyWith(mediaLocalPath: path));
          changed = true;
        } else {
          updatedMessages.add(message);
        }
      }

      if (changed) {
        state.messages = updatedMessages;
        state.controller.add(state.messages);
      }
    }
  }

  void _updateInteractionInfo(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    final messageId = update['message_id'] as int?;
    if (chatId == null || messageId == null) {
      return;
    }
    final state = _threads[chatId];
    if (state == null) {
      return;
    }
    final index = state.messages.indexWhere(
      (message) => message.id == messageId,
    );
    if (index == -1) {
      return;
    }
    final info = update['interaction_info'] as Map<String, dynamic>?;
    state.messages[index] = state.messages[index].copyWith(
      reactions: parseReactions(info),
      viewCount: info?['view_count'] as int? ?? state.messages[index].viewCount,
    );
    state.controller.add(state.messages);
  }

  void _handleReadOutbox(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    final lastReadId = update['last_read_outbox_message_id'] as int?;
    if (chatId == null || lastReadId == null) {
      return;
    }
    _lastReadOutbox[chatId] = lastReadId;
    final state = _threads[chatId];
    if (state != null) {
      state.controller.add(state.messages);
    }
  }

  @override
  int lastReadOutboxId(int chatId) => _lastReadOutbox[chatId] ?? 0;

  void _handleDraftUpdate(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    if (chatId == null) {
      return;
    }

    final state = _draft(chatId);
    if (state.lastLocalWrite != null &&
        DateTime.now().difference(state.lastLocalWrite!) <
            const Duration(seconds: 2)) {
      return;
    }

    final draft = _parseDraft(
      chatId,
      update['draft_message'] as Map<String, dynamic>?,
    );
    _setDraft(chatId, draft);
  }

  void _upsertMessage(
    int chatId,
    ChatMessage? message, {
    bool insertAtTop = false,
  }) {
    if (message == null) {
      return;
    }

    final state = _thread(chatId);
    final messages = [...state.messages];
    final existingIndex = messages.indexWhere((item) => item.id == message.id);
    if (existingIndex != -1) {
      messages[existingIndex] = message;
    } else if (insertAtTop) {
      messages.insert(0, message);
    } else {
      messages.add(message);
      messages.sort((left, right) => right.id.compareTo(left.id));
    }

    state.messages = messages;
    state.controller.add(state.messages);
    _downloadPreviewIfNeeded(message);
    _prefetchSenderNames(chatId, [message]);
  }

  void _removeMessage(int chatId, int messageId, {bool notify = true}) {
    final state = _threads[chatId];
    if (state == null) {
      return;
    }

    state.messages = state.messages
        .where((message) => message.id != messageId)
        .toList(growable: false);
    if (notify) {
      state.controller.add(state.messages);
    }
  }

  void _downloadPreviewIfNeeded(ChatMessage message) {
    final previewable =
        message.hasPhoto || message.kind == ChatMessageKind.sticker;
    if (!previewable ||
        message.mediaFileId == null ||
        message.mediaLocalPath != null) {
      return;
    }

    _bridge.send({
      '@type': 'downloadFile',
      'file_id': message.mediaFileId,
      'priority': 10,
      'synchronous': false,
    });
  }

  List<ChatMessage> _messagesFromResponse(Map<String, dynamic> response) {
    final rawMessages = response['messages'] as List<dynamic>? ?? const [];
    return rawMessages
        .whereType<Map<String, dynamic>>()
        .map(_parseMessage)
        .whereType<ChatMessage>()
        .toList(growable: false);
  }

  Map<String, dynamic>? _searchFilterJson(MessageSearchFilter filter) {
    return switch (filter) {
      MessageSearchFilter.any => null,
      MessageSearchFilter.media => {
        '@type': 'searchMessagesFilterPhotoAndVideo',
      },
      MessageSearchFilter.files => {'@type': 'searchMessagesFilterDocument'},
    };
  }

  Map<String, dynamic>? _replyToJson(int? replyToMessageId) {
    if (replyToMessageId == null) {
      return null;
    }

    return {
      '@type': 'inputMessageReplyToMessage',
      'message_id': replyToMessageId,
      'quote': null,
    };
  }

  Map<String, dynamic> _attachmentContentJson({
    required String filePath,
    required AttachmentSendKind kind,
    String? caption,
  }) {
    return attachmentContentJson(
      filePath: filePath,
      kind: kind,
      caption: caption,
    );
  }

  _ThreadState _thread(int chatId) {
    return _threads.putIfAbsent(
      chatId,
      () => _ThreadState(StreamController<List<ChatMessage>>.broadcast()),
    );
  }

  _DraftState _draft(int chatId) {
    return _drafts.putIfAbsent(
      chatId,
      () => _DraftState(StreamController<ChatDraft?>.broadcast()),
    );
  }

  void _setDraft(int chatId, ChatDraft? draft, {bool localWrite = false}) {
    final state = _draft(chatId);
    state.draft = draft;
    state.lastLocalWrite = localWrite ? DateTime.now() : null;
    state.controller.add(draft);
  }

  ChatMessage _messageWithContent(
    ChatMessage current,
    Map<String, dynamic> content,
  ) {
    final parsed = _parseContent(content, isOutgoing: current.isOutgoing);
    return current.copyWith(
      text: parsed.text,
      kind: parsed.kind,
      call: parsed.call,
      mediaFileId: parsed.mediaFileId,
      mediaLocalPath: parsed.mediaLocalPath,
      mediaFileName: parsed.mediaFileName,
      mediaDurationSeconds: parsed.mediaDurationSeconds,
      minithumbnailBytes: parsed.minithumbnailBytes,
      linkPreview: parsed.linkPreview,
      entities: parsed.entities,
      poll: parsed.poll,
      contactName: parsed.contactName,
      contactPhone: parsed.contactPhone,
      contactUserId: parsed.contactUserId,
      latitude: parsed.latitude,
      longitude: parsed.longitude,
    );
  }

  ChatMessage? _parseMessage(Map<String, dynamic>? data) {
    if (data == null) {
      return null;
    }

    final id = data['id'] as int?;
    final chatId = data['chat_id'] as int?;
    if (id == null || chatId == null) {
      return null;
    }

    final sender = data['sender_id'] as Map<String, dynamic>?;
    final content = data['content'] as Map<String, dynamic>?;
    final outgoing = data['is_outgoing'] as bool? ?? false;
    final parsedContent = _parseContent(content, isOutgoing: outgoing);
    final replyTo = data['reply_to'] as Map<String, dynamic>?;

    return ChatMessage(
      id: id,
      chatId: chatId,
      senderId: (sender?['user_id'] ?? sender?['chat_id'] ?? 0) as int,
      text: parsedContent.text,
      date: data['date'] as int? ?? 0,
      isOutgoing: outgoing,
      isPending: _isPending(data['sending_state'] as Map<String, dynamic>?),
      kind: parsedContent.kind,
      canDeleteForSelf: true,
      canDeleteForAll: outgoing,
      canEdit: outgoing && parsedContent.kind == ChatMessageKind.text,
      canForward:
          parsedContent.kind != ChatMessageKind.service &&
          parsedContent.kind != ChatMessageKind.call,
      mediaFileId: parsedContent.mediaFileId,
      mediaLocalPath: parsedContent.mediaLocalPath,
      mediaFileName: parsedContent.mediaFileName,
      mediaDurationSeconds: parsedContent.mediaDurationSeconds,
      minithumbnailBytes: parsedContent.minithumbnailBytes,
      replyToMessageId: _replyToMessageId(replyTo),
      replyPreview: _replyPreview(replyTo),
      forwardDate: _forwardDate(data['forward_info'] as Map<String, dynamic>?),
      linkPreview: parsedContent.linkPreview,
      entities: parsedContent.entities,
      poll: parsedContent.poll,
      reactions: parseReactions(
        data['interaction_info'] as Map<String, dynamic>?,
      ),
      viewCount:
          (data['interaction_info'] as Map<String, dynamic>?)?['view_count']
              as int? ??
          0,
      contactName: parsedContent.contactName,
      contactPhone: parsedContent.contactPhone,
      contactUserId: parsedContent.contactUserId,
      latitude: parsedContent.latitude,
      longitude: parsedContent.longitude,
      call: parsedContent.call,
    );
  }

  bool _isPending(Map<String, dynamic>? sendingState) {
    return (sendingState?['@type'] as String?) == 'messageSendingStatePending';
  }

  int? _forwardDate(Map<String, dynamic>? forwardInfo) {
    if (forwardInfo == null) {
      return null;
    }
    final date = forwardInfo['date'] as int?;
    if (date == null || date <= 0) {
      return null;
    }
    return date;
  }

  _ParsedContent _parseContent(
    Map<String, dynamic>? content, {
    bool isOutgoing = false,
  }) {
    final contentType = content?['@type'] as String?;
    switch (contentType) {
      case 'messageCall':
        final call = parseCallContent(content, isOutgoing: isOutgoing);
        return _ParsedContent(ChatMessageKind.call, call.label, call: call);
      case 'messageText':
        final formatted = content?['text'] as Map<String, dynamic>?;
        final text = formatted?['text'] as String? ?? '';
        return _ParsedContent(
          ChatMessageKind.text,
          text,
          linkPreview: parseLinkPreview(content),
          entities: parseEntities(formatted),
        );
      case 'messagePhoto':
        final caption =
            (content?['caption'] as Map<String, dynamic>?)?['text']
                as String? ??
            '';
        final sizes =
            (content?['photo'] as Map<String, dynamic>?)?['sizes']
                as List<dynamic>? ??
            const [];
        final selected = sizes.isEmpty
            ? null
            : sizes[(sizes.length >= 3 ? 2 : sizes.length - 1)]
                  as Map<String, dynamic>?;
        final file = selected?['photo'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.photo,
          caption,
          mediaFileId: file?['id'] as int?,
          mediaLocalPath: _completedPath(file),
          mediaFileName: 'Photo',
        );
      case 'messageVideo':
        final caption =
            (content?['caption'] as Map<String, dynamic>?)?['text']
                as String? ??
            '';
        final video = content?['video'] as Map<String, dynamic>?;
        final file = video?['video'] as Map<String, dynamic>?;
        final fileName = video?['file_name'] as String?;
        return _ParsedContent(
          ChatMessageKind.video,
          caption.isEmpty
              ? (fileName?.isNotEmpty == true ? fileName! : 'Video')
              : caption,
          mediaFileId: file?['id'] as int?,
          mediaLocalPath: _completedPath(file),
          mediaFileName: fileName?.isNotEmpty == true ? fileName : 'Video',
          mediaDurationSeconds: video?['duration'] as int?,
          minithumbnailBytes: _minithumbnail(video),
        );
      case 'messageDocument':
        final document = content?['document'] as Map<String, dynamic>?;
        final file = document?['document'] as Map<String, dynamic>?;
        final fileName = document?['file_name'] as String?;
        final resolvedName = fileName == null || fileName.isEmpty
            ? p.basename(_completedPath(file) ?? '')
            : fileName;
        return _ParsedContent(
          ChatMessageKind.document,
          resolvedName.isEmpty ? 'Document' : resolvedName,
          mediaFileId: file?['id'] as int?,
          mediaLocalPath: _completedPath(file),
          mediaFileName: resolvedName.isEmpty ? 'Document' : resolvedName,
        );
      case 'messageAudio':
        final audio = content?['audio'] as Map<String, dynamic>?;
        final title = audio?['title'] as String?;
        final performer = audio?['performer'] as String?;
        final label = [
          if (performer != null && performer.isNotEmpty) performer,
          if (title != null && title.isNotEmpty) title,
        ].join(' - ');
        final audioFile = audio?['audio'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.audio,
          label.isEmpty ? 'Audio' : label,
          mediaFileId: audioFile?['id'] as int?,
          mediaLocalPath: _completedPath(audioFile),
          mediaFileName: (audio?['file_name'] as String?)?.isNotEmpty == true
              ? audio!['file_name'] as String
              : 'Audio',
          mediaDurationSeconds: audio?['duration'] as int?,
        );
      case 'messageVoiceNote':
        final note = content?['voice_note'] as Map<String, dynamic>?;
        final voiceFile = note?['voice'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.voiceNote,
          'Voice message',
          mediaFileId: voiceFile?['id'] as int?,
          mediaLocalPath: _completedPath(voiceFile),
          mediaDurationSeconds: note?['duration'] as int?,
        );
      case 'messageVideoNote':
        final videoNote = parseVideoNote(content);
        return _ParsedContent(
          ChatMessageKind.videoNote,
          'Video message',
          mediaFileId: videoNote.fileId,
          mediaLocalPath: videoNote.localPath,
          mediaFileName: 'Video message',
          mediaDurationSeconds: videoNote.durationSeconds,
        );
      case 'messageSticker':
        final sticker = content?['sticker'] as Map<String, dynamic>?;
        final emoji = sticker?['emoji'] as String? ?? '';
        final thumbnail = sticker?['thumbnail'] as Map<String, dynamic>?;
        final thumbnailFile = thumbnail?['file'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.sticker,
          emoji.isEmpty ? 'Sticker' : '$emoji Sticker',
          mediaFileId: thumbnailFile?['id'] as int?,
          mediaLocalPath: _completedPath(thumbnailFile),
        );
      case 'messageAnimation':
        final animation = content?['animation'] as Map<String, dynamic>?;
        final file = animation?['animation'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.animation,
          'GIF',
          mediaFileId: file?['id'] as int?,
          mediaLocalPath: _completedPath(file),
          mediaFileName: animation?['file_name'] as String? ?? 'GIF',
          mediaDurationSeconds: animation?['duration'] as int?,
          minithumbnailBytes: _minithumbnail(animation),
        );
      case 'messagePoll':
        final poll = parsePoll(content);
        return _ParsedContent(
          ChatMessageKind.poll,
          poll?.question ?? 'Poll',
          poll: poll,
        );
      case 'messageContact':
        final contact = content?['contact'] as Map<String, dynamic>?;
        final firstName = (contact?['first_name'] as String?)?.trim() ?? '';
        final lastName = (contact?['last_name'] as String?)?.trim() ?? '';
        final fullName = '$firstName $lastName'.trim();
        final phone = (contact?['phone_number'] as String?)?.trim() ?? '';
        return _ParsedContent(
          ChatMessageKind.contact,
          fullName.isEmpty ? 'Contact' : fullName,
          contactName: fullName.isEmpty ? null : fullName,
          contactPhone: phone.isEmpty ? null : phone,
          contactUserId: contact?['user_id'] as int?,
        );
      case 'messageLocation':
        final location = content?['location'] as Map<String, dynamic>?;
        return _ParsedContent(
          ChatMessageKind.location,
          'Location',
          latitude: (location?['latitude'] as num?)?.toDouble(),
          longitude: (location?['longitude'] as num?)?.toDouble(),
        );
      case 'messageVenue':
        final venue = content?['venue'] as Map<String, dynamic>?;
        final venueLocation = venue?['location'] as Map<String, dynamic>?;
        final title = (venue?['title'] as String?)?.trim() ?? '';
        final address = (venue?['address'] as String?)?.trim() ?? '';
        final label = [
          title,
          address,
        ].where((part) => part.isNotEmpty).join(' · ');
        return _ParsedContent(
          ChatMessageKind.location,
          label.isEmpty ? 'Venue' : label,
          latitude: (venueLocation?['latitude'] as num?)?.toDouble(),
          longitude: (venueLocation?['longitude'] as num?)?.toDouble(),
        );
      case 'messagePinMessage':
      case 'messageChatAddMembers':
      case 'messageChatDeleteMember':
      case 'messageChatChangeTitle':
      case 'messageContactRegistered':
        return _ParsedContent(
          ChatMessageKind.service,
          _serviceTextForType(contentType ?? ''),
        );
      default:
        return _ParsedContent(
          ChatMessageKind.unsupported,
          contentType == null ? '' : contentType.replaceFirst('message', ''),
        );
    }
  }

  String? _completedPath(Map<String, dynamic>? file) {
    final local = file?['local'] as Map<String, dynamic>?;
    final completed = local?['is_downloading_completed'] as bool? ?? false;
    final path = local?['path'] as String?;
    if (!completed || path == null || path.isEmpty) {
      return null;
    }
    return path;
  }

  Uint8List? _minithumbnail(Map<String, dynamic>? owner) {
    return parseMinithumbnail(owner?['minithumbnail'] as Map<String, dynamic>?);
  }

  ChatDraft? _parseDraft(int chatId, Map<String, dynamic>? rawDraft) {
    if (rawDraft == null) {
      return null;
    }

    final inputMessageText =
        rawDraft['input_message_text'] as Map<String, dynamic>?;
    if ((inputMessageText?['@type'] as String?) != 'inputMessageText') {
      return null;
    }

    final text =
        (inputMessageText?['text'] as Map<String, dynamic>?)?['text']
            as String? ??
        '';
    final replyTo = rawDraft['reply_to'] as Map<String, dynamic>?;
    return ChatDraft(
      chatId: chatId,
      text: text,
      replyToMessageId: (replyTo?['message_id'] as int?),
    );
  }

  int? _replyToMessageId(Map<String, dynamic>? replyTo) {
    if ((replyTo?['@type'] as String?) == 'messageReplyToMessage') {
      return replyTo?['message_id'] as int?;
    }
    return null;
  }

  String? _replyPreview(Map<String, dynamic>? replyTo) {
    if (replyTo == null) {
      return null;
    }

    final quote = replyTo['quote'] as Map<String, dynamic>?;
    final quoteText =
        (quote?['text'] as Map<String, dynamic>?)?['text'] as String?;
    if (quoteText != null && quoteText.trim().isNotEmpty) {
      return quoteText.trim();
    }

    final content = replyTo['content'] as Map<String, dynamic>?;
    final parsed = _parseContent(content);
    return parsed.text.isEmpty ? null : parsed.text;
  }

  String _serviceTextForType(String type) {
    switch (type) {
      case 'messagePinMessage':
        return 'Pinned a message';
      case 'messageChatAddMembers':
        return 'Added members';
      case 'messageChatDeleteMember':
        return 'Removed a member';
      case 'messageChatChangeTitle':
        return 'Changed the chat title';
      case 'messageContactRegistered':
        return 'Joined Telegram';
      default:
        return 'Service update';
    }
  }

  @override
  Future<String> loadChatSubtitle(int chatId) async {
    try {
      final chat = await _bridge.request({
        '@type': 'getChat',
        'chat_id': chatId,
      });
      if (chat['@type'] == 'error') {
        return '';
      }
      final type = chat['type'] as Map<String, dynamic>?;
      final typeName = type?['@type'] as String?;
      switch (typeName) {
        case 'chatTypePrivate':
        case 'chatTypeSecret':
          final userId = type?['user_id'] as int?;
          if (userId == null) {
            return '';
          }
          return await _userSubtitle(userId);
        case 'chatTypeBasicGroup':
          final groupId = type?['basic_group_id'] as int?;
          if (groupId == null) {
            return '';
          }
          final info = await _bridge.request({
            '@type': 'getBasicGroupFullInfo',
            'basic_group_id': groupId,
          });
          if (info['@type'] == 'error') {
            return '';
          }
          final members = info['members'] as List<dynamic>? ?? const [];
          return _countLabel(members.length, 'member', 'members');
        case 'chatTypeSupergroup':
          final supergroupId = type?['supergroup_id'] as int?;
          if (supergroupId == null) {
            return '';
          }
          final info = await _bridge.request({
            '@type': 'getSupergroupFullInfo',
            'supergroup_id': supergroupId,
          });
          if (info['@type'] == 'error') {
            return '';
          }
          final count = info['member_count'] as int? ?? 0;
          final isChannel = type?['is_channel'] as bool? ?? false;
          return isChannel
              ? _countLabel(count, 'subscriber', 'subscribers')
              : _countLabel(count, 'member', 'members');
        default:
          return '';
      }
    } catch (_) {
      return '';
    }
  }

  Future<String> _userSubtitle(int userId) async {
    final user = await _bridge.request({'@type': 'getUser', 'user_id': userId});
    if (user['@type'] == 'error') {
      return '';
    }
    final userType =
        (user['type'] as Map<String, dynamic>?)?['@type'] as String?;
    if (userType == 'userTypeBot') {
      return 'bot';
    }
    if (userType == 'userTypeDeleted' || userType == 'userTypeUnknown') {
      return '';
    }
    final status = user['status'] as Map<String, dynamic>?;
    final statusType = status?['@type'] as String?;
    switch (statusType) {
      case 'userStatusOnline':
        return 'online';
      case 'userStatusOffline':
        return _lastSeenLabel(status?['was_online'] as int? ?? 0);
      case 'userStatusRecently':
        return 'last seen recently';
      case 'userStatusLastWeek':
        return 'last seen within a week';
      case 'userStatusLastMonth':
        return 'last seen within a month';
      default:
        return '';
    }
  }

  String _countLabel(int count, String one, String many) {
    if (count <= 0) {
      return '';
    }
    return '$count ${count == 1 ? one : many}';
  }

  String _lastSeenLabel(int timestampSeconds) {
    if (timestampSeconds <= 0) {
      return '';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestampSeconds * 1000);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final daysAgo = today.difference(day).inDays;
    if (daysAgo <= 0) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return 'last seen today at $hour:$minute $period';
    }
    if (daysAgo == 1) {
      return 'last seen yesterday';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return 'last seen ${months[date.month - 1]} ${date.day}';
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedMessageRepository implements MessageRepository {
  UnsupportedMessageRepository._();

  factory UnsupportedMessageRepository.instance() {
    return _instance ??= UnsupportedMessageRepository._();
  }

  static UnsupportedMessageRepository? _instance;

  @override
  Future<void> clearDraft(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> closeChat(int chatId) async {}

  @override
  List<ChatMessage> currentMessages(int chatId) => const [];

  @override
  ChatDraft? currentDraft(int chatId) => null;

  @override
  Future<void> deleteMessage({
    required int chatId,
    required int messageId,
    required bool revoke,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> deleteMessages({
    required int chatId,
    required List<int> messageIds,
    required bool revoke,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> downloadMedia(ChatMessage message) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<String> downloadMediaAndWait(ChatMessage message) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> editTextMessage({
    required int chatId,
    required int messageId,
    required String text,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> forwardMessage({
    required int fromChatId,
    required int toChatId,
    required int messageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> forwardMessages({
    required int fromChatId,
    required int toChatId,
    required List<int> messageIds,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> stopPoll({required int chatId, required int messageId}) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<ChatSummary?> discussionChatFor(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<ResolvedPollVoters> pollVoters({
    required int chatId,
    required int messageId,
    required int optionId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> voteInPoll({
    required int chatId,
    required int messageId,
    required List<int> optionIds,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> toggleReaction({
    required int chatId,
    required int messageId,
    required ReactionChoice reaction,
    required bool activeNow,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<List<ReactionChoice>> getAvailableReactions({
    required int chatId,
    required int messageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<Map<int, String>> getCustomEmojiPaths(List<int> customEmojiIds) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> clearChatHistory(int chatId, {bool revoke = false}) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> deleteChat(int chatId, {bool revoke = false}) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> leaveChat(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> setUserBlocked(int userId, bool blocked) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<bool> isUserBlocked(int userId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<String> translateMessageText({
    required int chatId,
    required int messageId,
    required String toLanguageCode,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  String? cachedSenderName(int userId) => null;

  @override
  Future<ChatDraft?> loadDraft(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> loadInitialMessages(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<List<ChatMessage>> loadOlderMessages(
    int chatId, {
    required int fromMessageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<List<ChatMessage>> loadMessagesAround(
    int chatId,
    int messageId,
  ) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<ChatMessage?> loadPinnedMessage(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> openChat(int chatId) async {}

  @override
  Future<void> saveDraft({
    required int chatId,
    required String text,
    int? replyToMessageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<List<ChatMessage>> searchMessages({
    int? chatId,
    required String query,
    MessageSearchFilter filter = MessageSearchFilter.any,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> sendAttachment({
    required int chatId,
    required String filePath,
    required AttachmentSendKind kind,
    int? replyToMessageId,
    String? caption,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> sendContactMessage({
    required int chatId,
    required String phoneNumber,
    required String firstName,
    String lastName = '',
    int? replyToMessageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> sendTextMessage({
    required int chatId,
    required String text,
    int? replyToMessageId,
    DateTime? scheduledAt,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> sendStickerMessage({
    required int chatId,
    required int stickerFileId,
    required int width,
    required int height,
    required String emoji,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> sendPollMessage({
    required int chatId,
    required PollDraft draft,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<int> loadAutoDeleteSeconds(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> setAutoDeleteSeconds({
    required int chatId,
    required int seconds,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<List<ChatMessage>> loadScheduledMessages(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> deleteScheduledMessage({
    required int chatId,
    required int messageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> editScheduledMessage({
    required int chatId,
    required int messageId,
    required String text,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> rescheduleMessage({
    required int chatId,
    required int messageId,
    DateTime? sendAt,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Stream<ChatDraft?> watchDraft(int chatId) => const Stream.empty();

  @override
  Stream<List<ChatMessage>> watchMessages(int chatId) => const Stream.empty();

  @override
  Stream<String> watchSendErrors() => const Stream.empty();

  @override
  Future<String> loadChatSubtitle(int chatId) async => '';

  @override
  int lastReadOutboxId(int chatId) => 0;

  @override
  Stream<String?> watchTypingText(int chatId) => const Stream.empty();

  @override
  Future<void> sendTypingAction(int chatId, {required bool typing}) async {}
}

class _TypingSender {
  const _TypingSender({required this.name, required this.expiresAt});

  final String name;
  final DateTime expiresAt;
}

class _CachedName {
  const _CachedName({required this.name, required this.fetchedAt});

  final String name;
  final DateTime fetchedAt;
}

class _ThreadState {
  _ThreadState(this.controller);

  final StreamController<List<ChatMessage>> controller;
  List<ChatMessage> messages = const [];
}

class _DraftState {
  _DraftState(this.controller);

  final StreamController<ChatDraft?> controller;
  ChatDraft? draft;
  DateTime? lastLocalWrite;
}

class _ParsedContent {
  const _ParsedContent(
    this.kind,
    this.text, {
    this.mediaFileId,
    this.mediaLocalPath,
    this.mediaFileName,
    this.mediaDurationSeconds,
    this.minithumbnailBytes,
    this.linkPreview,
    this.entities = const [],
    this.poll,
    this.contactName,
    this.contactPhone,
    this.contactUserId,
    this.latitude,
    this.longitude,
    this.call,
  });

  final ChatMessageKind kind;
  final String text;
  final int? mediaFileId;
  final String? mediaLocalPath;
  final String? mediaFileName;
  final int? mediaDurationSeconds;
  final Uint8List? minithumbnailBytes;
  final LinkPreviewData? linkPreview;
  final List<MessageEntity> entities;
  final PollData? poll;
  final String? contactName;
  final String? contactPhone;
  final int? contactUserId;
  final double? latitude;
  final double? longitude;
  final CallContent? call;
}

/// Decodes a TDLib `minithumbnail` object into raw JPEG bytes.
///
/// Returns null for missing or corrupt payloads; callers fall back
/// to the static media tile.
Uint8List? parseMinithumbnail(Map<String, dynamic>? minithumbnail) {
  final data = minithumbnail?['data'] as String?;
  if (data == null || data.isEmpty) {
    return null;
  }
  try {
    final bytes = base64Decode(data);
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}
