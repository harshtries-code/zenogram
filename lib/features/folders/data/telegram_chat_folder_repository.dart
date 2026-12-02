import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/folders/data/chat_folder_repository.dart';
import 'package:zenogram/features/folders/domain/chat_folder_draft.dart';

class TelegramChatFolderRepository implements ChatFolderRepository {
  TelegramChatFolderRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static ChatFolderRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedChatFolderRepository.instance();
    }
    return _instance ??= TelegramChatFolderRepository._(bridge: bridge);
  }

  static TelegramChatFolderRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<Map<String, dynamic>?> loadFolder(int folderId) async {
    final response = await _bridge.request({
      '@type': 'getChatFolder',
      'chat_folder_id': folderId,
    });
    if (response['@type'] == 'error') {
      return null;
    }
    return response;
  }

  @override
  Future<void> createFolder(ChatFolderDraft draft) async {
    final response = await _bridge.request({
      '@type': 'createChatFolder',
      'folder': draft.toJson(),
    });
    _throwIfError(response);
  }

  @override
  Future<void> updateFolder({
    required int folderId,
    required ChatFolderDraft draft,
    required Map<String, dynamic>? existing,
  }) async {
    final response = await _bridge.request({
      '@type': 'editChatFolder',
      'chat_folder_id': folderId,
      'folder': draft.toJson(existing: existing),
    });
    _throwIfError(response);
  }

  @override
  Future<void> deleteFolder(int folderId) async {
    final response = await _bridge.request({
      '@type': 'deleteChatFolder',
      'chat_folder_id': folderId,
      'leave_chat_ids': const [],
    });
    _throwIfError(response);
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedChatFolderRepository implements ChatFolderRepository {
  UnsupportedChatFolderRepository._();

  static UnsupportedChatFolderRepository? _instance;

  static UnsupportedChatFolderRepository instance() {
    return _instance ??= UnsupportedChatFolderRepository._();
  }

  @override
  Future<Map<String, dynamic>?> loadFolder(int folderId) async {
    throw UnsupportedError('Chat folders are not available here.');
  }

  @override
  Future<void> createFolder(ChatFolderDraft draft) async {
    throw UnsupportedError('Chat folders are not available here.');
  }

  @override
  Future<void> updateFolder({
    required int folderId,
    required ChatFolderDraft draft,
    required Map<String, dynamic>? existing,
  }) async {
    throw UnsupportedError('Chat folders are not available here.');
  }

  @override
  Future<void> deleteFolder(int folderId) async {
    throw UnsupportedError('Chat folders are not available here.');
  }
}
