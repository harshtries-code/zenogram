import 'package:zenogram/features/data_usage/domain/data_usage.dart';

abstract class DataUsageRepository {
  Future<DataUsage> loadUsage({int chatLimit});
  Future<void> clearCache();
  Future<void> clearChatCache(int chatId);
}
