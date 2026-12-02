import 'dart:async';

import 'package:zenogram/core/telegram/telegram_client.dart';

class ActiveTelegramClient implements TelegramClient {
  final StreamController<TelegramAuthState> _authStates =
      StreamController<TelegramAuthState>.broadcast();
  final StreamController<List<TelegramSessionSummary>> _sessions =
      StreamController<List<TelegramSessionSummary>>.broadcast();
  final StreamController<List<TelegramChatSummary>> _chats =
      StreamController<List<TelegramChatSummary>>.broadcast();
  final StreamController<List<TelegramChatFolderSummary>> _folders =
      StreamController<List<TelegramChatFolderSummary>>.broadcast();

  TelegramClient? _delegate;
  StreamSubscription<TelegramAuthState>? _authSubscription;
  StreamSubscription<List<TelegramSessionSummary>>? _sessionsSubscription;
  StreamSubscription<List<TelegramChatSummary>>? _chatsSubscription;
  StreamSubscription<List<TelegramChatFolderSummary>>? _foldersSubscription;

  void bind(TelegramClient delegate) {
    _authSubscription?.cancel();
    _sessionsSubscription?.cancel();
    _chatsSubscription?.cancel();
    _foldersSubscription?.cancel();
    _delegate = delegate;

    _authStates.add(delegate.currentAuthState);
    _sessions.add(delegate.currentSessions);
    _chats.add(delegate.currentChats);
    _folders.add(delegate.currentChatFolders);

    _authSubscription = delegate.authStateStream().listen(
      _authStates.add,
      onError: _authStates.addError,
    );
    _sessionsSubscription = delegate.sessionsStream().listen(
      _sessions.add,
      onError: _sessions.addError,
    );
    _chatsSubscription = delegate.chatsStream().listen(
      _chats.add,
      onError: _chats.addError,
    );
    _foldersSubscription = delegate.chatFoldersStream().listen(
      _folders.add,
      onError: _folders.addError,
    );
  }

  @override
  bool get supportsPlatform => _delegate?.supportsPlatform ?? false;

  @override
  String? get unsupportedReason => _delegate?.unsupportedReason;

  @override
  TelegramAuthState get currentAuthState =>
      _delegate?.currentAuthState ?? TelegramAuthState.uninitialized;

  @override
  List<TelegramSessionSummary> get currentSessions =>
      _delegate?.currentSessions ?? const [];

  @override
  List<TelegramChatSummary> get currentChats =>
      _delegate?.currentChats ?? const [];

  @override
  List<TelegramChatFolderSummary> get currentChatFolders =>
      _delegate?.currentChatFolders ?? const [];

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
  Future<void> initialize() async {}

  @override
  Future<void> submitPhoneNumber(String phoneNumber) {
    return _requireDelegate().submitPhoneNumber(phoneNumber);
  }

  @override
  Future<void> submitCode(String code) {
    return _requireDelegate().submitCode(code);
  }

  @override
  Future<void> submitPassword(String password) {
    return _requireDelegate().submitPassword(password);
  }

  @override
  Future<void> resendCode() {
    return _requireDelegate().resendCode();
  }

  @override
  Future<void> loadMoreChats() {
    return _requireDelegate().loadMoreChats();
  }

  @override
  Future<void> logout({required int accountId}) {
    return _requireDelegate().logout(accountId: accountId);
  }

  @override
  Future<void> setChatPinned(int chatId, bool pinned) {
    return _requireDelegate().setChatPinned(chatId, pinned);
  }

  @override
  Future<void> setChatMuted(int chatId, bool muted) {
    return _requireDelegate().setChatMuted(chatId, muted);
  }

  @override
  Future<void> setChatArchived(int chatId, bool archived) {
    return _requireDelegate().setChatArchived(chatId, archived);
  }

  @override
  Future<TelegramChatSummary?> resolvePublicChat(String username) {
    return _requireDelegate().resolvePublicChat(username);
  }

  @override
  Future<TelegramChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  }) {
    return _requireDelegate().importContact(
      phoneNumber: phoneNumber,
      firstName: firstName,
      lastName: lastName,
    );
  }

  TelegramClient _requireDelegate() {
    final delegate = _delegate;
    if (delegate == null) {
      throw StateError('Telegram client is not bound to an active account.');
    }
    return delegate;
  }

  void dispose() {
    _authSubscription?.cancel();
    _sessionsSubscription?.cancel();
    _chatsSubscription?.cancel();
    _foldersSubscription?.cancel();
    _authStates.close();
    _sessions.close();
    _chats.close();
    _folders.close();
  }
}
