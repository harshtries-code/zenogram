import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';

class TelegramMessageRepository implements MessageRepository {
  TelegramMessageRepository._({required TdlibBridge bridge}) : _bridge = bridge {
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
  final Map<int, _ThreadState> _threads = {};
  final Map<int, _DraftState> _drafts = {};
  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;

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
  ChatDraft? currentDraft(int chatId) => _draft(chatId).draft;

  @override
  Future<void> openChat(int chatId) async {
    _bridge.send({
      '@type': 'openChat',
      'chat_id': chatId,
    });
  }

  @override
  Future<void> closeChat(int chatId) async {
    _bridge.send({
      '@type': 'closeChat',
      'chat_id': chatId,
    });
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
  }

  @override
  Future<void> loadOlderMessages(int chatId, {required int fromMessageId}) async {
    final response = await _bridge.request({
      '@type': 'getChatHistory',
      'chat_id': chatId,
      'from_message_id': fromMessageId,
      'offset': 0,
      'limit': 50,
      'only_local': false,
    });
    _throwIfError(response);
    _applyHistory(chatId, response);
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
    final draft = _parseDraft(chatId, response['draft_message'] as Map<String, dynamic>?);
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
          'text': {
            '@type': 'formattedText',
            'text': text,
          },
          'link_preview_options': null,
          'clear_draft': false,
        },
        'effect_id': 0,
      },
    });
    _throwIfError(response);
    _setDraft(
      chatId,
      ChatDraft(
        chatId: chatId,
        text: text,
        replyToMessageId: replyToMessageId,
      ),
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
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'reply_to': _replyToJson(replyToMessageId),
      'input_message_content': {
        '@type': 'inputMessageText',
        'text': {
          '@type': 'formattedText',
          'text': text,
        },
        'link_preview_options': null,
        'clear_draft': true,
      },
    });
    _throwIfError(response);
    _upsertMessage(chatId, _parseMessage(response));
    _setDraft(chatId, null, localWrite: true);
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
        'text': {
          '@type': 'formattedText',
          'text': text,
        },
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
  }) async {
    final response = await _bridge.request({
      '@type': 'deleteMessages',
      'chat_id': chatId,
      'message_ids': [messageId],
      'revoke': revoke,
    });
    _throwIfError(response);
    _removeMessage(chatId, messageId);
  }

  @override
  Future<void> forwardMessage({
    required int fromChatId,
    required int toChatId,
    required int messageId,
  }) async {
    final response = await _bridge.request({
      '@type': 'forwardMessages',
      'chat_id': toChatId,
      'message_thread_id': 0,
      'from_chat_id': fromChatId,
      'message_ids': [messageId],
      'send_copy': false,
      'remove_caption': false,
    });
    _throwIfError(response);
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

  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(_handleRuntimeChanged);
    _updatesSubscription?.cancel();
    for (final state in _threads.values) {
      state.controller.close();
    }
    for (final state in _drafts.values) {
      state.controller.close();
    }
    _threads.clear();
    _drafts.clear();
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateNewMessage':
        final message = _parseMessage(update['message'] as Map<String, dynamic>?);
        if (message != null) {
          _upsertMessage(message.chatId, message, insertAtTop: true);
        }
        break;
      case 'updateMessageSendSucceeded':
        final oldMessageId = update['old_message_id'] as int?;
        final message = _parseMessage(update['message'] as Map<String, dynamic>?);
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
      case 'updateChatDraftMessage':
        _handleDraftUpdate(update);
        break;
    }
  }

  void _handleRuntimeChanged() {
    for (final state in _threads.values) {
      state.messages = const [];
      state.controller.add(state.messages);
    }
    for (final state in _drafts.values) {
      state.draft = null;
      state.controller.add(null);
    }
  }

  void _applyHistory(int chatId, Map<String, dynamic> response) {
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

    final index = state.messages.indexWhere((message) => message.id == messageId);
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

    final draft =
        _parseDraft(chatId, update['draft_message'] as Map<String, dynamic>?);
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
    if (!message.hasPhoto || message.mediaFileId == null || message.mediaLocalPath != null) {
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
      MessageSearchFilter.files => {
          '@type': 'searchMessagesFilterDocument',
        },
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
    final formattedCaption = caption == null || caption.isEmpty
        ? null
        : {
            '@type': 'formattedText',
            'text': caption,
          };

    switch (kind) {
      case AttachmentSendKind.image:
        return {
          '@type': 'inputMessagePhoto',
          'photo': {
            '@type': 'inputFileLocal',
            'path': filePath,
          },
          'thumbnail': null,
          'added_sticker_file_ids': const [],
          'width': 0,
          'height': 0,
          'caption': formattedCaption,
          'show_caption_above_media': false,
          'self_destruct_type': null,
          'has_spoiler': false,
        };
      case AttachmentSendKind.video:
        return {
          '@type': 'inputMessageVideo',
          'video': {
            '@type': 'inputFileLocal',
            'path': filePath,
          },
          'thumbnail': null,
          'added_sticker_file_ids': const [],
          'duration': 0,
          'width': 0,
          'height': 0,
          'supports_streaming': true,
          'caption': formattedCaption,
          'show_caption_above_media': false,
          'self_destruct_type': null,
          'has_spoiler': false,
        };
      case AttachmentSendKind.document:
        return {
          '@type': 'inputMessageDocument',
          'document': {
            '@type': 'inputFileLocal',
            'path': filePath,
          },
          'thumbnail': null,
          'disable_content_type_detection': false,
          'caption': formattedCaption,
        };
    }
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
    final parsed = _parseContent(content);
    return current.copyWith(
      text: parsed.text,
      kind: parsed.kind,
      mediaFileId: parsed.mediaFileId,
      mediaLocalPath: parsed.mediaLocalPath,
      mediaFileName: parsed.mediaFileName,
      mediaDurationSeconds: parsed.mediaDurationSeconds,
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
    final parsedContent = _parseContent(content);
    final replyTo = data['reply_to'] as Map<String, dynamic>?;

    return ChatMessage(
      id: id,
      chatId: chatId,
      senderId: (sender?['user_id'] ?? sender?['chat_id'] ?? 0) as int,
      text: parsedContent.text,
      date: data['date'] as int? ?? 0,
      isOutgoing: data['is_outgoing'] as bool? ?? false,
      kind: parsedContent.kind,
      canDeleteForSelf: true,
      canDeleteForAll: data['is_outgoing'] as bool? ?? false,
      canEdit: (data['is_outgoing'] as bool? ?? false) &&
          parsedContent.kind == ChatMessageKind.text,
      canForward: parsedContent.kind != ChatMessageKind.service,
      mediaFileId: parsedContent.mediaFileId,
      mediaLocalPath: parsedContent.mediaLocalPath,
      mediaFileName: parsedContent.mediaFileName,
      mediaDurationSeconds: parsedContent.mediaDurationSeconds,
      replyToMessageId: _replyToMessageId(replyTo),
      replyPreview: _replyPreview(replyTo),
    );
  }

  _ParsedContent _parseContent(Map<String, dynamic>? content) {
    final contentType = content?['@type'] as String?;
    switch (contentType) {
      case 'messageText':
        final text = (content?['text'] as Map<String, dynamic>?)?['text'] as String? ?? '';
        return _ParsedContent(ChatMessageKind.text, text);
      case 'messagePhoto':
        final caption = (content?['caption'] as Map<String, dynamic>?)?['text'] as String? ?? '';
        final sizes = (content?['photo'] as Map<String, dynamic>?)?['sizes'] as List<dynamic>? ??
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
        final caption = (content?['caption'] as Map<String, dynamic>?)?['text'] as String? ?? '';
        final video = content?['video'] as Map<String, dynamic>?;
        final file = video?['video'] as Map<String, dynamic>?;
        final fileName = video?['file_name'] as String?;
        return _ParsedContent(
          ChatMessageKind.video,
          caption.isEmpty ? (fileName?.isNotEmpty == true ? fileName! : 'Video') : caption,
          mediaFileId: file?['id'] as int?,
          mediaLocalPath: _completedPath(file),
          mediaFileName: fileName?.isNotEmpty == true ? fileName : 'Video',
          mediaDurationSeconds: video?['duration'] as int?,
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
        return _ParsedContent(
          ChatMessageKind.audio,
          label.isEmpty ? 'Audio' : label,
        );
      case 'messageVoiceNote':
        return const _ParsedContent(ChatMessageKind.voiceNote, 'Voice message');
      case 'messageVideoNote':
        return const _ParsedContent(ChatMessageKind.videoNote, 'Video message');
      case 'messageSticker':
        final emoji = (content?['sticker'] as Map<String, dynamic>?)?['emoji'] as String? ?? '';
        return _ParsedContent(
          ChatMessageKind.sticker,
          emoji.isEmpty ? 'Sticker' : '$emoji Sticker',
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
        (inputMessageText?['text'] as Map<String, dynamic>?)?['text'] as String? ??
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
    final quoteText = (quote?['text'] as Map<String, dynamic>?)?['text'] as String?;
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
  Future<void> downloadMedia(ChatMessage message) async {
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
  Future<ChatDraft?> loadDraft(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> loadInitialMessages(int chatId) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Future<void> loadOlderMessages(int chatId, {required int fromMessageId}) async {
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
  Future<void> sendTextMessage({
    required int chatId,
    required String text,
    int? replyToMessageId,
  }) async {
    throw UnsupportedError('Message repository is not available here.');
  }

  @override
  Stream<ChatDraft?> watchDraft(int chatId) => const Stream.empty();

  @override
  Stream<List<ChatMessage>> watchMessages(int chatId) => const Stream.empty();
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
  });

  final ChatMessageKind kind;
  final String text;
  final int? mediaFileId;
  final String? mediaLocalPath;
  final String? mediaFileName;
  final int? mediaDurationSeconds;
}
