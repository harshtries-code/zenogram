import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/stories/data/stories_repository.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';

enum StoriesStatus {
  bootstrapping,
  signedOut,
  unsupported,
  loading,
  ready,
  empty,
  error,
}

class StoriesController extends ChangeNotifier {
  StoriesController({
    required AuthController authController,
    required ChatRepository chatRepository,
    required StoriesRepository storiesRepository,
  })  : _authController = authController,
        _chatRepository = chatRepository,
        _storiesRepository = storiesRepository;

  factory StoriesController.instance() {
    return _instance ??= StoriesController(
      authController: AuthController.instance(),
      chatRepository: TelegramChatRepository.instance(),
      storiesRepository: TelegramStoriesRepository.instance(),
    );
  }

  static StoriesController? _instance;

  final AuthController _authController;
  final ChatRepository _chatRepository;
  final StoriesRepository _storiesRepository;

  StreamSubscription<List<StoryPreview>>? _storiesSubscription;
  StreamSubscription<List<ChatSummary>>? _chatsSubscription;
  List<ChatSummary> _chats = const [];
  List<StoryPreview> _previews = const [];
  StoriesStatus _status = StoriesStatus.bootstrapping;
  String? _errorMessage;
  bool _initialized = false;

  StoriesStatus get status => _status;
  List<StoryPreview> get previews => _previews;
  String? get errorMessage => _errorMessage;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _chats = _chatRepository.currentChats;
    _previews = _storiesRepository.currentPreviews;
    _authController.addListener(_handleAuthChanged);
    _storiesSubscription = _storiesRepository.watchPreviews().listen(
      (previews) {
        _previews = previews;
        _errorMessage = null;
        _recomputeStatus();
        notifyListeners();
      },
      onError: (Object error) {
        _errorMessage = error.toString();
        _status = StoriesStatus.error;
        notifyListeners();
      },
    );
    _chatsSubscription = _chatRepository.watchChats().listen(
      (chats) {
        _chats = chats;
        if (_authController.stage == ZenogramAuthStage.authenticated) {
          unawaited(refresh());
        } else {
          notifyListeners();
        }
      },
    );
    _initialized = true;
    await refresh();
  }

  Future<void> refresh() async {
    switch (_authController.stage) {
      case ZenogramAuthStage.configurationMissing:
      case ZenogramAuthStage.unsupportedPlatform:
        _status = StoriesStatus.unsupported;
        notifyListeners();
        return;
      case ZenogramAuthStage.bootstrapping:
        _status = StoriesStatus.bootstrapping;
        notifyListeners();
        return;
      case ZenogramAuthStage.loggedOut:
      case ZenogramAuthStage.awaitingPhoneNumber:
      case ZenogramAuthStage.awaitingCode:
      case ZenogramAuthStage.awaitingPassword:
        _previews = const [];
        _status = StoriesStatus.signedOut;
        notifyListeners();
        return;
      case ZenogramAuthStage.authenticated:
        _status = StoriesStatus.loading;
        _errorMessage = null;
        notifyListeners();
        try {
          await _storiesRepository.refreshForChats(_chats);
          _previews = _storiesRepository.currentPreviews;
          _recomputeStatus();
        } catch (error) {
          _errorMessage = error.toString();
          _status = StoriesStatus.error;
        }
        notifyListeners();
        return;
    }
  }

  Future<StoryDetail?> loadStory({
    required int senderChatId,
    required int storyId,
  }) {
    return _storiesRepository.loadStory(
      senderChatId: senderChatId,
      storyId: storyId,
    );
  }

  Future<void> downloadStoryMedia(StoryDetail story) {
    return _storiesRepository.downloadStoryMedia(story);
  }

  @override
  void dispose() {
    _authController.removeListener(_handleAuthChanged);
    _storiesSubscription?.cancel();
    _chatsSubscription?.cancel();
    super.dispose();
  }

  void _handleAuthChanged() {
    unawaited(refresh());
  }

  void _recomputeStatus() {
    if (_errorMessage != null) {
      _status = StoriesStatus.error;
      return;
    }
    _status = _previews.isEmpty ? StoriesStatus.empty : StoriesStatus.ready;
  }
}
