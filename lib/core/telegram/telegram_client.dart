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

enum TelegramConversationType { privateChat, group, channel, bot }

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
    this.photoPath,
    required this.isArchived,
    required this.folderIds,
    this.peerUserId,
    this.hasDraft = false,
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
  final String? photoPath;
  final bool isArchived;
  final List<int> folderIds;
  final int? peerUserId;
  final bool hasDraft;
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
  Future<void> setChatPinned(int chatId, bool pinned);
  Future<void> setChatMuted(int chatId, bool muted);
  Future<void> setChatArchived(int chatId, bool archived);
  Future<TelegramChatSummary?> resolvePublicChat(String username);
  Future<TelegramChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  });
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

  @override
  Future<void> setChatPinned(int chatId, bool pinned) async {}

  @override
  Future<void> setChatMuted(int chatId, bool muted) async {}

  @override
  Future<void> setChatArchived(int chatId, bool archived) async {}

  @override
  Future<TelegramChatSummary?> resolvePublicChat(String username) async => null;

  @override
  Future<TelegramChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  }) async => null;
}
