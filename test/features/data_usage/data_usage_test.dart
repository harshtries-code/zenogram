import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/data_usage/domain/data_usage.dart';

void main() {
  group('parseFastUsage', () {
    test('parses all size fields', () {
      final usage = parseFastUsage({
        'files_size': 100,
        'file_count': 3,
        'database_size': 50,
        'language_pack_database_size': 5,
        'log_size': 7,
      });

      expect(usage, isNotNull);
      expect(usage!.filesBytes, 100);
      expect(usage.fileCount, 3);
      expect(usage.totalBytes, 162);
    });

    test('returns null for errors', () {
      expect(parseFastUsage(null), isNull);
      expect(parseFastUsage({'@type': 'error'}), isNull);
    });
  });

  group('parseChatUsage', () {
    test('sorts chats by size descending and skips bad rows', () {
      final entries = parseChatUsage({
        'by_chat': [
          {'chat_id': 1, 'size': 10, 'count': 1},
          {'chat_id': 2, 'size': 99, 'count': 4},
          {'size': 5},
          'nope',
        ],
      });

      expect(entries.length, 2);
      expect(entries.first.chatId, 2);
      expect(entries.first.fileCount, 4);
    });
  });

  group('optimizeStorageRequest', () {
    test('clears everything by default', () {
      final request = optimizeStorageRequest();
      expect(request['@type'], 'optimizeStorage');
      expect(request['chat_ids'], isEmpty);
      expect(request['ttl'], 0);
    });

    test('scopes to one chat when requested', () {
      final request = optimizeStorageRequest(chatIds: [42]);
      expect(request['chat_ids'], [42]);
    });
  });

  group('formatBytes', () {
    test('formats across units', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1 KB');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(5 * 1024 * 1024), '5 MB');
      expect(formatBytes((2.5 * 1024 * 1024 * 1024).round()), '2.5 GB');
      expect(formatBytes(-8), '0 B');
    });
  });
}
