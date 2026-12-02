import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/data/telegram_message_repository.dart';

void main() {
  group('parseMinithumbnail', () {
    test('decodes base64 payloads', () {
      final bytes = parseMinithumbnail({
        '@type': 'minithumbnail',
        'width': 32,
        'height': 32,
        'data': base64Encode([1, 2, 3, 4]),
      });
      expect(bytes, [1, 2, 3, 4]);
    });

    test('rejects missing and corrupt payloads', () {
      expect(parseMinithumbnail(null), isNull);
      expect(parseMinithumbnail({}), isNull);
      expect(parseMinithumbnail({'data': ''}), isNull);
      expect(parseMinithumbnail({'data': '!!!not-base64!!!'}), isNull);
    });
  });
}
