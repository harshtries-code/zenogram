import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

class TelegramChatRepository implements ChatRepository {
  TelegramChatRepository({required TelegramClient telegramClient})
    : _telegramClient = telegramClient;

  factory TelegramChatRepository.instance() {
    return _instance ??= TelegramChatRepository(
      telegramClient: TelegramServiceLocator.instance.client,
    );
  }

  static TelegramChatRepository? _instance;

  final TelegramClient _telegramClient;

  @override
  List<ChatSummary> get currentChats => _telegramClient.currentChats
      .map(ChatSummary.fromTelegram)
      .toList(growable: false);

  @override
  List<ChatFolderSummary> get currentFolders => _telegramClient
      .currentChatFolders
      .map(ChatFolderSummary.fromTelegram)
      .toList(growable: false);

  @override
  Stream<List<ChatSummary>> watchChats() {
    return _telegramClient.chatsStream().map(
      (chats) => chats.map(ChatSummary.fromTelegram).toList(growable: false),
    );
  }

  @override
  Stream<List<ChatFolderSummary>> watchFolders() {
    return _telegramClient.chatFoldersStream().map(
      (folders) =>
          folders.map(ChatFolderSummary.fromTelegram).toList(growable: false),
    );
  }

  @override
  Future<void> loadMoreChats() {
    return _telegramClient.loadMoreChats();
  }

  @override
  Future<void> setChatPinned(int chatId, bool pinned) {
    return _telegramClient.setChatPinned(chatId, pinned);
  }

  @override
  Future<void> setChatMuted(int chatId, bool muted) {
    return _telegramClient.setChatMuted(chatId, muted);
  }

  @override
  Future<void> setChatArchived(int chatId, bool archived) {
    return _telegramClient.setChatArchived(chatId, archived);
  }

  @override
  Future<ChatSummary?> resolvePublicChat(String username) async {
    final summary = await _telegramClient.resolvePublicChat(username);
    if (summary == null) {
      return null;
    }
    return ChatSummary.fromTelegram(summary);
  }

  @override
  Future<ChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  }) async {
    final summary = await _telegramClient.importContact(
      phoneNumber: phoneNumber,
      firstName: firstName,
      lastName: lastName,
    );
    if (summary == null) {
      return null;
    }
    return ChatSummary.fromTelegram(summary);
  }
}
