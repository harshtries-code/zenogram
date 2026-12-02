import 'package:flutter/foundation.dart';
import 'package:zenogram/core/telegram/android_telegram_client.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_account_slot.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';

class TelegramPlatformRuntime {
  TelegramPlatformRuntime({
    required this.client,
    required this.bridge,
    required this.onDispose,
  });

  final TelegramClient client;
  final TdlibBridge? bridge;
  final Future<void> Function() onDispose;

  Future<void> dispose() => onDispose();
}

abstract class TelegramRuntimeFactory {
  Future<TelegramPlatformRuntime> create({
    required TelegramAccountSlot slot,
    required TelegramAppConfig appConfig,
  });
}

class DefaultTelegramRuntimeFactory implements TelegramRuntimeFactory {
  const DefaultTelegramRuntimeFactory();

  @override
  Future<TelegramPlatformRuntime> create({
    required TelegramAccountSlot slot,
    required TelegramAppConfig appConfig,
  }) async {
    if (kIsWeb) {
      return TelegramPlatformRuntime(
        client: UnsupportedPlatformTelegramClient(
          reason: 'Zenogram Telegram transport is not available on web.',
        ),
        bridge: null,
        onDispose: () async {},
      );
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final bridge = TdlibBridge(
        databaseDirectoryName: slot.databaseDirectoryName,
      );
      await bridge.initialize();
      final client = AndroidTelegramClient(
        bridge: bridge,
        appConfig: appConfig,
      );
      await client.initialize();
      return TelegramPlatformRuntime(
        client: client,
        bridge: bridge,
        onDispose: () async {
          client.dispose();
          bridge.dispose();
        },
      );
    }

    return TelegramPlatformRuntime(
      client: UnsupportedPlatformTelegramClient(
        reason:
            'Telegram transport is currently wired only for Android in this build.',
      ),
      bridge: null,
      onDispose: () async {},
    );
  }
}
