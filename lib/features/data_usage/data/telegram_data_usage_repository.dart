import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/data_usage/data/data_usage_repository.dart';
import 'package:zenogram/features/data_usage/domain/data_usage.dart';

class TelegramDataUsageRepository implements DataUsageRepository {
  TelegramDataUsageRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static DataUsageRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedDataUsageRepository.instance();
    }
    return _instance ??= TelegramDataUsageRepository._(bridge: bridge);
  }

  static TelegramDataUsageRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<DataUsage> loadUsage({int chatLimit = 50}) async {
    final fast = await _bridge.request({'@type': 'getStorageStatisticsFast'});
    _throwIfError(fast);
    final base = parseFastUsage(fast);
    if (base == null) {
      throw StateError('Could not read storage statistics.');
    }
    final full = await _bridge.request({
      '@type': 'getStorageStatistics',
      'chat_limit': chatLimit,
    });
    _throwIfError(full);
    return DataUsage(
      filesBytes: base.filesBytes,
      fileCount: base.fileCount,
      databaseBytes: base.databaseBytes,
      languagePackBytes: base.languagePackBytes,
      logBytes: base.logBytes,
      byChat: parseChatUsage(full),
    );
  }

  @override
  Future<void> clearCache() async {
    final response = await _bridge.request(optimizeStorageRequest());
    _throwIfError(response);
  }

  @override
  Future<void> clearChatCache(int chatId) async {
    final response = await _bridge.request(
      optimizeStorageRequest(chatIds: [chatId]),
    );
    _throwIfError(response);
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedDataUsageRepository implements DataUsageRepository {
  UnsupportedDataUsageRepository._();

  static UnsupportedDataUsageRepository? _instance;

  static UnsupportedDataUsageRepository instance() {
    return _instance ??= UnsupportedDataUsageRepository._();
  }

  @override
  Future<DataUsage> loadUsage({int chatLimit = 50}) async {
    throw UnsupportedError('Storage statistics are not available here.');
  }

  @override
  Future<void> clearCache() async {
    throw UnsupportedError('Storage settings are not available here.');
  }

  @override
  Future<void> clearChatCache(int chatId) async {
    throw UnsupportedError('Storage settings are not available here.');
  }
}
