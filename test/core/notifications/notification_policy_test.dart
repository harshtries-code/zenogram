import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/notifications/app_notification_policy.dart';
import 'package:zenogram/core/settings/app_settings.dart';

void main() {
  group('ZenogramNotificationPolicy.shouldNotify', () {
    test('enables everything by default', () {
      final settings = AppSettings.defaults();

      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.chats,
          settings,
        ),
        isTrue,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.storageTransfers,
          settings,
        ),
        isTrue,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.transferProgress,
          settings,
        ),
        isTrue,
      );
    });

    test('chat and storage toggles act independently', () {
      final chatsOff = AppSettings.defaults().copyWith(
        chatNotificationsEnabled: false,
      );

      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.chats,
          chatsOff,
        ),
        isFalse,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.storageTransfers,
          chatsOff,
        ),
        isTrue,
      );
    });

    test('progress requires both storage and progress toggles', () {
      final progressOff = AppSettings.defaults().copyWith(
        transferProgressNotificationsEnabled: false,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.transferProgress,
          progressOff,
        ),
        isFalse,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.storageTransfers,
          progressOff,
        ),
        isTrue,
      );

      final storageOff = AppSettings.defaults().copyWith(
        storageNotificationsEnabled: false,
      );
      expect(
        ZenogramNotificationPolicy.shouldNotify(
          ZenogramNotificationCategory.transferProgress,
          storageOff,
        ),
        isFalse,
      );
    });
  });
}
