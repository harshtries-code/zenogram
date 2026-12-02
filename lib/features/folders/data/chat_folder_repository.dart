import 'package:zenogram/features/folders/domain/chat_folder_draft.dart';

abstract class ChatFolderRepository {
  Future<Map<String, dynamic>?> loadFolder(int folderId);
  Future<void> createFolder(ChatFolderDraft draft);
  Future<void> updateFolder({
    required int folderId,
    required ChatFolderDraft draft,
    required Map<String, dynamic>? existing,
  });
  Future<void> deleteFolder(int folderId);
}
