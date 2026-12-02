import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/chats/domain/chat_history.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/data/telegram_message_repository.dart';
import 'package:zenogram/features/messages/domain/auto_delete_timer.dart';
import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/message_translation.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';
import 'package:zenogram/features/messages/domain/message_selection.dart';
import 'package:zenogram/features/messages/domain/poll_composer.dart';
import 'package:zenogram/features/messages/domain/reaction_choice.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';

class ChatThreadController extends ChangeNotifier {
  ChatThreadController({
    required this.chat,
    required MessageRepository repository,
  }) : _repository = repository;

  final ChatSummary chat;
  final MessageRepository _repository;

  factory ChatThreadController.forChat(ChatSummary chat) {
    return ChatThreadController(
      chat: chat,
      repository: TelegramMessageRepository.instance(),
    );
  }

  StreamSubscription<List<ChatMessage>>? _messagesSubscription;
  StreamSubscription<ChatDraft?>? _draftSubscription;
  StreamSubscription<String>? _sendErrorsSubscription;
  StreamSubscription<String?>? _typingSubscription;
  Timer? _draftDebounce;
  List<ChatMessage> _messages = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _loadingHistory = false;
  bool _historyExhausted = false;
  bool _busy = false;
  String? _lastError;
  ChatMessage? _replyTarget;
  ChatMessage? _editingMessage;
  ChatMessage? _pinnedMessage;
  String _draftText = '';
  String _subtitle = '';
  String? _typingText;
  bool? _isBlocked;
  int? _highlightedMessageId;
  Timer? _highlightTimer;
  MessageSelection _selection = const MessageSelection();
  final Map<int, String> _customEmojiPaths = {};
  final Set<int> _customEmojiLoading = {};
  List<ChatMessage> _scheduledMessages = const [];
  int _autoDeleteSeconds = 0;
  bool _disposed = false;

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get isLoadingHistory => _loadingHistory;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  ChatMessage? get replyTarget => _replyTarget;
  ChatMessage? get editingMessage => _editingMessage;
  ChatMessage? get pinnedMessage => _pinnedMessage;
  String get draftText => _draftText;
  bool? get isBlocked => _isBlocked;
  String get subtitle {
    final typing = _typingText;
    if (typing != null && typing.isNotEmpty) {
      return typing;
    }
    return _subtitle;
  }

  int? get highlightedMessageId => _highlightedMessageId;

  MessageSelection get selection => _selection;

  List<ChatMessage> get scheduledMessages => _scheduledMessages;

  int get autoDeleteSeconds => _autoDeleteSeconds;

  String get autoDeleteDescription => autoDeleteLabel(_autoDeleteSeconds);

  void toggleSelection(int messageId) {
    _selection = _selection.toggle(messageId);
    notifyListeners();
  }

  void clearSelection() {
    if (_selection.isActive) {
      _selection = _selection.clear();
      notifyListeners();
    }
  }

  int indexOfMessage(int messageId) {
    return _messages.indexWhere((message) => message.id == messageId);
  }

  bool isMessageRead(ChatMessage message) {
    if (!message.isOutgoing || message.isPending) {
      return false;
    }
    return message.id <= _repository.lastReadOutboxId(chat.chatId);
  }

  String? senderNameFor(ChatMessage message) {
    if (message.isOutgoing || message.senderId == 0) {
      return null;
    }
    return _repository.cachedSenderName(message.senderId);
  }

