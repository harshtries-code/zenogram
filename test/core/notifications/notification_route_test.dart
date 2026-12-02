import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/notifications/notification_route.dart';

void main() {
  group('parseNotificationRoute', () {
    test('parses chat payloads', () {
      final route = parseNotificationRoute('chat:123');

      expect(route, isNotNull);
      expect(route!.isChat, isTrue);
      expect(route.chatId, 123);
      expect(route.transferId, isNull);
    });

    test('parses transfer payloads', () {
      final route = parseNotificationRoute('transfer:up-9');

      expect(route, isNotNull);
      expect(route!.isChat, isFalse);
      expect(route.transferId, 'up-9');
    });

    test('rejects malformed payloads', () {
      expect(parseNotificationRoute(null), isNull);
      expect(parseNotificationRoute(''), isNull);
      expect(parseNotificationRoute('chat'), isNull);
      expect(parseNotificationRoute('chat:'), isNull);
      expect(parseNotificationRoute('chat:abc'), isNull);
      expect(parseNotificationRoute(':123'), isNull);
      expect(parseNotificationRoute('other:123'), isNull);
    });
  });
}
