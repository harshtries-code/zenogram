import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/domain/chat_discussion.dart';

abstract class ChatReadRepository {
  /// Marks a whole chat read via its last message.
  Future<void> markChatRead(int chatId);
}

class TelegramChatReadRepository implements ChatReadRepository {
  TelegramChatReadRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static ChatReadRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedChatReadRepository.instance();
    }
    return _instance ??= TelegramChatReadRepository._(bridge: bridge);
  }

  static TelegramChatReadRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<void> markChatRead(int chatId) async {
    final chat = await _bridge.request({'@type': 'getChat', 'chat_id': chatId});
    if (chat['@type'] == 'error') {
      throw StateError(chat['message'] as String? ?? 'TDLib error');
    }
    final lastId = lastMessageIdFromChat(chat);
    if (lastId == null) {
      return;
    }
    final response = await _bridge.request({
      '@type': 'viewMessages',
      'chat_id': chatId,
      'message_ids': [lastId],
      'force_read': true,
    });
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedChatReadRepository implements ChatReadRepository {
  UnsupportedChatReadRepository._();

  static UnsupportedChatReadRepository? _instance;

  static UnsupportedChatReadRepository instance() {
    return _instance ??= UnsupportedChatReadRepository._();
  }

  @override
  Future<void> markChatRead(int chatId) async {
    throw UnsupportedError('Chat actions are not available here.');
  }
}
