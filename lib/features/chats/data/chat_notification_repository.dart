import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/domain/chat_mute.dart';

abstract class ChatNotificationRepository {
  Future<ChatMuteState> loadMuteState(int chatId);
  Future<void> setMuteFor({required int chatId, required int seconds});
}

class TelegramChatNotificationRepository implements ChatNotificationRepository {
  TelegramChatNotificationRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static ChatNotificationRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedChatNotificationRepository.instance();
    }
    return _instance ??= TelegramChatNotificationRepository._(bridge: bridge);
  }

  static TelegramChatNotificationRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<ChatMuteState> loadMuteState(int chatId) async {
    final chat = await _bridge.request({'@type': 'getChat', 'chat_id': chatId});
    if (chat['@type'] == 'error') {
      throw StateError(chat['message'] as String? ?? 'TDLib error');
    }
    return parseMuteState(chat);
  }

  @override
  Future<void> setMuteFor({required int chatId, required int seconds}) async {
    final chat = await _bridge.request({'@type': 'getChat', 'chat_id': chatId});
    if (chat['@type'] == 'error') {
      throw StateError(chat['message'] as String? ?? 'TDLib error');
    }
    final settings = Map<String, dynamic>.from(
      chat['notification_settings'] as Map<String, dynamic>? ?? const {},
    );
    settings['@type'] = 'chatNotificationSettings';
    settings['use_default_mute_for'] = false;
    settings['mute_for'] = seconds;
    final response = await _bridge.request({
      '@type': 'setChatNotificationSettings',
      'chat_id': chatId,
      'notification_settings': settings,
    });
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedChatNotificationRepository
    implements ChatNotificationRepository {
  UnsupportedChatNotificationRepository._();

  static UnsupportedChatNotificationRepository? _instance;

  static UnsupportedChatNotificationRepository instance() {
    return _instance ??= UnsupportedChatNotificationRepository._();
  }

  @override
  Future<ChatMuteState> loadMuteState(int chatId) async {
    throw UnsupportedError('Notifications are not available here.');
  }

  @override
  Future<void> setMuteFor({required int chatId, required int seconds}) async {
    throw UnsupportedError('Notifications are not available here.');
  }
}
