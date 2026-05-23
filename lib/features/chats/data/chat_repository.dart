import 'package:zenogram/features/chats/domain/chat_summary.dart';

abstract class ChatRepository {
  Stream<List<ChatSummary>> watchChats();
  Stream<List<ChatFolderSummary>> watchFolders();
  List<ChatSummary> get currentChats;
  List<ChatFolderSummary> get currentFolders;
  Future<void> loadMoreChats();
}
