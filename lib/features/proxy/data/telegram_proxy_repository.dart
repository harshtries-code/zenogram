import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/proxy/data/proxy_repository.dart';
import 'package:zenogram/features/proxy/domain/proxy_entry.dart';

class TelegramProxyRepository implements ProxyRepository {
  TelegramProxyRepository._({required TdlibBridge bridge}) : _bridge = bridge;

  static ProxyRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedProxyRepository.instance();
    }
    return _instance ??= TelegramProxyRepository._(bridge: bridge);
  }

  static TelegramProxyRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<List<ProxyEntry>> loadProxies() async {
    final response = await _bridge.request({'@type': 'getProxies'});
    _throwIfError(response);
    return parseProxies(response);
  }

  @override
  Future<void> addProxy({
    required String server,
    required int port,
    required ProxyKind kind,
    required bool enable,
    String username = '',
    String password = '',
    String secret = '',
  }) async {
    final host = server.trim();
    if (host.isEmpty) {
      throw StateError('Enter a proxy server address.');
    }
    if (port < 1 || port > 65535) {
      throw StateError('Enter a port between 1 and 65535.');
    }
    if (kind == ProxyKind.mtproto && secret.trim().isEmpty) {
      throw StateError('Enter the MTProto secret.');
    }

    final response = await _bridge.request({
      '@type': 'addProxy',
      'server': host,
      'port': port,
      'enable': enable,
      'type': switch (kind) {
        ProxyKind.socks5 => {
          '@type': 'proxyTypeSocks5',
          'username': username.trim(),
          'password': password,
        },
        ProxyKind.http => {
          '@type': 'proxyTypeHttp',
          'username': username.trim(),
          'password': password,
          'http_only': true,
        },
        ProxyKind.mtproto => {
          '@type': 'proxyTypeMtproto',
          'secret': secret.trim(),
        },
      },
    });
    _throwIfError(response);
  }

  @override
  Future<void> enableProxy(int proxyId) async {
    final response = await _bridge.request({
      '@type': 'enableProxy',
      'proxy_id': proxyId,
    });
    _throwIfError(response);
  }

  @override
  Future<void> disableProxy() async {
    final response = await _bridge.request({'@type': 'disableProxy'});
    _throwIfError(response);
  }

  @override
  Future<void> removeProxy(int proxyId) async {
    final response = await _bridge.request({
      '@type': 'removeProxy',
      'proxy_id': proxyId,
    });
    _throwIfError(response);
  }

  @override
  Future<int?> pingProxy(int proxyId) async {
    try {
      final response = await _bridge.request({
        '@type': 'pingProxy',
        'proxy_id': proxyId,
      }, timeout: const Duration(seconds: 15));
      return parsePingMs(response);
    } on Object {
      return null;
    }
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedProxyRepository implements ProxyRepository {
  UnsupportedProxyRepository._();

  static UnsupportedProxyRepository? _instance;

  static UnsupportedProxyRepository instance() {
    return _instance ??= UnsupportedProxyRepository._();
  }

  @override
  Future<List<ProxyEntry>> loadProxies() async {
    throw UnsupportedError('Proxy settings are not available here.');
  }

  @override
  Future<void> addProxy({
    required String server,
    required int port,
    required ProxyKind kind,
    required bool enable,
    String username = '',
    String password = '',
    String secret = '',
  }) async {
    throw UnsupportedError('Proxy settings are not available here.');
  }

  @override
  Future<void> enableProxy(int proxyId) async {
    throw UnsupportedError('Proxy settings are not available here.');
  }

  @override
  Future<void> disableProxy() async {
    throw UnsupportedError('Proxy settings are not available here.');
  }

  @override
  Future<void> removeProxy(int proxyId) async {
    throw UnsupportedError('Proxy settings are not available here.');
  }

  @override
  Future<int?> pingProxy(int proxyId) async {
    throw UnsupportedError('Proxy settings are not available here.');
  }
}
