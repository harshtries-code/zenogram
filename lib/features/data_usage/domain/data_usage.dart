import 'package:flutter/foundation.dart';

/// Local disk usage of the Telegram database and cached files.
@immutable
class DataUsage {
  const DataUsage({
    required this.filesBytes,
    required this.fileCount,
    required this.databaseBytes,
    required this.languagePackBytes,
    required this.logBytes,
    required this.byChat,
  });

  final int filesBytes;
  final int fileCount;
  final int databaseBytes;
  final int languagePackBytes;
  final int logBytes;
  final List<ChatUsage> byChat;

  int get totalBytes =>
      filesBytes + databaseBytes + languagePackBytes + logBytes;
}

@immutable
class ChatUsage {
  const ChatUsage({
    required this.chatId,
    required this.sizeBytes,
    required this.fileCount,
  });

  final int chatId;
  final int sizeBytes;
  final int fileCount;
}

/// Parses a TDLib `storageStatisticsFast` response.
DataUsage? parseFastUsage(Map<String, dynamic>? response) {
  if (response == null || response['@type'] == 'error') {
    return null;
  }
  return DataUsage(
    filesBytes: response['files_size'] as int? ?? 0,
    fileCount: response['file_count'] as int? ?? 0,
    databaseBytes: response['database_size'] as int? ?? 0,
    languagePackBytes: response['language_pack_database_size'] as int? ?? 0,
    logBytes: response['log_size'] as int? ?? 0,
    byChat: const [],
  );
}

/// Parses a TDLib `storageStatistics` response into per-chat entries.
List<ChatUsage> parseChatUsage(Map<String, dynamic>? response) {
  final list = response?['by_chat'];
  if (list is! List || list.isEmpty) {
    return const [];
  }
  final entries = <ChatUsage>[];
  for (final raw in list.whereType<Map<String, dynamic>>()) {
    final chatId = raw['chat_id'] as int?;
    if (chatId == null) {
      continue;
    }
    entries.add(
      ChatUsage(
        chatId: chatId,
        sizeBytes: raw['size'] as int? ?? 0,
        fileCount: raw['count'] as int? ?? 0,
      ),
    );
  }
  entries.sort((left, right) => right.sizeBytes.compareTo(left.sizeBytes));
  return entries;
}

/// Builds an `optimizeStorage` request that wipes cached files.
///
/// An empty [chatIds] list clears everything; otherwise only the listed
/// chats are optimized.
Map<String, dynamic> optimizeStorageRequest({List<int> chatIds = const []}) {
  return {
    '@type': 'optimizeStorage',
    'size': 0,
    'ttl': 0,
    'count': 0,
    'immunity_delay': 0,
    'file_types': const [],
    'chat_ids': chatIds,
    'exclude_chat_ids': const [],
    'return_deleted_file_statistics': false,
    'chat_limit': 0,
  };
}

/// Formats a byte count as `1.2 GB`, `34 MB`, `5 KB`, or `128 B`.
String formatBytes(int bytes) {
  if (bytes < 0) {
    return '0 B';
  }
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  if (unit == 0) {
    return '$bytes B';
  }
  final text = value.toStringAsFixed(1);
  final trimmed = text.endsWith('.0')
      ? text.substring(0, text.length - 2)
      : text;
  return '$trimmed ${units[unit]}';
}
