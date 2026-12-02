import 'dart:async';

import 'package:handy_tdlib/handy_tdlib.dart' as td;
import 'package:zenogram/core/collections/bounded_cache.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/features/stories/domain/story_interactions.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';
import 'package:zenogram/features/stories/domain/story_repost.dart';
import 'package:zenogram/features/stories/domain/story_stealth.dart';

abstract class StoriesRepository {
  List<StoryPreview> get currentPreviews;
  Stream<List<StoryPreview>> watchPreviews();
  StoryStealthState get currentStealth;
  Stream<StoryStealthState> watchStealth();
  Future<StoryStealthState> refreshStealth();
  Future<void> activateStealth();
  Future<void> refreshForChats(Iterable<ChatSummary> chats);
  Future<StoryDetail?> loadStory({
    required int senderChatId,
    required int storyId,
  });
  Future<void> downloadStoryMedia(StoryDetail story);
  Future<void> postStory({
    required String filePath,
    required bool isVideo,
    required int videoDurationSeconds,
    required String caption,
    required StoryPrivacy privacy,
  });
  Future<void> repostStory({
    required StoryDetail story,
    required StoryPrivacy privacy,
  });
  Future<StoryArchivePage> loadOwnArchive({int fromStoryId = 0});
  Future<void> deleteStory({required int senderChatId, required int storyId});
  Future<void> setStoryPrivacy({
    required int storyId,
    required StoryPrivacy privacy,
  });
  Future<StoryViewersPage> storyViewers({required int storyId, String offset});
  Future<void> editStoryCaption({
    required int senderChatId,
    required int storyId,
    required String caption,
  });
  Future<void> setStoryPostedToChatPage({
    required int senderChatId,
    required int storyId,
    required bool posted,
  });
}

/// One page of the account's story archive.
class StoryArchivePage {
  const StoryArchivePage({
    required this.senderChatId,
    required this.stories,
    required this.hasMore,
  });

  /// Chat id that owns these stories (for viewer/delete calls).
  final int senderChatId;
  final List<StoryDetail> stories;
  final bool hasMore;
}

class TelegramStoriesRepository implements StoriesRepository {
  TelegramStoriesRepository._({required TdlibBridge bridge})
    : _bridge = bridge {
    _updatesSubscription = _bridge.updates.listen(_handleUpdate);
    TelegramServiceLocator.instance.runtime.addListener(_handleRuntimeChanged);
  }

