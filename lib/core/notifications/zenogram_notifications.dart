import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:zenogram/core/notifications/app_notification_policy.dart';

/// OS notification delivery for chats and vault transfers.
///
/// All posting is policy-gated ([ZenogramNotificationPolicy]) and
/// best-effort: notification failures never break app flows.
class ZenogramNotifications {
  ZenogramNotifications._();

  static final ZenogramNotifications instance = ZenogramNotifications._();

  static const Duration _progressThrottle = Duration(seconds: 2);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<String, int> _transferNotificationIds = {};
  final Map<String, DateTime> _lastProgressPost = {};
  final StreamController<String?> _responsesController =
      StreamController<String?>.broadcast();
  int _nextTransferNotificationId = 100000;
  bool _initialized = false;

  bool get initialized => _initialized;

  /// Notification tap payloads while the app is alive.
  Stream<String?> watchResponses() => _responsesController.stream;

  /// Payload of the notification that launched a dead app, if any.
  ///
  /// Each launch is consumed at most once: the plugin reports the same
  /// launch details until the app is killed again, so callers must call
  /// this only during startup handling.
  Future<String?> consumeLaunchPayload() async {
    if (!_initialized) {
      return null;
    }
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) {
        return null;
      }
      return details?.notificationResponse?.payload;
    } catch (_) {
      return null;
    }
  }

  Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      return;
    }

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          _responsesController.add(response.payload);
        },
      );

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            ZenogramNotificationChannelIds.chats,
            'Messages',
            description: 'Chat messages and mentions.',
            importance: Importance.high,
          ),
        );
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            ZenogramNotificationChannelIds.storageTransfers,
            'Storage transfers',
            description: 'Vault upload and restore completion.',
            importance: Importance.defaultImportance,
          ),
        );
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            ZenogramNotificationChannelIds.transferProgress,
            'Transfer progress',
            description: 'Progress of long-running transfers.',
            importance: Importance.low,
          ),
        );
        await android.requestNotificationsPermission();
      }

      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  Future<void> showChatMessage({
    required int chatId,
    required String title,
    required String body,
  }) async {
    if (!_canPost(ZenogramNotificationCategory.chats)) {
      return;
    }

    try {
      await _plugin.show(
        id: chatId,
        title: title,
        body: body.isEmpty ? 'New message' : body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            ZenogramNotificationChannelIds.chats,
            'Messages',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: 'chat:$chatId',
      );
    } catch (_) {}
  }

  Future<void> showTransferProgress({
    required String transferId,
    required String label,
    required double progress,
  }) async {
    if (!_canPost(ZenogramNotificationCategory.transferProgress)) {
      return;
    }
    if (progress < 1) {
      final lastPost = _lastProgressPost[transferId];
      if (lastPost != null &&
          DateTime.now().difference(lastPost) < _progressThrottle) {
        return;
      }
      _lastProgressPost[transferId] = DateTime.now();
    }

    try {
      await _plugin.show(
        id: _notificationIdForTransfer(transferId),
        title: label,
        body: '${(progress.clamp(0, 1) * 100).round()}% complete',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            ZenogramNotificationChannelIds.transferProgress,
            'Transfer progress',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            showProgress: true,
            maxProgress: 100,
            progress: (progress.clamp(0, 1) * 100).round(),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: 'transfer:$transferId',
      );
    } catch (_) {}
  }

  Future<void> showTransferDone({
    required String transferId,
    required String label,
    required bool success,
    String? errorMessage,
  }) async {
    _lastProgressPost.remove(transferId);
    if (!_canPost(ZenogramNotificationCategory.storageTransfers)) {
      await cancelTransfer(transferId);
      return;
    }

    try {
      await _plugin.show(
        id: _notificationIdForTransfer(transferId),
        title: label,
        body: success
            ? 'Transfer complete'
            : (errorMessage ?? 'Transfer failed'),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            ZenogramNotificationChannelIds.storageTransfers,
            'Storage transfers',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            ongoing: false,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: 'transfer:$transferId',
      );
    } catch (_) {}
  }

  Future<void> cancelTransfer(String transferId) async {
    final id = _transferNotificationIds.remove(transferId);
    _lastProgressPost.remove(transferId);
    if (id == null || !_initialized) {
      return;
    }
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  bool _canPost(ZenogramNotificationCategory category) {
    if (!_initialized) {
      return false;
    }
    return ZenogramNotificationPolicy.instance.isEnabled(category);
  }

  int _notificationIdForTransfer(String transferId) {
    return _transferNotificationIds.putIfAbsent(
      transferId,
      () => _nextTransferNotificationId++,
    );
  }
}
