import 'dart:async';

enum TelegramAuthState {
  uninitialized,
  loggedOut,
  awaitingPhoneNumber,
  awaitingCode,
  awaitingPassword,
  ready,
}

class TelegramSessionSummary {
  const TelegramSessionSummary({
    required this.accountId,
    required this.displayName,
    required this.isPremium,
  });

  final int accountId;
  final String displayName;
  final bool isPremium;
}

enum TelegramConversationType {
  privateChat,
  group,
  channel,
  bot,
}

class TelegramChatFolderSummary {
  const TelegramChatFolderSummary({
    required this.folderId,
    required this.title,
    required this.iconName,
    this.isArchived = false,
  });

  final int folderId;
  final String title;
  final String iconName;
  final bool isArchived;
}

class TelegramChatSummary {
  const TelegramChatSummary({
    required this.chatId,
    required this.title,
    required this.preview,
    required this.timestampLabel,
    required this.unreadCount,
    required this.isMuted,
    required this.isPinned,
    required this.type,
    required this.avatarLabel,
    required this.isArchived,
    required this.folderIds,
    this.peerUserId,
  });

  final int chatId;
  final String title;
  final String preview;
  final String timestampLabel;
  final int unreadCount;
  final bool isMuted;
  final bool isPinned;
  final TelegramConversationType type;
  final String avatarLabel;
  final bool isArchived;
  final List<int> folderIds;
  final int? peerUserId;
}

abstract class TelegramClient {
  bool get supportsPlatform;
  String? get unsupportedReason;
  TelegramAuthState get currentAuthState;
  List<TelegramSessionSummary> get currentSessions;
  List<TelegramChatSummary> get currentChats;
  List<TelegramChatFolderSummary> get currentChatFolders;

  Stream<TelegramAuthState> authStateStream();
  Stream<List<TelegramSessionSummary>> sessionsStream();
  Stream<List<TelegramChatSummary>> chatsStream();
  Stream<List<TelegramChatFolderSummary>> chatFoldersStream();

  Future<void> initialize();
  Future<void> submitPhoneNumber(String phoneNumber);
  Future<void> submitCode(String code);
  Future<void> submitPassword(String password);
  Future<void> resendCode();
  Future<void> loadMoreChats();
  Future<void> logout({required int accountId});
}

class UnimplementedTelegramClient implements TelegramClient {
  final _authStateController = StreamController<TelegramAuthState>.broadcast();
  final _sessionsController =
      StreamController<List<TelegramSessionSummary>>.broadcast();
  final _chatsController =
      StreamController<List<TelegramChatSummary>>.broadcast();
  final _foldersController =
      StreamController<List<TelegramChatFolderSummary>>.broadcast();

  TelegramAuthState _currentAuthState = TelegramAuthState.uninitialized;
  final List<TelegramSessionSummary> _currentSessions = const [];
  final List<TelegramChatSummary> _currentChats = const [];
  final List<TelegramChatFolderSummary> _currentFolders = const [];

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
  Stream<TelegramAuthState> authStateStream() => _authStateController.stream;

  @override
  Stream<List<TelegramSessionSummary>> sessionsStream() =>
      _sessionsController.stream;

  @override
  Stream<List<TelegramChatSummary>> chatsStream() => _chatsController.stream;

  @override
  Stream<List<TelegramChatFolderSummary>> chatFoldersStream() =>
      _foldersController.stream;

  @override
  Future<void> initialize() async {
    _currentAuthState = TelegramAuthState.loggedOut;
    _authStateController.add(_currentAuthState);
    _sessionsController.add(_currentSessions);
    _chatsController.add(_currentChats);
    _foldersController.add(_currentFolders);
  }

  @override
  Future<void> submitPhoneNumber(String phoneNumber) {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }

  @override
  Future<void> submitCode(String code) {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }

  @override
  Future<void> submitPassword(String password) {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }

  @override
  Future<void> resendCode() {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }

  @override
  Future<void> loadMoreChats() {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }

  @override
  Future<void> logout({required int accountId}) {
    throw UnimplementedError('TDLib integration is not wired yet.');
  }
}

class UnsupportedPlatformTelegramClient implements TelegramClient {
  UnsupportedPlatformTelegramClient({required this.reason});

  final String reason;

  @override
  bool get supportsPlatform => false;

  @override
  String? get unsupportedReason => reason;

  @override
  TelegramAuthState get currentAuthState => TelegramAuthState.loggedOut;

  @override
  List<TelegramSessionSummary> get currentSessions => const [];

  @override
  List<TelegramChatSummary> get currentChats => const [];

  @override
  List<TelegramChatFolderSummary> get currentChatFolders => const [];

  @override
  Stream<TelegramAuthState> authStateStream() => const Stream.empty();

  @override
  Stream<List<TelegramSessionSummary>> sessionsStream() => const Stream.empty();

  @override
  Stream<List<TelegramChatSummary>> chatsStream() => const Stream.empty();

  @override
  Stream<List<TelegramChatFolderSummary>> chatFoldersStream() =>
      const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> submitPhoneNumber(String phoneNumber) async {}

  @override
  Future<void> submitCode(String code) async {}

  @override
  Future<void> submitPassword(String password) async {}

  @override
  Future<void> resendCode() async {}

  @override
  Future<void> loadMoreChats() async {}

  @override
  Future<void> logout({required int accountId}) async {}
}