  Future<void> initialize() async {
    _messages = _repository.currentMessages(chat.chatId);
    _draftText = _repository.currentDraft(chat.chatId)?.text ?? '';
    _messagesSubscription = _repository.watchMessages(chat.chatId).listen((
      messages,
    ) {
      _messages = messages;
      _loading = false;
      _lastError = null;
      notifyListeners();
    });
    _sendErrorsSubscription = _repository.watchSendErrors().listen((message) {
      _lastError = message;
      notifyListeners();
    });
    _typingSubscription = _repository.watchTypingText(chat.chatId).listen((
      text,
    ) {
      _typingText = text;
      notifyListeners();
    });
    _draftSubscription = _repository.watchDraft(chat.chatId).listen((draft) {
      _draftText = draft?.text ?? '';
      final replyId = draft?.replyToMessageId;
      if (_replyTarget == null && _editingMessage == null && replyId != null) {
        for (final message in _messages) {
          if (message.id == replyId) {
            _replyTarget = message;
            break;
          }
        }
      }
      notifyListeners();
    });

    try {
      await _repository.openChat(chat.chatId);
      await _repository.loadInitialMessages(chat.chatId);
      final draft = await _repository.loadDraft(chat.chatId);
      _draftText = draft?.text ?? _draftText;
      _pinnedMessage = await _repository.loadPinnedMessage(chat.chatId);
      _subtitle = await _repository.loadChatSubtitle(chat.chatId);
      try {
        _autoDeleteSeconds = await _repository.loadAutoDeleteSeconds(
          chat.chatId,
        );
      } catch (_) {
        _autoDeleteSeconds = 0;
      }
      final peerUserId = chat.peerUserId;
      if (peerUserId != null) {
        try {
          _isBlocked = await _repository.isUserBlocked(peerUserId);
        } catch (_) {
          _isBlocked = null;
        }
      }
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadOlderMessages() async {
    if (_loadingMore || _loadingHistory || _historyExhausted) {
      return;
    }
    if (_messages.isEmpty) {
      return;
    }

    _loadingMore = true;
    notifyListeners();
    try {
      final before = _messages.length;
      final fromId = _messages.last.id;
      _messages = await _repository.loadOlderMessages(
        chat.chatId,
        fromMessageId: fromId,
      );
      if (_messages.length <= before) {
        _historyExhausted = true;
      }
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadAllOlderMessages() async {
    if (_loadingHistory) {
      return;
    }
    _loadingHistory = true;
    notifyListeners();
    try {
      var guard = 0;
      while (!_historyExhausted && guard < 40) {
        guard += 1;
        final before = _messages.length;
        if (_messages.isEmpty) {
          return;
        }
        final fromId = _messages.last.id;
        _messages = await _repository.loadOlderMessages(
          chat.chatId,
          fromMessageId: fromId,
        );
        if (_messages.length <= before) {
          _historyExhausted = true;
        }
        notifyListeners();
      }
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loadingHistory = false;
      notifyListeners();
    }
  }

  /// Ensures [messageId] is loaded and marks it for highlight.
  ///
  /// Returns the list index of the message, or -1 when it cannot be
  /// resolved. The UI performs the actual scroll.
  Future<int> jumpToMessage(int messageId) async {
    var index = indexOfMessage(messageId);
    if (index == -1) {
      try {
        _messages = await _repository.loadMessagesAround(
          chat.chatId,
          messageId,
        );
        _historyExhausted = false;
        index = indexOfMessage(messageId);
      } catch (error) {
        _lastError = error.toString();
        notifyListeners();
        return -1;
      }
      if (index == -1) {
        _lastError = 'That message is no longer available.';
        notifyListeners();
        return -1;
      }
    }

    _highlightedMessageId = messageId;
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 3), () {
      _highlightedMessageId = null;
      notifyListeners();
    });
    notifyListeners();
    return index;
  }

  void beginReply(ChatMessage message) {
    _replyTarget = message;
    _editingMessage = null;
    _persistDraftSoon();
    notifyListeners();
  }

  String beginEdit(ChatMessage message) {
    _editingMessage = message;
    _replyTarget = null;
    notifyListeners();
    return message.text;
  }

  void updateDraft(String text) {
    _draftText = text;
    unawaited(
      _repository.sendTypingAction(chat.chatId, typing: text.trim().isNotEmpty),
    );
    _persistDraftSoon();
  }

  Future<List<ChatMessage>> searchMessages(
    String query, {
    MessageSearchFilter filter = MessageSearchFilter.any,
  }) {
    return _repository.searchMessages(
      chatId: chat.chatId,
      query: query,
      filter: filter,
    );
  }

  void clearComposerMode() {
    if (_replyTarget == null && _editingMessage == null) {
      return;
    }
    _replyTarget = null;
    _editingMessage = null;
    _persistDraftSoon();
    notifyListeners();
  }

  Future<void> submit(String text) async {
    final normalized = text.trim();
    if (normalized.isEmpty || _busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      if (_editingMessage != null) {
        await _repository.editTextMessage(
          chatId: chat.chatId,
          messageId: _editingMessage!.id,
          text: normalized,
        );
      } else {
        await _repository.sendTextMessage(
          chatId: chat.chatId,
          text: normalized,
          replyToMessageId: _replyTarget?.id,
        );
      }
      _replyTarget = null;
      _editingMessage = null;
      _draftText = '';
      unawaited(_repository.sendTypingAction(chat.chatId, typing: false));
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> sendAttachment({
    required String filePath,
    required AttachmentSendKind kind,
    String? caption,
  }) async {
    if (_busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.sendAttachment(
        chatId: chat.chatId,
        filePath: filePath,
        kind: kind,
        replyToMessageId: _replyTarget?.id,
        caption: caption,
      );
      _replyTarget = null;
      _editingMessage = null;
      _draftText = '';
      unawaited(_repository.sendTypingAction(chat.chatId, typing: false));
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> sendContact({
    required String phoneNumber,
    required String firstName,
    String lastName = '',
  }) async {
    if (_busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.sendContactMessage(
        chatId: chat.chatId,
        phoneNumber: phoneNumber,
        firstName: firstName,
        lastName: lastName,
        replyToMessageId: _replyTarget?.id,
      );
      _replyTarget = null;
      _editingMessage = null;
      _draftText = '';
      unawaited(_repository.sendTypingAction(chat.chatId, typing: false));
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> ensureMediaDownloaded(ChatMessage message) {
    return _repository.downloadMedia(message);
  }

  Future<String> ensureMediaPath(ChatMessage message) {
    return _repository.downloadMediaAndWait(message);
  }

  Future<void> deleteMessage(
    ChatMessage message, {
    required bool revoke,
  }) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.deleteMessage(
        chatId: chat.chatId,
        messageId: message.id,
        revoke: revoke,
      );
      if (_editingMessage?.id == message.id || _replyTarget?.id == message.id) {
        clearComposerMode();
      }
      if (_selection.contains(message.id)) {
        _selection = _selection.toggle(message.id);
      }
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> forwardMessage(ChatMessage message, int toChatId) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.forwardMessage(
        fromChatId: chat.chatId,
        toChatId: toChatId,
        messageId: message.id,
      );
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> submitScheduled(String text, DateTime sendAt) async {
    final normalized = text.trim();
    if (normalized.isEmpty || _busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.sendTextMessage(
        chatId: chat.chatId,
        text: normalized,
        replyToMessageId: _replyTarget?.id,
        scheduledAt: sendAt,
      );
      _replyTarget = null;
      _editingMessage = null;
      _draftText = '';
      unawaited(_repository.sendTypingAction(chat.chatId, typing: false));
      _scheduledMessages = await _repository.loadScheduledMessages(chat.chatId);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> setAutoDeleteSeconds(int seconds) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.setAutoDeleteSeconds(
        chatId: chat.chatId,
        seconds: seconds,
      );
      _autoDeleteSeconds = seconds;
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshScheduledMessages() async {
    try {
      _scheduledMessages = await _repository.loadScheduledMessages(chat.chatId);
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<void> deleteScheduledMessage(ChatMessage message) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.deleteScheduledMessage(
        chatId: chat.chatId,
        messageId: message.id,
      );
      _scheduledMessages = _scheduledMessages
          .where((entry) => entry.id != message.id)
          .toList(growable: false);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> editScheduledMessage(ChatMessage message, String text) async {
    final normalized = text.trim();
    if (normalized.isEmpty || _busy) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.editScheduledMessage(
        chatId: chat.chatId,
        messageId: message.id,
        text: normalized,
      );
      _scheduledMessages = await _repository.loadScheduledMessages(chat.chatId);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Moves a scheduled message, or sends it now when [sendAt] is null.
  Future<void> rescheduleMessage(ChatMessage message, DateTime? sendAt) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.rescheduleMessage(
        chatId: chat.chatId,
        messageId: message.id,
        sendAt: sendAt,
      );
      _scheduledMessages = await _repository.loadScheduledMessages(chat.chatId);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> sendSticker(StickerItem sticker) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.sendStickerMessage(
        chatId: chat.chatId,
        stickerFileId: sticker.fileId,
        width: sticker.width,
        height: sticker.height,
        emoji: sticker.emoji,
      );
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> submitPoll(PollDraft draft) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.sendPollMessage(chatId: chat.chatId, draft: draft);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> deleteSelected({required bool revoke}) async {
    final messageIds = _selection.ordered();
    if (messageIds.isEmpty) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.deleteMessages(
        chatId: chat.chatId,
        messageIds: messageIds,
        revoke: revoke,
      );
      final removed = messageIds.toSet();
      if ((_editingMessage != null && removed.contains(_editingMessage!.id)) ||
          (_replyTarget != null && removed.contains(_replyTarget!.id))) {
        clearComposerMode();
      }
      _selection = _selection.clear();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> forwardSelected(int toChatId) async {
    final messageIds = _selection.ordered();
    if (messageIds.isEmpty) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.forwardMessages(
        fromChatId: chat.chatId,
        toChatId: toChatId,
        messageIds: messageIds,
      );
      _selection = _selection.clear();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> voteInPoll(ChatMessage message, int optionIndex) async {
    if (_busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.voteInPoll(
        chatId: chat.chatId,
        messageId: message.id,
        optionIds: resolveVoteOptionIds(message.poll, optionIndex),
      );
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<ResolvedPollVoters> pollVoters(ChatMessage message, int optionId) {
    return _repository.pollVoters(
      chatId: chat.chatId,
      messageId: message.id,
      optionId: optionId,
    );
  }

  Future<ChatSummary?> loadDiscussionChat() async {
    try {
      return await _repository.discussionChatFor(chat.chatId);
    } catch (_) {
      return null;
    }
  }

  Future<void> stopPoll(ChatMessage message) async {
    if (_busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.stopPoll(chatId: chat.chatId, messageId: message.id);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> toggleReaction(
    ChatMessage message,
    ReactionChoice reaction,
    bool activeNow,
  ) async {
    try {
      await _repository.toggleReaction(
        chatId: chat.chatId,
        messageId: message.id,
        reaction: reaction,
        activeNow: activeNow,
      );
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<List<ReactionChoice>> availableReactions(ChatMessage message) {
    return _repository.getAvailableReactions(
      chatId: chat.chatId,
      messageId: message.id,
    );
  }

  Future<Map<int, String>> customEmojiPaths(List<int> customEmojiIds) {
    return _repository.getCustomEmojiPaths(customEmojiIds);
  }

  Map<int, String> get cachedCustomEmojiPaths =>
      Map<int, String>.unmodifiable(_customEmojiPaths);

  Future<void> ensureCustomEmojiPaths(Iterable<int> customEmojiIds) async {
    final missing = customEmojiIds
        .where(
          (id) =>
              !_customEmojiPaths.containsKey(id) &&
              !_customEmojiLoading.contains(id),
        )
        .toSet();
    if (missing.isEmpty) {
      return;
    }
    _customEmojiLoading.addAll(missing);
    try {
      final paths = await _repository.getCustomEmojiPaths(missing.toList());
      _customEmojiPaths.addAll(paths);
      notifyListeners();
    } catch (_) {
      // Thumbnails stay placeholders; the reactions still toggle.
    } finally {
      _customEmojiLoading.removeAll(missing);
    }
  }

  Future<bool> clearHistory({bool revoke = false}) async {
    try {
      await _repository.clearChatHistory(chat.chatId, revoke: revoke);
      _messages = const [];
      notifyListeners();
      return true;
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteOrLeave({bool revoke = false}) async {
    try {
      if (shouldLeaveOnDelete(chat.type)) {
        await _repository.leaveChat(chat.chatId);
      } else {
        await _repository.deleteChat(chat.chatId, revoke: revoke);
      }
      return true;
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
      return false;
    }
  }

  /// Translates a message, returning null and recording [_lastError] on
  /// failure.
  Future<String?> translateMessage(
    ChatMessage message,
    String languageCode,
  ) async {
    try {
      return await _repository.translateMessageText(
        chatId: chat.chatId,
        messageId: message.id,
        toLanguageCode: normalizeTranslationLanguageCode(languageCode),
      );
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> toggleBlock() async {
    final peerUserId = chat.peerUserId;
    if (peerUserId == null) {
      return;
    }
    try {
      final currentlyBlocked =
          _isBlocked ?? await _repository.isUserBlocked(peerUserId);
      await _repository.setUserBlocked(peerUserId, !currentlyBlocked);
      _isBlocked = !currentlyBlocked;
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  void _persistDraftSoon() {
    if (_editingMessage != null) {
      return;
    }

    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 260), () {
      _bestEffort(
        () => _repository.saveDraft(
          chatId: chat.chatId,
          text: _draftText,
          replyToMessageId: _replyTarget?.id,
        ),
      );
    });
    notifyListeners();
  }

  /// Best-effort background work (autosave, teardown): failures here
  /// must never surface as unhandled errors (logout, account switch,
  /// disposed bridge all race these calls).
  void _bestEffort(Future<void> Function() action) {
    unawaited(() async {
      try {
        await action();
      } catch (_) {}
    }());
  }

  @override
  void notifyListeners() {
    // In-flight TDLib calls outlive screen pops; dropping their
    // notifications beats crashing on a disposed controller.
    if (_disposed) {
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _draftDebounce?.cancel();
    _highlightTimer?.cancel();
    _bestEffort(() => _repository.closeChat(chat.chatId));
    _messagesSubscription?.cancel();
    _draftSubscription?.cancel();
    _sendErrorsSubscription?.cancel();
    _typingSubscription?.cancel();
    unawaited(_repository.sendTypingAction(chat.chatId, typing: false));
    super.dispose();
  }
}
