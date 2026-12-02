import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';

enum ZenogramNotificationCategory { chats, storageTransfers, transferProgress }

class ZenogramNotificationChannelIds {
  ZenogramNotificationChannelIds._();

  static const chats = 'zenogram.chats';
  static const storageTransfers = 'zenogram.storage.transfers';
  static const transferProgress = 'zenogram.storage.progress';
}

class ZenogramNotificationPolicy {
  ZenogramNotificationPolicy._();

  static final ZenogramNotificationPolicy instance =
      ZenogramNotificationPolicy._();

  AppSettingsController? _settingsController;

  void bind(AppSettingsController settingsController) {
    _settingsController = settingsController;
  }

  bool isEnabled(ZenogramNotificationCategory category) {
    final settings = _settingsController?.settings ?? AppSettings.defaults();

    return shouldNotify(category, settings);
  }

  static bool shouldNotify(
    ZenogramNotificationCategory category,
    AppSettings settings,
  ) {
    return switch (category) {
      ZenogramNotificationCategory.chats => settings.chatNotificationsEnabled,
      ZenogramNotificationCategory.storageTransfers =>
        settings.storageNotificationsEnabled,
      ZenogramNotificationCategory.transferProgress =>
        settings.storageNotificationsEnabled &&
            settings.transferProgressNotificationsEnabled,
    };
  }
}
