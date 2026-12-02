import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/accounts/application/account_session_controller.dart';
import 'package:zenogram/features/accounts/data/account_session_store.dart';
import 'package:zenogram/features/accounts/domain/account_session.dart';

void main() {
  test(
    'account session controller restores persisted selection and updates sessions',
    () async {
      final client = FakeTelegramClient();
      final store = InMemoryAccountSessionStore(
        persisted: const PersistedAccountSessions(
          selectedAccountId: 2,
          cachedSessions: [
            AccountSession(
              accountId: 2,
              displayName: 'Harsh',
              isPremium: true,
              isSelected: false,
            ),
          ],
        ),
      );
      final controller = AccountSessionController(
        telegramClient: client,
        store: store,
      );

      await controller.initialize();
      expect(controller.selectedAccountId, 2);
      expect(controller.sessions.single.isSelected, isTrue);

      client.pushSessions(const [
        TelegramSessionSummary(
          accountId: 2,
          displayName: 'Harsh',
          isPremium: true,
        ),
        TelegramSessionSummary(
          accountId: 7,
          displayName: 'Work',
          isPremium: false,
        ),
      ]);

      await Future<void>.delayed(Duration.zero);

      expect(controller.sessions.length, 2);
      expect(
        controller.sessions
            .firstWhere((session) => session.accountId == 2)
            .isSelected,
        isTrue,
      );
      expect(store.savedSelectedAccountId, 2);
    },
  );

  test('account session controller can switch selected account', () async {
    final client = FakeTelegramClient();
    final store = InMemoryAccountSessionStore.empty();
    final controller = AccountSessionController(
      telegramClient: client,
      store: store,
    );

    await controller.initialize();
    client.pushSessions(const [
      TelegramSessionSummary(
        accountId: 1,
        displayName: 'Primary',
        isPremium: false,
      ),
      TelegramSessionSummary(
        accountId: 5,
        displayName: 'Secondary',
        isPremium: true,
      ),
    ]);

    await Future<void>.delayed(Duration.zero);
    await controller.selectAccount(5);

    expect(controller.selectedAccountId, 5);
    expect(
      controller.sessions
          .firstWhere((session) => session.accountId == 5)
          .isSelected,
      isTrue,
    );
    expect(store.savedSelectedAccountId, 5);
  });
}

class FakeTelegramClient implements TelegramClient {
  final StreamController<TelegramAuthState> _authStates =
      StreamController<TelegramAuthState>.broadcast();
  final StreamController<List<TelegramSessionSummary>> _sessions =
      StreamController<List<TelegramSessionSummary>>.broadcast();
  final StreamController<List<TelegramChatSummary>> _chats =
      StreamController<List<TelegramChatSummary>>.broadcast();
  final StreamController<List<TelegramChatFolderSummary>> _folders =
      StreamController<List<TelegramChatFolderSummary>>.broadcast();
  List<TelegramSessionSummary> currentSessionsValue = const [];

  @override
  bool get supportsPlatform => true;

  @override
  String? get unsupportedReason => null;

  @override
  TelegramAuthState get currentAuthState => TelegramAuthState.loggedOut;

  @override
  List<TelegramSessionSummary> get currentSessions => currentSessionsValue;

  @override
  List<TelegramChatSummary> get currentChats => const [];

  @override
  List<TelegramChatFolderSummary> get currentChatFolders => const [];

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

  void pushSessions(List<TelegramSessionSummary> sessions) {
    currentSessionsValue = sessions;
    _sessions.add(sessions);
  }

  @override
  Future<void> resendCode() async {}

  @override
  Future<void> submitCode(String code) async {}

  @override
  Future<void> submitPassword(String password) async {}

  @override
  Future<void> submitPhoneNumber(String phoneNumber) async {}
}

class InMemoryAccountSessionStore implements AccountSessionStore {
  InMemoryAccountSessionStore({required PersistedAccountSessions persisted})
    : _persisted = persisted;

  InMemoryAccountSessionStore.empty()
    : _persisted = const PersistedAccountSessions(
        selectedAccountId: null,
        cachedSessions: [],
      );

  PersistedAccountSessions _persisted;
  int? savedSelectedAccountId;
  List<AccountSession> savedSessions = const [];

  @override
  Future<PersistedAccountSessions> load() async => _persisted;

  @override
  Future<void> save({
    required int? selectedAccountId,
    required List<AccountSession> sessions,
  }) async {
    savedSelectedAccountId = selectedAccountId;
    savedSessions = sessions;
    _persisted = PersistedAccountSessions(
      selectedAccountId: selectedAccountId,
      cachedSessions: sessions,
    );
  }
}
