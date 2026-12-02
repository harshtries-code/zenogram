import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_account_slot.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_runtime_factory.dart';
import 'package:zenogram/core/telegram/telegram_runtime_manager.dart';
import 'package:zenogram/core/telegram/telegram_runtime_store.dart';

void main() {
  test(
    'runtime manager creates a provisional slot from an existing account and upgrades it into an authorized account',
    () async {
      final factory = FakeTelegramRuntimeFactory();
      final store = InMemoryTelegramRuntimeStore(
        persisted: const PersistedTelegramRuntime(
          activeSlotId: 'slot_primary',
          slots: [
            TelegramAccountSlot(
              slotId: 'slot_primary',
              databaseDirectoryName: 'td_primary',
              accountId: 1,
              displayName: 'Primary',
              isPremium: false,
            ),
          ],
        ),
      );
      final manager = TelegramRuntimeManager(
        appConfig: const TelegramAppConfig(
          apiId: 1,
          apiHash: 'hash',
          useTestDc: false,
        ),
        store: store,
        runtimeFactory: factory,
      );

      await manager.initialize();
      expect(manager.slots.single.slotId, 'slot_primary');
      expect(manager.activeAccountId, 1);

      await manager.startAddAccount();
      expect(manager.activeSlot?.slotId, isNot('slot_primary'));
      expect(manager.activeSlot?.isAuthorized, isFalse);

      factory.emitSessions(manager.activeSlotId!, const [
        TelegramSessionSummary(
          accountId: 10,
          displayName: 'Work',
          isPremium: true,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(manager.activeAccountId, 10);
      expect(manager.slots.length, 2);
      expect(
        manager.slots.map((slot) => slot.accountId).toList(growable: false),
        containsAll(<int?>[1, 10]),
      );
      expect(
        store.savedSlots.map((slot) => slot.accountId).toList(growable: false),
        containsAll(<int?>[1, 10]),
      );
    },
  );

  test(
    'runtime manager switches accounts and logs out only the selected slot',
    () async {
      final factory = FakeTelegramRuntimeFactory();
      final store = InMemoryTelegramRuntimeStore(
        persisted: const PersistedTelegramRuntime(
          activeSlotId: 'slot_a',
          slots: [
            TelegramAccountSlot(
              slotId: 'slot_a',
              databaseDirectoryName: 'td_a',
              accountId: 100,
              displayName: 'Alpha',
              isPremium: false,
            ),
            TelegramAccountSlot(
              slotId: 'slot_b',
              databaseDirectoryName: 'td_b',
              accountId: 200,
              displayName: 'Beta',
              isPremium: true,
            ),
          ],
        ),
      );
      final manager = TelegramRuntimeManager(
        appConfig: const TelegramAppConfig(
          apiId: 1,
          apiHash: 'hash',
          useTestDc: false,
        ),
        store: store,
        runtimeFactory: factory,
      );

      await manager.initialize();
      expect(manager.activeAccountId, 100);

      await manager.switchToAccount(200);
      expect(manager.activeAccountId, 200);
      expect(factory.clientForSlot('slot_a').logoutCalls, isEmpty);

      await manager.logoutAccount(200);
      expect(factory.clientForSlot('slot_b').logoutCalls, [200]);
      expect(manager.activeAccountId, 100);
      expect(
        manager.slots.map((slot) => slot.accountId).toList(growable: false),
        [100],
      );
    },
  );
}

class FakeTelegramRuntimeFactory implements TelegramRuntimeFactory {
  final Map<String, FakeTelegramClient> _clients = {};
  final Map<String, _NoopBridge> _bridges = {};

  @override
  Future<TelegramPlatformRuntime> create({
    required TelegramAccountSlot slot,
    required TelegramAppConfig appConfig,
  }) async {
    final client = _clients.putIfAbsent(slot.slotId, FakeTelegramClient.new);
    final bridge = _bridges.putIfAbsent(slot.slotId, _NoopBridge.new);
    client.sessions = [
      if (slot.accountId != null)
        TelegramSessionSummary(
          accountId: slot.accountId!,
          displayName: slot.displayName ?? 'Account ${slot.accountId}',
          isPremium: slot.isPremium,
        ),
    ];
    return TelegramPlatformRuntime(
      client: client,
      bridge: bridge,
      onDispose: () async {},
    );
  }

  void emitSessions(String slotId, List<TelegramSessionSummary> sessions) {
    final client = _clients[slotId];
    if (client == null) {
      throw StateError('No fake runtime exists for $slotId.');
    }
    client.pushSessions(sessions);
  }

  FakeTelegramClient clientForSlot(String slotId) {
    final client = _clients[slotId];
    if (client == null) {
      throw StateError('No fake runtime exists for $slotId.');
    }
    return client;
  }
}

class FakeTelegramClient implements TelegramClient {
  FakeTelegramClient();

  final StreamController<TelegramAuthState> _authStates =
      StreamController<TelegramAuthState>.broadcast();
  final StreamController<List<TelegramSessionSummary>> _sessionsController =
      StreamController<List<TelegramSessionSummary>>.broadcast();
  final StreamController<List<TelegramChatSummary>> _chatsController =
      StreamController<List<TelegramChatSummary>>.broadcast();
  final StreamController<List<TelegramChatFolderSummary>> _foldersController =
      StreamController<List<TelegramChatFolderSummary>>.broadcast();

  final List<int> logoutCalls = [];
  TelegramAuthState authState = TelegramAuthState.loggedOut;
  List<TelegramSessionSummary> sessions = const [];

  @override
  bool get supportsPlatform => true;

  @override
  String? get unsupportedReason => null;

  @override
  TelegramAuthState get currentAuthState => authState;

  @override
  List<TelegramSessionSummary> get currentSessions => sessions;

  @override
  List<TelegramChatSummary> get currentChats => const [];

  @override
  List<TelegramChatFolderSummary> get currentChatFolders => const [];

  @override
  Stream<TelegramAuthState> authStateStream() => _authStates.stream;

  @override
  Stream<List<TelegramSessionSummary>> sessionsStream() =>
      _sessionsController.stream;

  @override
  Stream<List<TelegramChatSummary>> chatsStream() => _chatsController.stream;

  @override
  Stream<List<TelegramChatFolderSummary>> chatFoldersStream() =>
      _foldersController.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> loadMoreChats() async {}

  @override
  Future<void> logout({required int accountId}) async {
    logoutCalls.add(accountId);
    sessions = const [];
    authState = TelegramAuthState.loggedOut;
    _sessionsController.add(sessions);
    _authStates.add(authState);
  }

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

  void pushSessions(List<TelegramSessionSummary> next) {
    sessions = next;
    authState = next.isEmpty
        ? TelegramAuthState.loggedOut
        : TelegramAuthState.ready;
    _sessionsController.add(next);
    _authStates.add(authState);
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

class _NoopBridge extends TdlibBridge {
  _NoopBridge() : super(databaseDirectoryName: '__test__');

  @override
  Future<void> initialize() async {}

  @override
  Future<Map<String, dynamic>> request(
    Map<String, dynamic> request, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    return const {'@type': 'ok'};
  }

  @override
  void send(Map<String, dynamic> request) {}

  @override
  void dispose() {}
}

class InMemoryTelegramRuntimeStore implements TelegramRuntimeStore {
  InMemoryTelegramRuntimeStore({PersistedTelegramRuntime? persisted})
    : _persisted =
          persisted ??
          const PersistedTelegramRuntime(activeSlotId: null, slots: []);

  PersistedTelegramRuntime _persisted;
  String? savedActiveSlotId;
  List<TelegramAccountSlot> savedSlots = const [];

  @override
  Future<PersistedTelegramRuntime> load() async => _persisted;

  @override
  Future<void> save({
    required String? activeSlotId,
    required List<TelegramAccountSlot> slots,
  }) async {
    savedActiveSlotId = activeSlotId;
    savedSlots = slots;
    _persisted = PersistedTelegramRuntime(
      activeSlotId: activeSlotId,
      slots: slots,
    );
  }
}
