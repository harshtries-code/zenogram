import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/data/telegram_message_repository.dart';
import 'package:zenogram/features/messages/domain/chat_draft.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';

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
  Timer? _draftDebounce;
  List<ChatMessage> _messages = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _busy = false;
  String? _lastError;
  ChatMessage? _replyTarget;
  ChatMessage? _editingMessage;
  ChatMessage? _pinnedMessage;
  String _draftText = '';

  List<ChatMessage> get messages => _messages;
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  ChatMessage? get replyTarget => _replyTarget;
  ChatMessage? get editingMessage => _editingMessage;
  ChatMessage? get pinnedMessage => _pinnedMessage;
  String get draftText => _draftText;

  Future<void> initialize() async {
    _messages = _repository.currentMessages(chat.chatId);
    _draftText = _repository.currentDraft(chat.chatId)?.text ?? '';
    _messagesSubscription = _repository.watchMessages(chat.chatId).listen((messages) {
      _messages = messages;
      _loading = false;
      _lastError = null;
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

    await _repository.openChat(chat.chatId);
    try {
      await _repository.loadInitialMessages(chat.chatId);
      final draft = await _repository.loadDraft(chat.chatId);
      _draftText = draft?.text ?? _draftText;
      _pinnedMessage = await _repository.loadPinnedMessage(chat.chatId);
    } catch (error) {
      _lastError = error.toString();
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadOlderMessages() async {
    if (_loadingMore || _messages.isEmpty) {
      return;
    }

    _loadingMore = true;
    notifyListeners();
    try {
      await _repository.loadOlderMessages(
        chat.chatId,
        fromMessageId: _messages.last.id,
      );
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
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

  Future<void> deleteMessage(ChatMessage message, {required bool revoke}) async {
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

  void _persistDraftSoon() {
    if (_editingMessage != null) {
      return;
    }

    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 260), () {
      unawaited(
        _repository.saveDraft(
          chatId: chat.chatId,
          text: _draftText,
          replyToMessageId: _replyTarget?.id,
        ),
      );
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    unawaited(_repository.closeChat(chat.chatId));
    _messagesSubscription?.cancel();
    _draftSubscription?.cancel();
    super.dispose();
  }
}
