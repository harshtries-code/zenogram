import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';

enum ZenogramAuthStage {
  bootstrapping,
  configurationMissing,
  unsupportedPlatform,
  loggedOut,
  awaitingPhoneNumber,
  awaitingCode,
  awaitingPassword,
  authenticated,
}

class AuthController extends ChangeNotifier {
  AuthController({
    required TelegramClient telegramClient,
    required TelegramAppConfig appConfig,
  }) : _telegramClient = telegramClient,
       _appConfig = appConfig;

  factory AuthController.instance() {
    return _instance ??= AuthController(
      telegramClient: TelegramServiceLocator.instance.client,
      appConfig: TelegramServiceLocator.instance.appConfig,
    );
  }

  static AuthController? _instance;

  final TelegramClient _telegramClient;
  final TelegramAppConfig _appConfig;

  StreamSubscription<TelegramAuthState>? _authSubscription;
  TelegramAuthState _rawAuthState = TelegramAuthState.uninitialized;
  bool _initialized = false;
  bool _busy = false;
  String? _lastError;

  bool get initialized => _initialized;
  bool get isConfigured => _appConfig.isConfigured;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  String? get configurationIssue => _appConfig.validationIssue;
  String? get unsupportedReason => _telegramClient.unsupportedReason;
  bool get supportsPlatform => _telegramClient.supportsPlatform;

  ZenogramAuthStage get stage {
    if (!isConfigured) {
      return ZenogramAuthStage.configurationMissing;
    }

    if (!supportsPlatform) {
      return ZenogramAuthStage.unsupportedPlatform;
    }

    return switch (_rawAuthState) {
      TelegramAuthState.uninitialized => ZenogramAuthStage.bootstrapping,
      TelegramAuthState.loggedOut => ZenogramAuthStage.loggedOut,
      TelegramAuthState.awaitingPhoneNumber =>
        ZenogramAuthStage.awaitingPhoneNumber,
      TelegramAuthState.awaitingCode => ZenogramAuthStage.awaitingCode,
      TelegramAuthState.awaitingPassword => ZenogramAuthStage.awaitingPassword,
      TelegramAuthState.ready => ZenogramAuthStage.authenticated,
    };
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _rawAuthState = _telegramClient.currentAuthState;

    if (isConfigured && supportsPlatform) {
      _authSubscription = _telegramClient.authStateStream().listen(
        (state) {
          _rawAuthState = state;
          _lastError = null;
          notifyListeners();
        },
        onError: (Object error) {
          _lastError = _presentableError(error);
          notifyListeners();
        },
      );
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> submitPhoneNumber(String phoneNumber) {
    return _run(() => _telegramClient.submitPhoneNumber(phoneNumber));
  }

  Future<void> submitCode(String code) {
    return _run(() => _telegramClient.submitCode(code));
  }

  Future<void> resendCode() {
    return _run(_telegramClient.resendCode);
  }

  Future<void> submitPassword(String password) {
    return _run(() => _telegramClient.submitPassword(password));
  }

  void clearError() {
    if (_lastError == null) {
      return;
    }

    _lastError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!isConfigured || !supportsPlatform || _busy) {
      return;
    }

    _busy = true;
    _lastError = null;
    notifyListeners();

    try {
      await action();
    } catch (error) {
      _lastError = _presentableError(error);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  String _presentableError(Object error) {
    final raw = error.toString().replaceFirst('Bad state: ', '').trim();
    final normalized = raw.toUpperCase();

    if (normalized.contains('PHONE_NUMBER_INVALID')) {
      return 'Enter a valid phone number.';
    }
    if (normalized.contains('PHONE_CODE_INVALID')) {
      return 'That code is not correct. Try again.';
    }
    if (normalized.contains('PHONE_CODE_EXPIRED')) {
      return 'That code expired. Request a new one.';
    }
    if (normalized.contains('PASSWORD_HASH_INVALID')) {
      return 'That password is not correct.';
    }
    if (normalized.contains('FLOOD_WAIT')) {
      return 'Too many attempts. Wait a moment and try again.';
    }
    if (normalized.contains('NETWORK')) {
      return 'Check your connection and try again.';
    }
    if (normalized.contains('TIMEOUT') ||
        normalized.contains('BRIDGE') ||
        normalized.contains('TDLIB') ||
        normalized.contains('NOT INITIALIZED')) {
      return 'Zenogram could not reach Telegram. Try again in a moment.';
    }
    if (raw.isEmpty) {
      return 'Something went wrong. Try again.';
    }
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }
}
