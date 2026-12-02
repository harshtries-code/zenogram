import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/data/telegram_message_repository.dart';
import 'package:zenogram/features/search/domain/global_search_result.dart';

enum GlobalSearchStatus { idle, loading, ready, empty, error }

class GlobalSearchController extends ChangeNotifier {
  GlobalSearchController({
    required AuthController authController,
    required ChatRepository chatRepository,
    required MessageRepository messageRepository,
  }) : _authController = authController,
       _chatRepository = chatRepository,
       _messageRepository = messageRepository;

  factory GlobalSearchController.instance() {
    return _instance ??= GlobalSearchController(
      authController: AuthController.instance(),
      chatRepository: TelegramChatRepository.instance(),
      messageRepository: TelegramMessageRepository.instance(),
    );
  }

  static GlobalSearchController? _instance;

  final AuthController _authController;
  final ChatRepository _chatRepository;
  final MessageRepository _messageRepository;

  StreamSubscription<List<ChatSummary>>? _chatsSubscription;
  Timer? _debounce;
  List<ChatSummary> _allChats = const [];
  GlobalSearchStatus _status = GlobalSearchStatus.idle;
  GlobalSearchFilter _filter = GlobalSearchFilter.all;
  GlobalSearchResult _result = GlobalSearchResult.empty;
  String _query = '';
  String? _errorMessage;
  bool _initialized = false;

  GlobalSearchStatus get status => _status;
  GlobalSearchFilter get filter => _filter;
  GlobalSearchResult get result => _result;
  String get query => _query;
  String? get errorMessage => _errorMessage;
  bool get initialized => _initialized;

  List<ChatSummary> get recentChats =>
      _allChats.take(8).toList(growable: false);

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _allChats = _chatRepository.currentChats;
    _authController.addListener(_handleAuthChanged);
    _chatsSubscription = _chatRepository.watchChats().listen((chats) {
      _allChats = chats;
      if (_query.trim().isEmpty) {
        notifyListeners();
      } else {
        unawaited(_performSearch());
      }
    });
    _initialized = true;
    notifyListeners();
  }

  void updateQuery(String value) {
    if (_query == value) {
      return;
    }

    _query = value;
    _debounce?.cancel();
    if (_query.trim().isEmpty) {
      _status = GlobalSearchStatus.idle;
      _result = GlobalSearchResult.empty;
      _errorMessage = null;
      notifyListeners();
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 220), () {
      unawaited(_performSearch());
    });
    notifyListeners();
  }

  void setFilter(GlobalSearchFilter filter) {
    if (_filter == filter) {
      return;
    }
    _filter = filter;
    if (_query.trim().isEmpty) {
      notifyListeners();
      return;
    }
    unawaited(_performSearch());
  }

  void clear() {
    _debounce?.cancel();
    _query = '';
    _result = GlobalSearchResult.empty;
    _errorMessage = null;
    _status = GlobalSearchStatus.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _authController.removeListener(_handleAuthChanged);
    _chatsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _performSearch() async {
    if (_query.trim().isEmpty) {
      _status = GlobalSearchStatus.idle;
      _result = GlobalSearchResult.empty;
      _errorMessage = null;
      notifyListeners();
      return;
    }

    _status = GlobalSearchStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final normalized = _query.trim().toLowerCase();
      final chatResults = switch (_filter) {
        GlobalSearchFilter.messages ||
        GlobalSearchFilter.media ||
        GlobalSearchFilter.files => const <ChatSummary>[],
        _ =>
          _allChats
              .where(
                (chat) =>
                    chat.title.toLowerCase().contains(normalized) ||
                    chat.preview.toLowerCase().contains(normalized),
              )
              .take(12)
              .toList(growable: false),
      };

      final messageResults = switch (_filter) {
        GlobalSearchFilter.chats => const <GlobalMessageSearchHit>[],
        _ =>
          (await _messageRepository.searchMessages(
                query: _query,
                filter: _messageFilterForGlobalFilter(_filter),
              ))
              .map(
                (message) => GlobalMessageSearchHit(
                  chat: _chatForMessage(message),
                  message: message,
                ),
              )
              .toList(growable: false),
      };

      _result = GlobalSearchResult(
        chatResults: chatResults,
        messageResults: messageResults,
      );
      _status = _result.isEmpty
          ? GlobalSearchStatus.empty
          : GlobalSearchStatus.ready;
    } catch (error) {
      _errorMessage = error.toString();
      _status = GlobalSearchStatus.error;
    }
    notifyListeners();
  }

  MessageSearchFilter _messageFilterForGlobalFilter(GlobalSearchFilter filter) {
    return switch (filter) {
      GlobalSearchFilter.media => MessageSearchFilter.media,
      GlobalSearchFilter.files => MessageSearchFilter.files,
      _ => MessageSearchFilter.any,
    };
  }

  ChatSummary _chatForMessage(ChatMessage message) {
    return _allChats.firstWhere(
      (chat) => chat.chatId == message.chatId,
      orElse: () => ChatSummary(
        chatId: message.chatId,
        title: 'Chat ${message.chatId}',
        preview: '',
        timestampLabel: '',
        unreadCount: 0,
        avatarLabel: '?',
        avatarColor: const Color(0xFF2AABEE),
        type: TelegramConversationType.privateChat,
        isMuted: false,
        isPinned: false,
        isArchived: false,
        folderIds: const [],
      ),
    );
  }

  void _handleAuthChanged() {
    if (_authController.stage != ZenogramAuthStage.authenticated) {
      clear();
    }
  }
}
