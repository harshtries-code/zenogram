import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/stories/data/stories_repository.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';
import 'package:zenogram/features/stories/domain/story_stealth.dart';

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
  }) : _authController = authController,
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
  StreamSubscription<StoryStealthState>? _stealthSubscription;
  List<ChatSummary> _chats = const [];
  List<StoryPreview> _previews = const [];
  StoriesStatus _status = StoriesStatus.bootstrapping;
  String? _errorMessage;
  bool _initialized = false;
  bool _posting = false;
  String? _postError;
  StoryStealthState _stealth = const StoryStealthState.unknown();
  String? _stealthError;
  bool _activatingStealth = false;
  List<StoryDetail> _archive = const [];
  bool _archiveLoading = false;
  bool _archiveHasMore = true;
  String? _archiveError;

  StoriesStatus get status => _status;
  List<StoryPreview> get previews => _previews;
  String? get errorMessage => _errorMessage;
  bool get initialized => _initialized;
  bool get isPosting => _posting;
  String? get postError => _postError;
  StoryStealthState get stealth => _stealth;
  String? get stealthError => _stealthError;
  bool get isActivatingStealth => _activatingStealth;
  List<StoryDetail> get archive => _archive;
  bool get isArchiveLoading => _archiveLoading;
  bool get archiveHasMore => _archiveHasMore;
  String? get archiveError => _archiveError;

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
    _chatsSubscription = _chatRepository.watchChats().listen((chats) {
      _chats = chats;
      if (_authController.stage == ZenogramAuthStage.authenticated) {
        unawaited(refresh());
      } else {
        notifyListeners();
      }
    });
    _stealth = _storiesRepository.currentStealth;
    _stealthSubscription = _storiesRepository.watchStealth().listen((stealth) {
      _stealth = stealth;
      _stealthError = null;
      notifyListeners();
    });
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
        await _refreshStealthQuietly();
        return;
    }
  }

  /// Reloads stealth state without touching the story list status.
  Future<void> _refreshStealthQuietly() async {
    try {
      _stealth = await _storiesRepository.refreshStealth();
      _stealthError = null;
    } catch (error) {
      _stealthError = error.toString();
    }
    notifyListeners();
  }

  /// Enables stealth mode. Returns false (and records [stealthError])
  /// when the server refuses, e.g. without Telegram Premium.
  Future<bool> activateStealth() async {
    if (_activatingStealth) {
      return false;
    }
    _activatingStealth = true;
    _stealthError = null;
    notifyListeners();
    try {
      await _storiesRepository.activateStealth();
      _stealth = _storiesRepository.currentStealth;
      return true;
    } catch (error) {
      _stealthError = error.toString();
      return false;
    } finally {
      _activatingStealth = false;
      notifyListeners();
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

  Future<void> refreshArchive() async {
    _archive = const [];
    _archiveHasMore = true;
    _archiveError = null;
    notifyListeners();
    await loadMoreArchive();
  }

  Future<void> loadMoreArchive() async {
    if (_archiveLoading || !_archiveHasMore) {
      return;
    }
    _archiveLoading = true;
    _archiveError = null;
    notifyListeners();
    try {
      final fromStoryId = _archive.isEmpty ? 0 : _archive.last.storyId;
      final page = await _storiesRepository.loadOwnArchive(
        fromStoryId: fromStoryId,
      );
      _archive = [..._archive, ...page.stories];
      _archiveHasMore = page.hasMore;
    } catch (error) {
      _archiveError = error.toString();
    } finally {
      _archiveLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteArchivedStory(StoryDetail story) async {
    try {
      await _storiesRepository.deleteStory(
        senderChatId: story.senderChatId,
        storyId: story.storyId,
      );
      _archive = _archive
          .where((entry) => entry.storyId != story.storyId)
          .toList(growable: false);
      notifyListeners();
      return true;
    } catch (error) {
      _archiveError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> editArchivedStoryCaption(
    StoryDetail story,
    String caption,
  ) async {
    try {
      await _storiesRepository.editStoryCaption(
        senderChatId: story.senderChatId,
        storyId: story.storyId,
        caption: caption.trim(),
      );
      _archive = [
        for (final entry in _archive)
          entry.storyId == story.storyId
              ? StoryDetail(
                  senderChatId: entry.senderChatId,
                  storyId: entry.storyId,
                  senderTitle: entry.senderTitle,
                  date: entry.date,
                  kind: entry.kind,
                  caption: caption.trim(),
                  mediaFileId: entry.mediaFileId,
                  mediaPath: entry.mediaPath,
                  videoDurationSeconds: entry.videoDurationSeconds,
                  isPostedToChatPage: entry.isPostedToChatPage,
                  canReply: entry.canReply,
                  canGetStatistics: entry.canGetStatistics,
                )
              : entry,
      ];
      _archiveError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _archiveError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> setArchivedStoryPostedToChatPage(
    StoryDetail story,
    bool posted,
  ) async {
    try {
      await _storiesRepository.setStoryPostedToChatPage(
        senderChatId: story.senderChatId,
        storyId: story.storyId,
        posted: posted,
      );
      _archive = [
        for (final entry in _archive)
          entry.storyId == story.storyId
              ? StoryDetail(
                  senderChatId: entry.senderChatId,
                  storyId: entry.storyId,
                  senderTitle: entry.senderTitle,
                  date: entry.date,
                  kind: entry.kind,
                  caption: entry.caption,
                  mediaFileId: entry.mediaFileId,
                  mediaPath: entry.mediaPath,
                  videoDurationSeconds: entry.videoDurationSeconds,
                  isPostedToChatPage: posted,
                  canReply: entry.canReply,
                  canGetStatistics: entry.canGetStatistics,
                )
              : entry,
      ];
      _archiveError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _archiveError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateArchivedStoryPrivacy(
    StoryDetail story,
    StoryPrivacy privacy,
  ) async {
    try {
      await _storiesRepository.setStoryPrivacy(
        storyId: story.storyId,
        privacy: privacy,
      );
      _archiveError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _archiveError = error.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> postStory({
    required String filePath,
    required bool isVideo,
    required int videoDurationSeconds,
    required String caption,
    required StoryPrivacy privacy,
  }) async {
    if (_posting) {
      return false;
    }
    _posting = true;
    _postError = null;
    notifyListeners();
    try {
      await _storiesRepository.postStory(
        filePath: filePath,
        isVideo: isVideo,
        videoDurationSeconds: videoDurationSeconds,
        caption: caption,
        privacy: privacy,
      );
      return true;
    } catch (error) {
      _postError = error.toString();
      return false;
    } finally {
      _posting = false;
      notifyListeners();
    }
  }

  Future<bool> repostStory({
    required StoryDetail story,
    required StoryPrivacy privacy,
  }) async {
    if (_posting) {
      return false;
    }
    _posting = true;
    _postError = null;
    notifyListeners();
    try {
      await _storiesRepository.repostStory(story: story, privacy: privacy);
      return true;
    } catch (error) {
      _postError = error.toString();
      return false;
    } finally {
      _posting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authController.removeListener(_handleAuthChanged);
    _storiesSubscription?.cancel();
    _chatsSubscription?.cancel();
    _stealthSubscription?.cancel();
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
