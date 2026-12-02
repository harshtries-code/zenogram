import 'package:handy_tdlib/handy_tdlib.dart' as td;
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/devices/domain/connected_website.dart';
import 'package:zenogram/features/devices/domain/linked_device.dart';
import 'package:zenogram/features/devices/domain/linked_devices_snapshot.dart';

abstract class LinkedDevicesRepository {
  Future<LinkedDevicesSnapshot> loadSnapshot();
  Future<void> terminateDevice(int sessionId);
  Future<void> terminateAllOtherDevices();
  Future<void> toggleAcceptCalls({
    required int sessionId,
    required bool canAcceptCalls,
  });
  Future<void> toggleAcceptSecretChats({
    required int sessionId,
    required bool canAcceptSecretChats,
  });
  Future<void> setInactiveSessionTtlDays(int inactiveSessionTtlDays);
  Future<void> disconnectWebsite(int websiteId);
}

class TelegramLinkedDevicesRepository implements LinkedDevicesRepository {
  TelegramLinkedDevicesRepository._(this._bridge);

  static TelegramLinkedDevicesRepository? _instance;

  final TdlibBridge _bridge;

  factory TelegramLinkedDevicesRepository.instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      throw UnsupportedError(
        'Linked devices are not available on this platform.',
      );
    }
    return _instance ??= TelegramLinkedDevicesRepository._(bridge);
  }

  @override
  Future<LinkedDevicesSnapshot> loadSnapshot() async {
    final sessionsResponse = await _bridge.request({
      '@type': 'getActiveSessions',
    });
    _throwIfError(sessionsResponse);
    final sessions = td.Sessions.fromJson(sessionsResponse);

    final websitesResponse = await _bridge.request({
      '@type': 'getConnectedWebsites',
    });
    _throwIfError(websitesResponse);
    final websites = td.ConnectedWebsites.fromJson(websitesResponse);

    return LinkedDevicesSnapshot(
      devices: sessions.sessions
          .map(_linkedDeviceFromTd)
          .toList(growable: false),
      websites: websites.websites
          .map(_connectedWebsiteFromTd)
          .toList(growable: false),
      inactiveSessionTtlDays: sessions.inactiveSessionTtlDays,
    );
  }

  @override
  Future<void> terminateDevice(int sessionId) async {
    final response = await _bridge.request({
      '@type': 'terminateSession',
      'session_id': sessionId,
    });
    _throwIfError(response);
  }

  @override
  Future<void> terminateAllOtherDevices() async {
    final response = await _bridge.request({
      '@type': 'terminateAllOtherSessions',
    });
    _throwIfError(response);
  }

  @override
  Future<void> toggleAcceptCalls({
    required int sessionId,
    required bool canAcceptCalls,
  }) async {
    final response = await _bridge.request({
      '@type': 'toggleSessionCanAcceptCalls',
      'session_id': sessionId,
      'can_accept_calls': canAcceptCalls,
    });
    _throwIfError(response);
  }

  @override
  Future<void> toggleAcceptSecretChats({
    required int sessionId,
    required bool canAcceptSecretChats,
  }) async {
    final response = await _bridge.request({
      '@type': 'toggleSessionCanAcceptSecretChats',
      'session_id': sessionId,
      'can_accept_secret_chats': canAcceptSecretChats,
    });
    _throwIfError(response);
  }

  @override
  Future<void> setInactiveSessionTtlDays(int inactiveSessionTtlDays) async {
    final response = await _bridge.request({
      '@type': 'setInactiveSessionTtl',
      'inactive_session_ttl_days': inactiveSessionTtlDays,
    });
    _throwIfError(response);
  }

  @override
  Future<void> disconnectWebsite(int websiteId) async {
    final response = await _bridge.request({
      '@type': 'disconnectWebsite',
      'website_id': websiteId,
    });
    _throwIfError(response);
  }

  LinkedDevice _linkedDeviceFromTd(td.Session session) {
    return LinkedDevice(
      sessionId: session.id,
      applicationName: session.applicationName,
      applicationVersion: session.applicationVersion,
      deviceModel: session.deviceModel,
      platform: session.platform,
      systemVersion: session.systemVersion,
      location: session.location,
      ipAddress: session.ipAddress,
      isCurrent: session.isCurrent,
      isOfficialApplication: session.isOfficialApplication,
      canAcceptCalls: session.canAcceptCalls,
      canAcceptSecretChats: session.canAcceptSecretChats,
      lastActiveDate: session.lastActiveDate,
      loginDate: session.logInDate,
    );
  }

  ConnectedWebsite _connectedWebsiteFromTd(td.ConnectedWebsite website) {
    return ConnectedWebsite(
      websiteId: website.id,
      domainName: website.domainName,
      botUserId: website.botUserId,
      browser: website.browser,
      platform: website.platform,
      loginDate: website.logInDate,
      lastActiveDate: website.lastActiveDate,
      ipAddress: website.ipAddress,
      location: website.location,
    );
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}