  static StoriesRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedStoriesRepository.instance();
    }
    return _instance ??= TelegramStoriesRepository._(bridge: bridge);
  }

  static TelegramStoriesRepository? _instance;

  final TdlibBridge _bridge;
  final StreamController<List<StoryPreview>> _previewsController =
      StreamController<List<StoryPreview>>.broadcast();
  final Map<int, _ChatStoryState> _storiesByChat = {};
  final StreamController<StoryStealthState> _stealthController =
      StreamController<StoryStealthState>.broadcast();
  StoryStealthState _stealth = const StoryStealthState.unknown();

  /// Recently viewed stories. Bounded: evicted details reload on demand.
  final BoundedCache<String, StoryDetail> _detailCache = BoundedCache(50);
  final Map<int, _ChatMeta> _chatMeta = {};
  int? _savedMessagesChatId;
  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;

  @override
  List<StoryPreview> get currentPreviews => _sortedPreviews();

  @override
  Stream<List<StoryPreview>> watchPreviews() async* {
    yield currentPreviews;
    yield* _previewsController.stream;
  }

  @override
  StoryStealthState get currentStealth => _stealth;

  @override
  Stream<StoryStealthState> watchStealth() async* {
    yield currentStealth;
    yield* _stealthController.stream;
  }

  @override
  Future<StoryStealthState> refreshStealth() async {
    final response = await _bridge.request({'@type': 'getStoryStealthMode'});
    _throwIfError(response);
    _stealth = parseStealthState(response);
    _stealthController.add(_stealth);
    return _stealth;
  }

  @override
  Future<void> activateStealth() async {
    final response = await _bridge.request({
      '@type': 'activateStoryStealthMode',
    });
    _throwIfError(response);
    await refreshStealth();
  }

  @override
  Future<void> refreshForChats(Iterable<ChatSummary> chats) async {
    final eligibleChats = chats
        .where((chat) => chat.type != TelegramConversationType.bot)
        .take(40)
        .toList(growable: false);
    _cacheChatMeta(eligibleChats);

    final next = <int, _ChatStoryState>{};
    for (final chat in eligibleChats) {
      final response = await _bridge.request({
        '@type': 'getChatActiveStories',
        'chat_id': chat.chatId,
      });
      if (_is404(response)) {
        continue;
      }
      _throwIfError(response);
      final activeStories = td.ChatActiveStories.fromJson(response);
      if (activeStories.stories.isEmpty || activeStories.order == 0) {
        continue;
      }
      next[chat.chatId] = _ChatStoryState.fromTd(activeStories);
    }

    _storiesByChat
      ..clear()
      ..addAll(next);
    _emitPreviews();
  }

  @override
  Future<StoryDetail?> loadStory({
    required int senderChatId,
    required int storyId,
  }) async {
    final cacheKey = _storyCacheKey(senderChatId, storyId);
    final cached = _detailCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    final response = await _bridge.request({
      '@type': 'getStory',
      'story_sender_chat_id': senderChatId,
      'story_id': storyId,
      'only_local': false,
    });
    if (_is404(response)) {
      return null;
    }
    _throwIfError(response);
    final detail = _storyDetailFromTd(td.Story.fromJson(response));
    if (detail != null) {
      _detailCache[cacheKey] = detail;
    }
    return detail;
  }

  @override
  Future<void> downloadStoryMedia(StoryDetail story) async {
    if (story.mediaFileId == null || story.mediaPath != null) {
      return;
    }
    _bridge.send({
      '@type': 'downloadFile',
      'file_id': story.mediaFileId,
      'priority': story.kind == StoryContentKind.video ? 20 : 12,
      'synchronous': false,
    });
  }

  @override
  Future<void> postStory({
    required String filePath,
    required bool isVideo,
    required int videoDurationSeconds,
    required String caption,
    required StoryPrivacy privacy,
  }) async {
    final chatId = await _ensureSavedMessagesChatId();
    final normalizedCaption = caption.trim();
    final response = await _bridge.request({
      '@type': 'sendStory',
      'chat_id': chatId,
      'content': isVideo
          ? {
              '@type': 'inputStoryContentVideo',
              'video': {'@type': 'inputFileLocal', 'path': filePath},
              'added_sticker_file_ids': const [],
              'duration': videoDurationSeconds,
              'cover_frame_timestamp': 0.0,
              'is_animation': false,
            }
          : {
              '@type': 'inputStoryContentPhoto',
              'photo': {'@type': 'inputFileLocal', 'path': filePath},
              'added_sticker_file_ids': const [],
            },
      'caption': normalizedCaption.isEmpty
          ? null
          : {
              '@type': 'formattedText',
              'text': normalizedCaption,
              'entities': const [],
            },
      'privacy_settings': privacy.toJson(),
      'active_period': 86400,
      'is_posted_to_chat_page': false,
      'protect_content': false,
    }, timeout: const Duration(minutes: 5));
    _throwIfError(response);
  }

  @override
  Future<void> repostStory({
    required StoryDetail story,
    required StoryPrivacy privacy,
  }) async {
    final draft = StoryRepostDraft.fromStory(story);
    final chatId = await _ensureSavedMessagesChatId();
    final response = await _bridge.request({
      '@type': 'sendStory',
      'chat_id': chatId,
      'content': draft.content,
      'privacy_settings': privacy.toJson(),
      'active_period': 86400,
      'from_story_full_id': draft.fromStory,
      'is_posted_to_chat_page': false,
      'protect_content': false,
    }, timeout: const Duration(minutes: 5));
    _throwIfError(response);
  }

  @override
  Future<StoryArchivePage> loadOwnArchive({int fromStoryId = 0}) async {
    final chatId = await _ensureSavedMessagesChatId();
    final response = await _bridge.request({
      '@type': 'getChatArchivedStories',
      'chat_id': chatId,
      'from_story_id': fromStoryId,
      'limit': 50,
    });
    _throwIfError(response);
    final stories = td.Stories.fromJson(response);
    final details = <StoryDetail>[];
    for (final story in stories.stories) {
      final detail = _storyDetailFromTd(story);
      if (detail != null) {
        details.add(detail);
      }
    }
    return StoryArchivePage(
      senderChatId: chatId,
      stories: details,
      hasMore: details.length >= 50,
    );
  }

  @override
  Future<void> deleteStory({
    required int senderChatId,
    required int storyId,
  }) async {
    final response = await _bridge.request({
      '@type': 'deleteStory',
      'story_sender_chat_id': senderChatId,
      'story_id': storyId,
    });
    _throwIfError(response);
    _detailCache.remove(_storyCacheKey(senderChatId, storyId));
  }

  @override
  Future<void> setStoryPrivacy({
    required int storyId,
    required StoryPrivacy privacy,
  }) async {
    final response = await _bridge.request({
      '@type': 'setStoryPrivacySettings',
      'story_id': storyId,
      'privacy_settings': privacy.toJson(),
    });
    _throwIfError(response);
  }

  @override
  Future<StoryViewersPage> storyViewers({
    required int storyId,
    String offset = '',
  }) async {
    final response = await _bridge.request({
      '@type': 'getStoryInteractions',
      'story_id': storyId,
      'query': '',
      'only_contacts': false,
      'prefer_forwards': false,
      'prefer_with_reaction': false,
      'offset': offset,
      'limit': 50,
    });
    _throwIfError(response);
    final page = parseStoryInteractions(response);
    final names = await Future.wait([
      for (final row in page.entries) _actorName(row),
    ]);
    return StoryViewersPage(
      viewers: [
        for (var index = 0; index < page.entries.length; index++)
          StoryViewerEntry(
            displayName: names[index],
            isChat: page.entries[index].chatId != null,
            dateSeconds: page.entries[index].dateSeconds,
            actionLabel: page.entries[index].actionLabel,
          ),
      ],
      totalCount: page.totalCount,
      nextOffset: page.nextOffset,
    );
  }

  @override
  Future<void> editStoryCaption({
    required int senderChatId,
    required int storyId,
    required String caption,
  }) async {
    final response = await _bridge.request({
      '@type': 'editStory',
      'story_sender_chat_id': senderChatId,
      'story_id': storyId,
      'caption': {
        '@type': 'formattedText',
        'text': caption,
        'entities': const [],
      },
    });
    _throwIfError(response);
  }

  @override
  Future<void> setStoryPostedToChatPage({
    required int senderChatId,
    required int storyId,
    required bool posted,
  }) async {
    final response = await _bridge.request({
      '@type': 'toggleStoryIsPostedToChatPage',
      'story_sender_chat_id': senderChatId,
      'story_id': storyId,
      'is_posted_to_chat_page': posted,
    });
    _throwIfError(response);
  }

  Future<String> _actorName(StoryInteractionRow row) async {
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

  Future<int> _ensureSavedMessagesChatId() async {
    final cached = _savedMessagesChatId;
    if (cached != null) {
      return cached;
    }
    final me = await _bridge.request({'@type': 'getMe'});
    _throwIfError(me);
    final userId = me['id'] as int?;
    if (userId == null) {
      throw StateError('TDLib did not return the current Telegram user id.');
    }
    final chatResponse = await _bridge.request({
      '@type': 'createPrivateChat',
      'user_id': userId,
      'force': false,
    });
    _throwIfError(chatResponse);
    final chatId = chatResponse['id'] as int?;
    if (chatId == null) {
      throw StateError('TDLib did not return the Saved Messages chat id.');
    }
    _savedMessagesChatId = chatId;
    return chatId;
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateChatActiveStories':
        final activeStories = td.ChatActiveStories.fromJson(
          update['active_stories'],
        );
        if (activeStories.stories.isEmpty || activeStories.order == 0) {
          _storiesByChat.remove(activeStories.chatId);
        } else {
          _storiesByChat[activeStories.chatId] = _ChatStoryState.fromTd(
            activeStories,
          );
        }
        _emitPreviews();
        break;
      case 'updateStory':
        final story = td.Story.fromJson(update['story']);
        final detail = _storyDetailFromTd(story);
        if (detail != null) {
          _detailCache[_storyCacheKey(story.senderChatId, story.id)] = detail;
        }
        break;
      case 'updateStoryDeleted':
        final senderChatId = update['story_sender_chat_id'] as int?;
        final storyId = update['story_id'] as int?;
        if (senderChatId == null || storyId == null) {
          return;
        }
        _detailCache.remove(_storyCacheKey(senderChatId, storyId));
        final state = _storiesByChat[senderChatId];
        if (state == null) {
          return;
        }
        final nextStoryIds = state.storyIds
            .where((id) => id != storyId)
            .toList();
        if (nextStoryIds.isEmpty) {
          _storiesByChat.remove(senderChatId);
        } else {
          _storiesByChat[senderChatId] = state.copyWith(storyIds: nextStoryIds);
        }
        _emitPreviews();
        break;
      case 'updateFile':
        _handleFileUpdate(update['file'] as Map<String, dynamic>?);
        break;
      case 'updateStoryStealthMode':
        _stealth = parseStealthState(update);
        _stealthController.add(_stealth);
        break;
    }
  }

  void _handleFileUpdate(Map<String, dynamic>? rawFile) {
    if (rawFile == null) {
      return;
    }

    final file = td.File.fromJson(rawFile);
    final localPath = _completedPath(file);
    if (localPath == null) {
      return;
    }

    var changed = false;
    final nextEntries = <String, StoryDetail>{};
    for (final entry in _detailCache.entries) {
      if (entry.value.mediaFileId == file.id) {
        nextEntries[entry.key] = StoryDetail(
          senderChatId: entry.value.senderChatId,
          storyId: entry.value.storyId,
          senderTitle: entry.value.senderTitle,
          date: entry.value.date,
          kind: entry.value.kind,
          caption: entry.value.caption,
          mediaFileId: entry.value.mediaFileId,
          mediaPath: localPath,
          videoDurationSeconds: entry.value.videoDurationSeconds,
          isPostedToChatPage: entry.value.isPostedToChatPage,
          canReply: entry.value.canReply,
          canGetStatistics: entry.value.canGetStatistics,
        );
        changed = true;
      } else {
        nextEntries[entry.key] = entry.value;
      }
    }

    if (changed) {
      _detailCache
        ..clear()
        ..addAll(nextEntries);
    }
  }

  void _cacheChatMeta(Iterable<ChatSummary> chats) {
    for (final chat in chats) {
      _chatMeta[chat.chatId] = _ChatMeta(
        title: chat.title,
        avatarLabel: chat.avatarLabel,
      );
    }
  }

  List<StoryPreview> _sortedPreviews() {
    final entries = _storiesByChat.entries.toList(growable: false)
      ..sort((left, right) => right.value.order.compareTo(left.value.order));

    return entries
        .map((entry) {
          final meta = _chatMeta[entry.key];
          return StoryPreview(
            senderChatId: entry.key,
            senderTitle: meta?.title ?? 'Stories',
            senderAvatarLabel:
                meta?.avatarLabel ??
                _avatarLabelForTitle(meta?.title ?? 'Stories'),
            latestStoryId: entry.value.storyIds.last,
            unreadCount: entry.value.storyIds
                .where((storyId) => storyId > entry.value.maxReadStoryId)
                .length,
            storyCount: entry.value.storyIds.length,
            storyIds: entry.value.storyIds,
          );
        })
        .toList(growable: false);
  }

  StoryDetail? _storyDetailFromTd(td.Story story) {
    final senderTitle = _chatMeta[story.senderChatId]?.title ?? 'Story';
    final caption = story.caption.text.trim();
    final content = story.content;
    if (content is td.StoryContentPhoto) {
      final selected = content.photo.sizes.isEmpty
          ? null
          : content.photo.sizes.reduce(
              (left, right) =>
                  (left.width * left.height) >= (right.width * right.height)
                  ? left
                  : right,
            );
      return StoryDetail(
        senderChatId: story.senderChatId,
        storyId: story.id,
        senderTitle: senderTitle,
        date: story.date,
        kind: StoryContentKind.photo,
        caption: caption,
        mediaFileId: selected?.photo.id,
        mediaPath: selected == null ? null : _completedPath(selected.photo),
        isPostedToChatPage: story.isPostedToChatPage,
        canReply: story.canBeReplied,
        canGetStatistics: story.canGetStatistics,
      );
    }
    if (content is td.StoryContentVideo) {
      return StoryDetail(
        senderChatId: story.senderChatId,
        storyId: story.id,
        senderTitle: senderTitle,
        date: story.date,
        kind: StoryContentKind.video,
        caption: caption,
        mediaFileId: content.video.video.id,
        mediaPath: _completedPath(content.video.video),
        videoDurationSeconds: content.video.duration.ceil(),
        isPostedToChatPage: story.isPostedToChatPage,
        canReply: story.canBeReplied,
        canGetStatistics: story.canGetStatistics,
      );
    }
    return StoryDetail(
      senderChatId: story.senderChatId,
      storyId: story.id,
      senderTitle: senderTitle,
      date: story.date,
      kind: StoryContentKind.unsupported,
      caption: caption,
      isPostedToChatPage: story.isPostedToChatPage,
      canReply: story.canBeReplied,
      canGetStatistics: story.canGetStatistics,
    );
  }

  String? _completedPath(td.File file) {
    final local = file.local;
    if (!local.isDownloadingCompleted) {
      return null;
    }
    final path = local.path;
    if (path.isEmpty) {
      return null;
    }
    return path;
  }

  String _storyCacheKey(int senderChatId, int storyId) =>
      '$senderChatId:$storyId';

  String _avatarLabelForTitle(String title) {
    final words = title
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) {
      return 'S';
    }
    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }
    return '${words.first[0]}${words[1][0]}'.toUpperCase();
  }

  bool _is404(Map<String, dynamic> response) {
    return response['@type'] == 'error' && response['code'] == 404;
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }

  void _emitPreviews() {
    _previewsController.add(currentPreviews);
  }

  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(
      _handleRuntimeChanged,
    );
    _updatesSubscription?.cancel();
    _previewsController.close();
    _stealthController.close();
  }

  void _handleRuntimeChanged() {
    _storiesByChat.clear();
    _detailCache.clear();
    _chatMeta.clear();
    _stealth = const StoryStealthState.unknown();
    _stealthController.add(_stealth);
    _emitPreviews();
  }
}

