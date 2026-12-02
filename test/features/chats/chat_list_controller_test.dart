import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/application/chat_list_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

void main() {
  test(
    'chat list controller reports configuration missing when telegram keys are absent',
    () async {
      final authController = AuthController(
        telegramClient: FakeTelegramClient(),
        appConfig: const TelegramAppConfig(
          apiId: null,
          apiHash: '',
          useTestDc: false,
        ),
      );
      final controller = ChatListController(
        authController: authController,
        repository: FakeChatRepository.empty(),
      );

      await authController.initialize();
      await controller.initialize();

      expect(controller.status, ChatListStatus.configurationMissing);
    },
  );

  test('chat list controller stays signed out until auth is ready', () async {
    final telegramClient = FakeTelegramClient()
      ..currentAuthStateValue = TelegramAuthState.loggedOut;
    final authController = AuthController(
      telegramClient: telegramClient,
      appConfig: const TelegramAppConfig(
        apiId: 10,
        apiHash: 'hash',
        useTestDc: false,
      ),
    );
    final controller = ChatListController(
      authController: authController,
      repository: FakeChatRepository.empty(),
    );

    await authController.initialize();
    await controller.initialize();

    expect(controller.status, ChatListStatus.signedOut);
  });

  test('chat list controller filters loaded chats and folders', () async {
    final telegramClient = FakeTelegramClient()
      ..currentAuthStateValue = TelegramAuthState.ready;
    final authController = AuthController(
      telegramClient: telegramClient,
      appConfig: const TelegramAppConfig(
        apiId: 10,
        apiHash: 'hash',
        useTestDc: false,
      ),
    );
    final repository = FakeChatRepository(
      current: const [
        ChatSummary(
          chatId: 1,
          title: 'Saved Messages',
          preview: 'Vault item',
          timestampLabel: '9:41',
          unreadCount: 1,
          avatarLabel: 'S',
          avatarColor: Color(0xFF2AABEE),
          type: TelegramConversationType.privateChat,
          isMuted: false,
          isPinned: true,
          isArchived: false,
          folderIds: [7],
        ),
        ChatSummary(
          chatId: 2,
          title: 'Join Bot',
          preview: '/start',
          timestampLabel: '8:00',
          unreadCount: 0,
          avatarLabel: 'J',
          avatarColor: Color(0xFF34C759),
          type: TelegramConversationType.bot,
          isMuted: false,
          isPinned: false,
          isArchived: true,
          folderIds: [],
        ),
      ],
      folders: const [
        ChatFolderSummary(
          folderId: 7,
          title: 'Work',
          iconName: 'briefcase',
          isArchived: false,
        ),
      ],
    );
    final controller = ChatListController(
      authController: authController,
      repository: repository,
    );

    await authController.initialize();
    await controller.initialize();

    expect(controller.status, ChatListStatus.ready);
    expect(controller.visibleChats.length, 1);

    controller.selectFolder(7);
    expect(controller.visibleChats.single.title, 'Saved Messages');

    controller.selectFolder(ChatListController.archivedFolderId);
    expect(controller.visibleChats.single.title, 'Join Bot');

    controller.selectFolder(null);
    controller.setFilter(ChatListFilter.bots);
    expect(controller.visibleChats, isEmpty);
  });
}

class FakeTelegramClient implements TelegramClient {
  TelegramAuthState currentAuthStateValue = TelegramAuthState.uninitialized;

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
  Future<void> loadMoreChats() async {}

  @override
  Future<void> logout({required int accountId}) async {}

  @override
  Future<void> resendCode() async {}

  @override
  Future<void> submitCode(String code) async {}

  @override
  Future<void> submitPassword(String password) async {}

  @override
  Future<void> submitPhoneNumber(String phoneNumber) async {}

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

class FakeChatRepository implements ChatRepository {
  FakeChatRepository({
    required List<ChatSummary> current,
    List<ChatFolderSummary> folders = const [],
  }) : _current = current,
       _folders = folders;

  FakeChatRepository.empty() : _current = const [], _folders = const [];

  final List<ChatSummary> _current;
  final List<ChatFolderSummary> _folders;

  @override
  List<ChatSummary> get currentChats => _current;

  @override
  List<ChatFolderSummary> get currentFolders => _folders;

  @override
  Future<void> loadMoreChats() async {}

  @override
  Future<void> setChatPinned(int chatId, bool pinned) async {}

  @override
  Future<void> setChatMuted(int chatId, bool muted) async {}

  @override
  Future<void> setChatArchived(int chatId, bool archived) async {}

  @override
  Future<ChatSummary?> resolvePublicChat(String username) async => null;

  @override
  Future<ChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  }) async => null;

  @override
  Stream<List<ChatSummary>> watchChats() => const Stream.empty();

  @override
  Stream<List<ChatFolderSummary>> watchFolders() => const Stream.empty();
}
