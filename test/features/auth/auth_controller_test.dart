import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';

void main() {
  test(
    'auth controller reports configuration missing when api config is absent',
    () async {
      final client = FakeTelegramClient();
      final controller = AuthController(
        telegramClient: client,
        appConfig: const TelegramAppConfig(
          apiId: null,
          apiHash: '',
          useTestDc: false,
        ),
      );

      await controller.initialize();

      expect(controller.stage, ZenogramAuthStage.configurationMissing);
      expect(controller.configurationIssue, isNotNull);
    },
  );

  test(
    'auth controller maps telegram auth states and delegates auth actions',
    () async {
      final client = FakeTelegramClient();
      final controller = AuthController(
        telegramClient: client,
        appConfig: const TelegramAppConfig(
          apiId: 12345,
          apiHash: 'hash-value',
          useTestDc: false,
        ),
      );

      await controller.initialize();
      client.pushAuthState(TelegramAuthState.awaitingPhoneNumber);
      await Future<void>.delayed(Duration.zero);
      expect(controller.stage, ZenogramAuthStage.awaitingPhoneNumber);

      await controller.submitPhoneNumber('+911234567890');
      expect(client.phoneNumbers, ['+911234567890']);

      client.pushAuthState(TelegramAuthState.awaitingCode);
      await Future<void>.delayed(Duration.zero);
      expect(controller.stage, ZenogramAuthStage.awaitingCode);

      await controller.submitCode('12345');
      expect(client.codes, ['12345']);

      await controller.resendCode();
      expect(client.resendCount, 1);

      client.pushAuthState(TelegramAuthState.ready);
      await Future<void>.delayed(Duration.zero);
      expect(controller.stage, ZenogramAuthStage.authenticated);
    },
  );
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
  TelegramAuthState currentAuthStateValue = TelegramAuthState.uninitialized;

  final List<String> phoneNumbers = [];
  final List<String> codes = [];
  final List<String> passwords = [];
  int resendCount = 0;

  @override
  bool get supportsPlatform => true;

  @override
  String? get unsupportedReason => null;

  @override
  TelegramAuthState get currentAuthState => currentAuthStateValue;

  @override
  List<TelegramSessionSummary> get currentSessions => const [];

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

  void pushAuthState(TelegramAuthState state) {
    currentAuthStateValue = state;
    _authStates.add(state);
  }

  @override
  Future<void> resendCode() async {
    resendCount += 1;
  }

  @override
  Future<void> submitCode(String code) async {
    codes.add(code);
  }

  @override
  Future<void> submitPassword(String password) async {
    passwords.add(password);
  }

  @override
  Future<void> submitPhoneNumber(String phoneNumber) async {
    phoneNumbers.add(phoneNumber);
  }
}
