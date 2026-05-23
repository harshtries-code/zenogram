import 'package:zenogram/core/notifications/app_notification_policy.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/accounts/application/account_session_controller.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/application/chat_list_controller.dart';

class AppBootstrap {
  AppBootstrap._();

  static final AppBootstrap instance = AppBootstrap._();

  Future<void> initialize() async {
    await AppSettingsController.instance.initialize();
    await TelegramServiceLocator.instance.runtime.initialize();
    await AuthController.instance().initialize();
    await AccountSessionController.instance().initialize();
    await ChatListController.instance().initialize();

    // Initializes core policy boundaries early so feature slices can depend on
    // stable app-level notification rules.
    ZenogramNotificationPolicy.instance.bind(
      AppSettingsController.instance,
    );
  }
}
