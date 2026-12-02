import 'package:zenogram/features/proxy/domain/proxy_entry.dart';

abstract class ProxyRepository {
  Future<List<ProxyEntry>> loadProxies();
  Future<void> addProxy({
    required String server,
    required int port,
    required ProxyKind kind,
    required bool enable,
    String username,
    String password,
    String secret,
  });
  Future<void> enableProxy(int proxyId);
  Future<void> disableProxy();
  Future<void> removeProxy(int proxyId);

  /// Pings a proxy; null when it does not answer in time.
  Future<int?> pingProxy(int proxyId);
}
