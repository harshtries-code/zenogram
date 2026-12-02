import 'package:flutter/foundation.dart';
import 'package:zenogram/features/proxy/data/proxy_repository.dart';
import 'package:zenogram/features/proxy/data/telegram_proxy_repository.dart';
import 'package:zenogram/features/proxy/domain/proxy_entry.dart';

class ProxyController extends ChangeNotifier {
  ProxyController._({required ProxyRepository repository})
    : _repository = repository;

  factory ProxyController.instance() {
    return _instance ??= ProxyController._(
      repository: TelegramProxyRepository.instance(),
    );
  }

  static ProxyController? _instance;

  final ProxyRepository _repository;

  List<ProxyEntry> _proxies = const [];
  bool _loading = false;
  bool _busy = false;
  String? _lastError;
  Map<int, int?> _pings = const {};
  Set<int> _pinging = const {};

  List<ProxyEntry> get proxies => _proxies;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  bool get hasEnabledProxy => _proxies.any((proxy) => proxy.isEnabled);

  /// Last ping per proxy id; a null value means unreachable.
  /// Missing entries were never pinged.
  Map<int, int?> get pings => _pings;
  bool isPinging(int proxyId) => _pinging.contains(proxyId);

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _proxies = await _repository.loadProxies();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
    await pingAll();
  }

  /// Pings every known proxy in parallel. Never throws.
  Future<void> pingAll() async {
    final ids = [for (final proxy in _proxies) proxy.id];
    _pinging = {..._pinging, ...ids};
    notifyListeners();
    try {
      final results = await Future.wait([
        for (final id in ids) _repository.pingProxy(id),
      ]);
      final next = Map<int, int?>.of(_pings);
      for (var index = 0; index < ids.length; index++) {
        next[ids[index]] = results[index];
      }
      _pings = next;
    } finally {
      _pinging = _pinging.difference(ids.toSet());
      notifyListeners();
    }
  }

  Future<void> pingOne(int proxyId) async {
    if (_pinging.contains(proxyId)) {
      return;
    }
    _pinging = {..._pinging, proxyId};
    notifyListeners();
    try {
      final next = Map<int, int?>.of(_pings);
      next[proxyId] = await _repository.pingProxy(proxyId);
      _pings = next;
    } finally {
      _pinging = {..._pinging}..remove(proxyId);
      notifyListeners();
    }
  }

  Future<bool> addProxy({
    required String server,
    required int port,
    required ProxyKind kind,
    required bool enable,
    String username = '',
    String password = '',
    String secret = '',
  }) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.addProxy(
        server: server,
        port: port,
        kind: kind,
        enable: enable,
        username: username,
        password: password,
        secret: secret,
      );
      _proxies = await _repository.loadProxies();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> enableProxy(int proxyId) async {
    await _mutate(() => _repository.enableProxy(proxyId));
  }

  Future<void> disableAll() async {
    await _mutate(() => _repository.disableProxy());
  }

  Future<void> removeProxy(int proxyId) async {
    await _mutate(() => _repository.removeProxy(proxyId));
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await action();
      _proxies = await _repository.loadProxies();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }
}
