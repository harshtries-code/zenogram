import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';

class AndroidTelegramClient
    with WidgetsBindingObserver
    implements TelegramClient {
  AndroidTelegramClient({
    required TdlibBridge bridge,
    required TelegramAppConfig appConfig,
  }) : _bridge = bridge,
       _appConfig = appConfig;

  final TdlibBridge _bridge;
  final TelegramAppConfig _appConfig;

  final StreamController<TelegramAuthState> _authStates =
      StreamController<TelegramAuthState>.broadcast();
  final StreamController<List<TelegramSessionSummary>> _sessions =
      StreamController<List<TelegramSessionSummary>>.broadcast();
  final StreamController<List<TelegramChatSummary>> _chats =
      StreamController<List<TelegramChatSummary>>.broadcast();
  final StreamController<List<TelegramChatFolderSummary>> _folders =
      StreamController<List<TelegramChatFolderSummary>>.broadcast();

  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;
  Timer? _chatEmitTimer;
  final Map<int, _MutableChat> _chatIndex = {};
  final Set<int> _knownFolderIds = {};

  TelegramAuthState _currentAuthState = TelegramAuthState.uninitialized;
  List<TelegramSessionSummary> _currentSessions = const [];
  List<TelegramChatSummary> _currentChats = const [];
  List<TelegramChatFolderSummary> _currentFolders = const [];
  int? _currentUserId;
  bool _initialized = false;
  bool _requestedBaseLists = false;
  bool _tdlibParametersSubmitted = false;
  bool _encryptionKeyChecked = false;

  static const Duration _chatEmitDebounce = Duration(milliseconds: 220);

  @override
  bool get supportsPlatform => true;

  @override
  String? get unsupportedReason => null;

  @override
  TelegramAuthState get currentAuthState => _currentAuthState;

  @override
  List<TelegramSessionSummary> get currentSessions => _currentSessions;

  @override
  List<TelegramChatSummary> get currentChats => _currentChats;

  @override
  List<TelegramChatFolderSummary> get currentChatFolders => _currentFolders;

  @override
  Stream<TelegramAuthState> authStateStream() => _authStates.stream;

  @override
  Stream<List<TelegramSessionSummary>> sessionsStream() => _sessions.stream;

  @override
  Stream<List<TelegramChatSummary>> chatsStream() => _chats.stream;

  @override
  Stream<List<TelegramChatFolderSummary>> chatFoldersStream() =>
      _folders.stream;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    WidgetsBinding.instance.addObserver(this);
    _updatesSubscription = _bridge.updates.listen(_handleUpdate);
    _initialized = true;
    await _bootstrapAuthorizationState();
  }

  @override
  Future<void> submitPhoneNumber(String phoneNumber) {
    return _performAuthRequest({
      '@type': 'setAuthenticationPhoneNumber',
      'phone_number': phoneNumber,
      'settings': {
        '@type': 'phoneNumberAuthenticationSettings',
        'allow_flash_call': false,
        'allow_missed_call': false,
        'is_current_phone_number': false,
        'allow_sms_retriever_api': false,
        'allow_firebase_auth': false,
        'firebase_authentication_settings': null,
        'authentication_tokens': const [],
      },
    });
  }

  @override
  Future<void> submitCode(String code) {
    return _performAuthRequest({
      '@type': 'checkAuthenticationCode',
      'code': code,
    });
  }

  @override
  Future<void> submitPassword(String password) {
    return _performAuthRequest({
      '@type': 'checkAuthenticationPassword',
      'password': password,
    });
  }

  @override
  Future<void> resendCode() {
    return _performAuthRequest({'@type': 'resendAuthenticationCode'});
  }

  @override
  Future<void> loadMoreChats() {
    return _loadAllKnownLists();
  }

  @override
  Future<void> logout({required int accountId}) async {
    if (_currentUserId != null && accountId != _currentUserId) {
      return;
    }

    await _performAuthRequest({'@type': 'logOut'});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _currentAuthState == TelegramAuthState.ready) {
      unawaited(_loadAllKnownLists());
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updatesSubscription?.cancel();
    _chatEmitTimer?.cancel();
    _authStates.close();
    _sessions.close();
    _chats.close();
    _folders.close();
  }

  Future<void> _performAuthRequest(Map<String, dynamic> request) async {
    final response = await _bridge.request(request);
    _throwIfError(response);
  }

  Future<void> _loadCurrentAccount() async {
    final response = await _bridge.request({'@type': 'getMe'});
    _throwIfError(response);
    _handleUser(response);
  }

  Future<void> _loadAllKnownLists() async {
    await _loadChatList(const _ChatListScope.main());
    await _loadChatList(const _ChatListScope.archive());

    for (final folderId in _knownFolderIds) {
      await _loadChatList(_ChatListScope.folder(folderId));
    }
  }

  Future<void> _loadChatList(_ChatListScope scope) async {
    try {
      final response = await _bridge.request({
        '@type': 'loadChats',
        'chat_list': scope.toJson(),
        'limit': 50,
      });
      if (response['@type'] == 'error') {
        final code = response['code'] as int?;
        if (code != 404) {
          _throwIfError(response);
        }
      }
    } catch (_) {
      // TDLib uses errors, including 404, to indicate pagination boundaries.
    }
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateAuthorizationState':
        unawaited(
          _handleAuthorizationState(
            update['authorization_state'] as Map<String, dynamic>?,
          ),
        );
      case 'updateNewChat':
        _handleNewChat(update['chat'] as Map<String, dynamic>?);
      case 'updateChatLastMessage':
        _handleChatLastMessage(update);
      case 'updateChatPosition':
        _handleChatPosition(update['chat_id'] as int?, update['position']);
      case 'updateChatAddedToList':
        _handleChatAddedToList(update['chat_id'] as int?, update['chat_list']);
      case 'updateChatRemovedFromList':
        _handleChatRemovedFromList(
          update['chat_id'] as int?,
          update['chat_list'],
        );
      case 'updateChatReadInbox':
        _handleChatUnread(update['chat_id'] as int?, update['unread_count']);
      case 'updateChatTitle':
        _handleChatTitle(update['chat_id'] as int?, update['title']);
      case 'updateChatNotificationSettings':
        _handleNotificationSettings(
          update['chat_id'] as int?,
          update['notification_settings'] as Map<String, dynamic>?,
        );
      case 'updateChatFolders':
        _handleFolders(update);
      case 'user':
        _handleUser(update);
      case 'updateUser':
        _handleUser(update['user'] as Map<String, dynamic>?);
      default:
        return;
    }
  }

  Future<void> _bootstrapAuthorizationState() async {
    try {
      for (var attempt = 0; attempt < 8; attempt++) {
        final authState = await _bridge.request({
          '@type': 'getAuthorizationState',
        }, timeout: const Duration(seconds: 8));
        final settled = await _handleAuthorizationState(authState);
        if (settled || _currentAuthState != TelegramAuthState.uninitialized) {
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    } catch (_) {
      _setAuthState(TelegramAuthState.loggedOut);
    }
  }

  Future<bool> _handleAuthorizationState(
    Map<String, dynamic>? authState,
  ) async {
    final authType = authState?['@type'] as String?;
    switch (authType) {
      case 'authorizationStateWaitTdlibParameters':
        if (_appConfig.isConfigured && !_tdlibParametersSubmitted) {
          _tdlibParametersSubmitted = true;
          final response = await _bridge.request({
            '@type': 'setTdlibParameters',
            'database_directory': _bridge.databaseDirectoryPath,
            'files_directory': _bridge.filesDirectoryPath,
            'use_message_database': true,
            'use_chat_info_database': true,
            'use_file_database': true,
            'use_secret_chats': true,
            'api_id': _appConfig.apiId,
            'api_hash': _appConfig.apiHash,
            'system_language_code': 'en',
            'device_model': 'Android',
            'application_version': '0.1.0',
            'enable_storage_optimizer': true,
            'use_test_dc': _appConfig.useTestDc,
          });
          _throwIfError(response);
        }
        return false;
      case 'authorizationStateWaitEncryptionKey':
        if (!_encryptionKeyChecked) {
          _encryptionKeyChecked = true;
          final response = await _bridge.request({
            '@type': 'checkDatabaseEncryptionKey',
          });
          _throwIfError(response);
        }
        return false;
      case 'authorizationStateWaitPhoneNumber':
        _setAuthState(TelegramAuthState.awaitingPhoneNumber);
        return true;
      case 'authorizationStateWaitCode':
      case 'authorizationStateWaitOtherDeviceConfirmation':
        _setAuthState(TelegramAuthState.awaitingCode);
        return true;
      case 'authorizationStateWaitPassword':
        _setAuthState(TelegramAuthState.awaitingPassword);
        return true;
      case 'authorizationStateReady':
        _setAuthState(TelegramAuthState.ready);
        if (!_requestedBaseLists) {
          _requestedBaseLists = true;
          unawaited(_loadCurrentAccount());
          unawaited(_loadAllKnownLists());
        }
        return true;
      case 'authorizationStateLoggingOut':
        _requestedBaseLists = false;
        _tdlibParametersSubmitted = false;
        _encryptionKeyChecked = false;
        return false;
      case 'authorizationStateClosing':
      case 'authorizationStateClosed':
        _requestedBaseLists = false;
        _tdlibParametersSubmitted = false;
        _encryptionKeyChecked = false;
        _currentUserId = null;
        _currentSessions = const [];
        _currentChats = const [];
        _chatIndex.clear();
        _sessions.add(_currentSessions);
        _chatEmitTimer?.cancel();
        _chats.add(_currentChats);
        _setAuthState(TelegramAuthState.loggedOut);
        return true;
      default:
        return false;
    }
  }

  void _handleFolders(Map<String, dynamic> update) {
    final rawFolders = update['chat_folders'] as List<dynamic>? ?? const [];
    final folders = rawFolders
        .whereType<Map>()
        .map(
          (folder) => TelegramChatFolderSummary(
            folderId: folder['id'] as int,
            title: folder['title'] as String? ?? 'Folder',
            iconName:
                (folder['icon'] as Map<String, dynamic>?)?['name'] as String? ??
                'folder',
          ),
        )
        .toList(growable: false);

    _knownFolderIds
      ..clear()
      ..addAll(folders.map((folder) => folder.folderId));
    _currentFolders = folders;
    _folders.add(_currentFolders);
    unawaited(_loadAllKnownLists());
  }

  void _handleNewChat(Map<String, dynamic>? chatData) {
    if (chatData == null) {
      return;
    }

    final chatId = chatData['id'] as int?;
    if (chatId == null) {
      return;
    }

    final chat = _chatIndex.putIfAbsent(chatId, () => _MutableChat(chatId));
    chat.title = chatData['title'] as String? ?? chat.title;
    chat.peerUserId = _peerUserIdForType(
      chatData['type'] as Map<String, dynamic>?,
    );
    chat.type = _parseChatType(chatData['type'] as Map<String, dynamic>?);
    chat.unreadCount = chatData['unread_count'] as int? ?? chat.unreadCount;
    chat.isMuted = _isMuted(
      chatData['notification_settings'] as Map<String, dynamic>?,
    );
    _applyLastMessage(chat, chatData['last_message'] as Map<String, dynamic>?);
    _applyPositions(chat, chatData['positions'] as List<dynamic>?);
    _emitChats();
  }

  void _handleChatLastMessage(Map<String, dynamic> update) {
    final chatId = update['chat_id'] as int?;
    if (chatId == null) {
      return;
    }

    final chat = _chatIndex.putIfAbsent(chatId, () => _MutableChat(chatId));
    _applyLastMessage(chat, update['last_message'] as Map<String, dynamic>?);
    _applyPositions(chat, update['positions'] as List<dynamic>?);
    _emitChats();
  }

  void _handleChatPosition(int? chatId, Object? positionData) {
    if (chatId == null || positionData is! Map<String, dynamic>) {
      return;
    }

    final chat = _chatIndex.putIfAbsent(chatId, () => _MutableChat(chatId));
    final order = positionData['order'] as int? ?? 0;
    final listData = positionData['list'] as Map<String, dynamic>?;
    _applyPosition(chat, listData, order, positionData['is_pinned'] as bool?);
    _emitChats();
  }

  void _handleChatAddedToList(int? chatId, Object? listData) {
    if (chatId == null || listData is! Map<String, dynamic>) {
      return;
    }

    final chat = _chatIndex.putIfAbsent(chatId, () => _MutableChat(chatId));
    _applyPosition(chat, listData, math.max(chat.sortOrder, 1), null);
    _emitChats();
  }

  void _handleChatRemovedFromList(int? chatId, Object? listData) {
    if (chatId == null || listData is! Map<String, dynamic>) {
      return;
    }

    final chat = _chatIndex[chatId];
    if (chat == null) {
      return;
    }

    _applyPosition(chat, listData, 0, null);
    _emitChats();
  }

  void _handleChatUnread(int? chatId, Object? unreadCount) {
    if (chatId == null) {
      return;
    }

    final chat = _chatIndex[chatId];
    if (chat == null) {
      return;
    }

    chat.unreadCount = unreadCount as int? ?? 0;
    _emitChats();
  }

  void _handleChatTitle(int? chatId, Object? title) {
    if (chatId == null || title is! String) {
      return;
    }

    final chat = _chatIndex[chatId];
    if (chat == null) {
      return;
    }

    chat.title = title;
    _emitChats();
  }

  void _handleNotificationSettings(
    int? chatId,
    Map<String, dynamic>? notificationSettings,
  ) {
    if (chatId == null) {
      return;
    }

    final chat = _chatIndex[chatId];
    if (chat == null) {
      return;
    }

    chat.isMuted = _isMuted(notificationSettings);
    _emitChats();
  }

  void _handleUser(Map<String, dynamic>? user) {
    if (user == null) {
      return;
    }

    final userId = user['id'] as int?;
    if (userId == null) {
      return;
    }

    _currentUserId = userId;
    _currentSessions = [
      TelegramSessionSummary(
        accountId: userId,
        displayName: _displayNameForUser(user),
        isPremium: user['is_premium'] as bool? ?? false,
      ),
    ];
    _sessions.add(_currentSessions);
  }

  void _applyLastMessage(_MutableChat chat, Map<String, dynamic>? lastMessage) {
    if (lastMessage == null) {
      return;
    }

    chat.preview = _extractMessageText(lastMessage);
    chat.lastMessageDate = lastMessage['date'] as int? ?? chat.lastMessageDate;
    chat.avatarLabel = _avatarLabelForTitle(chat.title);
  }

  void _applyPositions(_MutableChat chat, List<dynamic>? positions) {
    if (positions == null) {
      return;
    }

    chat.mainOrder = 0;
    chat.archiveOrder = 0;
    chat.folderOrders.clear();

    for (final rawPosition in positions.whereType<Map>()) {
      final listData = rawPosition['list'] as Map<String, dynamic>?;
      final order = rawPosition['order'] as int? ?? 0;
      final isPinned = rawPosition['is_pinned'] as bool?;
      _applyPosition(chat, listData, order, isPinned);
    }
  }

  void _applyPosition(
    _MutableChat chat,
    Map<String, dynamic>? listData,
    int order,
    bool? isPinned,
  ) {
    final listType = listData?['@type'] as String?;
    switch (listType) {
      case 'chatListMain':
        chat.mainOrder = order;
        if (isPinned != null) {
          chat.isPinned = isPinned;
        }
        break;
      case 'chatListArchive':
        chat.archiveOrder = order;
        break;
      case 'chatListFolder':
        final folderId = listData?['chat_folder_id'] as int?;
        if (folderId != null) {
          if (order == 0) {
            chat.folderOrders.remove(folderId);
          } else {
            chat.folderOrders[folderId] = order;
          }
        }
        break;
    }
  }

  void _emitChats() {
    final entries =
        _chatIndex.values
            .where((chat) => chat.hasVisibleList)
            .toList(growable: false)
          ..sort((left, right) => right.sortOrder.compareTo(left.sortOrder));

    _currentChats = entries
        .map(
          (chat) => TelegramChatSummary(
            chatId: chat.chatId,
            title: chat.title,
            preview: chat.preview,
            timestampLabel: _formatTimestamp(chat.lastMessageDate),
            unreadCount: chat.unreadCount,
            isMuted: chat.isMuted,
            isPinned: chat.isPinned,
            type: chat.type,
            avatarLabel: _avatarLabelForTitle(chat.title),
            isArchived: chat.archiveOrder > 0,
            folderIds: chat.folderOrders.keys.toList(growable: false),
            peerUserId: chat.peerUserId,
          ),
        )
        .toList(growable: false);
    _chatEmitTimer?.cancel();
    _chatEmitTimer = Timer(_chatEmitDebounce, () {
      _chatEmitTimer = null;
      _chats.add(_currentChats);
    });
  }

  void _setAuthState(TelegramAuthState nextState) {
    if (_currentAuthState == nextState) {
      return;
    }

    _currentAuthState = nextState;
    _authStates.add(nextState);
  }

  String _displayNameForUser(Map<String, dynamic> user) {
    final firstName = user['first_name'] as String? ?? '';
    final lastName = user['last_name'] as String? ?? '';
    final parts = [
      if (firstName.trim().isNotEmpty) firstName.trim(),
      if (lastName.trim().isNotEmpty) lastName.trim(),
    ];
    return parts.isEmpty ? 'Zenogram' : parts.join(' ');
  }

  bool _isMuted(Map<String, dynamic>? notificationSettings) {
    final muteFor = notificationSettings?['mute_for'] as int? ?? 0;
    return muteFor > 0;
  }

  TelegramConversationType _parseChatType(Map<String, dynamic>? type) {
    final typeId = type?['@type'] as String?;
    switch (typeId) {
      case 'chatTypeBasicGroup':
        return TelegramConversationType.group;
      case 'chatTypeSupergroup':
        final isChannel = type?['is_channel'] as bool? ?? false;
        return isChannel
            ? TelegramConversationType.channel
            : TelegramConversationType.group;
      default:
        return TelegramConversationType.privateChat;
    }
  }

  int? _peerUserIdForType(Map<String, dynamic>? type) {
    if ((type?['@type'] as String?) == 'chatTypePrivate') {
      return type?['user_id'] as int?;
    }
    return null;
  }

  String _avatarLabelForTitle(String title) {
    final words = title
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);

    if (words.isEmpty) {
      return '?';
    }

    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }

    final first = words.first.substring(0, 1);
    final second = words[1].substring(0, 1);
    return '$first$second'.toUpperCase();
  }

  String _extractMessageText(Map<String, dynamic> message) {
    final content = message['content'] as Map<String, dynamic>?;
    final contentType = content?['@type'] as String?;
    switch (contentType) {
      case 'messageText':
        final text = content?['text'] as Map<String, dynamic>?;
        return text?['text'] as String? ?? '';
      case 'messagePhoto':
        final caption =
            (content?['caption'] as Map<String, dynamic>?)?['text']
                as String? ??
            '';
        return caption.isEmpty ? 'Photo' : 'Photo: $caption';
      case 'messageVideo':
        final caption =
            (content?['caption'] as Map<String, dynamic>?)?['text']
                as String? ??
            '';
        return caption.isEmpty ? 'Video' : 'Video: $caption';
      case 'messageDocument':
        final document = content?['document'] as Map<String, dynamic>?;
        final fileName = document?['file_name'] as String?;
        return fileName == null || fileName.isEmpty ? 'Document' : fileName;
      case 'messageAudio':
        return 'Audio';
      case 'messageVoiceNote':
        return 'Voice message';
      case 'messageVideoNote':
        return 'Video message';
      case 'messageSticker':
        return 'Sticker';
      case 'messageAnimation':
        return 'GIF';
      case 'messagePoll':
        return 'Poll';
      case 'messageCall':
        return 'Call';
      case 'messagePinMessage':
        return 'Pinned a message';
      default:
        return 'Unsupported message';
    }
  }

  String _formatTimestamp(int timestampSeconds) {
    if (timestampSeconds <= 0) {
      return '';
    }

    final date = DateTime.fromMillisecondsSinceEpoch(timestampSeconds * 1000);
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (isToday) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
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
    return '${months[date.month - 1]} ${date.day}';
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class _MutableChat {
  _MutableChat(this.chatId);

  final int chatId;
  String title = '';
  String preview = '';
  int lastMessageDate = 0;
  int unreadCount = 0;
  bool isMuted = false;
  bool isPinned = false;
  TelegramConversationType type = TelegramConversationType.privateChat;
  int? peerUserId;
  String avatarLabel = '?';
  int mainOrder = 0;
  int archiveOrder = 0;
  final Map<int, int> folderOrders = {};

  bool get hasVisibleList =>
      mainOrder > 0 ||
      archiveOrder > 0 ||
      folderOrders.values.any((order) => order > 0);

  int get sortOrder {
    final folderOrder = folderOrders.values.fold<int>(
      0,
      (current, next) => math.max(current, next),
    );
    return math.max(mainOrder, math.max(archiveOrder, folderOrder));
  }
}

class _ChatListScope {
  const _ChatListScope._(this.type, this.folderId);

  const _ChatListScope.main() : this._('chatListMain', null);
  const _ChatListScope.archive() : this._('chatListArchive', null);
  const _ChatListScope.folder(int folderId)
    : this._('chatListFolder', folderId);

  final String type;
  final int? folderId;

  Map<String, dynamic> toJson() {
    return switch (type) {
      'chatListArchive' => {'@type': 'chatListArchive'},
      'chatListFolder' => {
        '@type': 'chatListFolder',
        'chat_folder_id': folderId,
      },
      _ => {'@type': 'chatListMain'},
    };
  }
}
