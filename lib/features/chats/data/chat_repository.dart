import 'package:zenogram/features/chats/domain/chat_summary.dart';

abstract class ChatRepository {
  Stream<List<ChatSummary>> watchChats();
  Stream<List<ChatFolderSummary>> watchFolders();
  List<ChatSummary> get currentChats;
  List<ChatFolderSummary> get currentFolders;
  Future<void> loadMoreChats();
  Future<void> setChatPinned(int chatId, bool pinned);
  Future<void> setChatMuted(int chatId, bool muted);
  Future<void> setChatArchived(int chatId, bool archived);
  Future<ChatSummary?> resolvePublicChat(String username);
  Future<ChatSummary?> importContact({
    required String phoneNumber,
    required String firstName,
    required String lastName,
  });
}
