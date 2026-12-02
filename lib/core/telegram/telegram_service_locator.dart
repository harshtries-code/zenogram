import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_runtime_factory.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_runtime_manager.dart';
import 'package:zenogram/core/telegram/telegram_runtime_store.dart';

class TelegramServiceLocator {
  TelegramServiceLocator._();

  static final TelegramServiceLocator instance = TelegramServiceLocator._();

  final TelegramAppConfig appConfig = TelegramAppConfig.fromEnvironment();
  late final TelegramRuntimeManager runtime = TelegramRuntimeManager(
    appConfig: appConfig,
    store: SharedPreferencesTelegramRuntimeStore(),
    runtimeFactory: const DefaultTelegramRuntimeFactory(),
  );

  TelegramClient get client => runtime.client;

  TdlibBridge? get tdlibBridge =>
      runtime.bridge.hasDelegate ? runtime.bridge : null;
}
