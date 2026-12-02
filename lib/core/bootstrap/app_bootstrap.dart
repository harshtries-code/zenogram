import 'package:zenogram/core/notifications/app_notification_policy.dart';
import 'package:zenogram/core/notifications/zenogram_notifications.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/accounts/application/account_session_controller.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/application/chat_list_controller.dart';

class AppBootstrap {
  AppBootstrap._();

  static final AppBootstrap instance = AppBootstrap._();

  Future<void> initialize() async {
    // Wave 1: independent subsystems (settings, TDLib runtime, OS
    // notification channels) start together.
    await Future.wait([
      AppSettingsController.instance.initialize(),
      TelegramServiceLocator.instance.runtime.initialize(),
      ZenogramNotifications.instance.initialize(),
    ]);
    // Wave 2: auth binds to the initialized runtime client.
    await AuthController.instance().initialize();
    // Wave 3: account and chat surfaces both depend only on wave 2.
    await Future.wait([
      AccountSessionController.instance().initialize(),
      ChatListController.instance().initialize(),
    ]);

    // Initializes core policy boundaries early so feature slices can depend on
    // stable app-level notification rules.
    ZenogramNotificationPolicy.instance.bind(AppSettingsController.instance);
  }
}