class UnsupportedStoriesRepository implements StoriesRepository {
  UnsupportedStoriesRepository._();

  factory UnsupportedStoriesRepository.instance() {
    return _instance ??= UnsupportedStoriesRepository._();
  }

  static UnsupportedStoriesRepository? _instance;

  @override
  List<StoryPreview> get currentPreviews => const [];

  @override
  Future<void> downloadStoryMedia(StoryDetail story) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> postStory({
    required String filePath,
    required bool isVideo,
    required int videoDurationSeconds,
    required String caption,
    required StoryPrivacy privacy,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<StoryDetail?> loadStory({
    required int senderChatId,
    required int storyId,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> repostStory({
    required StoryDetail story,
    required StoryPrivacy privacy,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> refreshForChats(Iterable<ChatSummary> chats) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Stream<List<StoryPreview>> watchPreviews() => const Stream.empty();

  @override
  StoryStealthState get currentStealth => const StoryStealthState.unknown();

  @override
  Stream<StoryStealthState> watchStealth() => const Stream.empty();

  @override
  Future<StoryStealthState> refreshStealth() async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> activateStealth() async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<StoryArchivePage> loadOwnArchive({int fromStoryId = 0}) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> deleteStory({
    required int senderChatId,
    required int storyId,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> setStoryPrivacy({
    required int storyId,
    required StoryPrivacy privacy,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<StoryViewersPage> storyViewers({
    required int storyId,
    String offset = '',
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> editStoryCaption({
    required int senderChatId,
    required int storyId,
    required String caption,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }

  @override
  Future<void> setStoryPostedToChatPage({
    required int senderChatId,
    required int storyId,
    required bool posted,
  }) async {
    throw UnsupportedError('Stories are not available on this platform.');
  }
}

class _ChatStoryState {
  const _ChatStoryState({
    required this.order,
    required this.maxReadStoryId,
    required this.storyIds,
  });

  factory _ChatStoryState.fromTd(td.ChatActiveStories stories) {
    return _ChatStoryState(
      order: stories.order,
      maxReadStoryId: stories.maxReadStoryId,
      storyIds: stories.stories
          .map((story) => story.storyId)
          .toList(growable: false),
    );
  }

  final int order;
  final int maxReadStoryId;
  final List<int> storyIds;

  _ChatStoryState copyWith({
    int? order,
    int? maxReadStoryId,
    List<int>? storyIds,
  }) {
    return _ChatStoryState(
      order: order ?? this.order,
      maxReadStoryId: maxReadStoryId ?? this.maxReadStoryId,
      storyIds: storyIds ?? this.storyIds,
    );
  }
}

class _ChatMeta {
  const _ChatMeta({required this.title, required this.avatarLabel});

  final String title;
  final String avatarLabel;
}
