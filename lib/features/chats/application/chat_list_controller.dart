import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';

enum ChatListStatus {
  bootstrapping,
  configurationMissing,
  unsupportedPlatform,
  signedOut,
  loading,
  ready,
  empty,
  error,
}

class ChatListController extends ChangeNotifier {
  ChatListController({
    required AuthController authController,
    required ChatRepository repository,
  }) : _authController = authController,
       _repository = repository;

  factory ChatListController.instance() {
    return _instance ??= ChatListController(
      authController: AuthController.instance(),
      repository: TelegramChatRepository.instance(),
    );
  }

  static ChatListController? _instance;

  static const int archivedFolderId = -1;

  final AuthController _authController;
  final ChatRepository _repository;

  StreamSubscription<List<ChatSummary>>? _chatsSubscription;
  StreamSubscription<List<ChatFolderSummary>>? _foldersSubscription;
  ChatListFilter _filter = ChatListFilter.all;
  ChatListStatus _status = ChatListStatus.bootstrapping;
  List<ChatSummary> _chats = const [];
  List<ChatFolderSummary> _folders = const [];
  String? _errorMessage;
  bool _initialized = false;
  bool _loadingMore = false;
  bool _receivedFirstChatSnapshot = false;
  int? _selectedFolderId;

  ChatListFilter get filter => _filter;
  ChatListStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get initialized => _initialized;
  bool get isLoadingMore => _loadingMore;
  int? get selectedFolderId => _selectedFolderId;

  List<ChatFolderSummary> get availableFolders => [
    const ChatFolderSummary(
      folderId: archivedFolderId,
      title: 'Archived',
      iconName: 'archive',
      isArchived: true,
    ),
    ..._folders,
  ];

  List<ChatSummary> get visibleChats {
    Iterable<ChatSummary> chats = _chats;

    if (_selectedFolderId == archivedFolderId) {
      chats = chats.where((chat) => chat.isArchived);
    } else if (_selectedFolderId != null) {
      chats = chats.where((chat) => chat.folderIds.contains(_selectedFolderId));
    } else {
      chats = chats.where((chat) => !chat.isArchived);
    }

    return switch (_filter) {
      ChatListFilter.all => chats.toList(growable: false),
      ChatListFilter.contacts =>
        chats.where(_isContactLike).toList(growable: false),
      ChatListFilter.nonContacts =>
        chats.where((chat) => !_isContactLike(chat)).toList(growable: false),
      ChatListFilter.groups =>
        chats
            .where((chat) => chat.type == TelegramConversationType.group)
            .toList(growable: false),
      ChatListFilter.bots =>
        chats
            .where((chat) => chat.type == TelegramConversationType.bot)
            .toList(growable: false),
      ChatListFilter.channels =>
        chats
            .where((chat) => chat.type == TelegramConversationType.channel)
            .toList(growable: false),
    };
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _authController.addListener(_handleAuthChanged);
    _chats = _repository.currentChats;
    _folders = _repository.currentFolders;
    _receivedFirstChatSnapshot = _chats.isNotEmpty;
    _handleAuthChanged();
    _subscribeToChats();
    _subscribeToFolders();

    _initialized = true;
    notifyListeners();
  }

  void setFilter(ChatListFilter filter) {
    if (_filter == filter) {
      return;
    }
    _filter = filter;
    notifyListeners();
  }

  void selectFolder(int? folderId) {
    if (_selectedFolderId == folderId) {
      return;
    }
    _selectedFolderId = folderId;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_loadingMore) {
      return;
    }

    _loadingMore = true;
    notifyListeners();
    try {
      await _repository.loadMoreChats();
    } catch (error) {
      _errorMessage = error.toString();
      _status = ChatListStatus.error;
    } finally {
      _loadingMore = false;
      _recomputeStatus();
      notifyListeners();
    }
  }

  Future<void> togglePin(ChatSummary chat) {
    return _repository.setChatPinned(chat.chatId, !chat.isPinned);
  }

  Future<void> toggleMute(ChatSummary chat) {
    return _repository.setChatMuted(chat.chatId, !chat.isMuted);
  }

  Future<void> toggleArchive(ChatSummary chat) {
    return _repository.setChatArchived(chat.chatId, !chat.isArchived);
  }

  @override
  void dispose() {
    _authController.removeListener(_handleAuthChanged);
    _chatsSubscription?.cancel();
    _foldersSubscription?.cancel();
    super.dispose();
  }

  void _subscribeToChats() {
    _chatsSubscription = _repository.watchChats().listen(
      (chats) {
        _chats = chats;
        _receivedFirstChatSnapshot = true;
        _errorMessage = null;
        _recomputeStatus();
        notifyListeners();
      },
      onError: (Object error) {
        _errorMessage = error.toString();
        _status = ChatListStatus.error;
        notifyListeners();
      },
    );
  }

  void _subscribeToFolders() {
    _foldersSubscription = _repository.watchFolders().listen(
      (folders) {
        _folders = folders;
        notifyListeners();
      },
      onError: (Object error) {
        _errorMessage = error.toString();
        _status = ChatListStatus.error;
        notifyListeners();
      },
    );
  }

  void _handleAuthChanged() {
    if (_authController.stage != ZenogramAuthStage.authenticated) {
      _receivedFirstChatSnapshot = false;
    }
    _recomputeStatus();
    notifyListeners();
  }

  void _recomputeStatus() {
    switch (_authController.stage) {
      case ZenogramAuthStage.configurationMissing:
        _status = ChatListStatus.configurationMissing;
        return;
      case ZenogramAuthStage.unsupportedPlatform:
        _status = ChatListStatus.unsupportedPlatform;
        return;
      case ZenogramAuthStage.bootstrapping:
        _status = ChatListStatus.bootstrapping;
        return;
      case ZenogramAuthStage.loggedOut:
      case ZenogramAuthStage.awaitingPhoneNumber:
      case ZenogramAuthStage.awaitingCode:
      case ZenogramAuthStage.awaitingPassword:
        _status = ChatListStatus.signedOut;
        return;
      case ZenogramAuthStage.authenticated:
        if (_errorMessage != null) {
          _status = ChatListStatus.error;
        } else if (!_receivedFirstChatSnapshot && _chats.isEmpty) {
          _status = ChatListStatus.loading;
        } else if (_chats.isEmpty) {
          _status = ChatListStatus.empty;
        } else {
          _status = ChatListStatus.ready;
        }
        return;
    }
  }

  bool _isContactLike(ChatSummary chat) {
    return chat.type == TelegramConversationType.privateChat ||
        chat.title == 'Saved Messages';
  }
}
