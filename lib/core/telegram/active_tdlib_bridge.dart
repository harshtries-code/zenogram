import 'dart:async';

import 'package:zenogram/core/telegram/tdlib_bridge.dart';

class ActiveTdlibBridge extends TdlibBridge {
  ActiveTdlibBridge() : super(databaseDirectoryName: '__active_proxy__');

  final StreamController<Map<String, dynamic>> _updatesController =
      StreamController<Map<String, dynamic>>.broadcast();

  TdlibBridge? _delegate;
  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;

  @override
  Stream<Map<String, dynamic>> get updates => _updatesController.stream;

  bool get hasDelegate => _delegate != null;

  void bind(TdlibBridge? delegate) {
    _updatesSubscription?.cancel();
    _delegate = delegate;
    if (delegate == null) {
      return;
    }
    _updatesSubscription = delegate.updates.listen(
      _updatesController.add,
      onError: _updatesController.addError,
    );
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<Map<String, dynamic>> request(
    Map<String, dynamic> request, {
    Duration timeout = const Duration(seconds: 12),
  }) {
    final delegate = _delegate;
    if (delegate == null) {
      throw StateError('TDLib bridge is not bound to an active account.');
    }
    return delegate.request(request, timeout: timeout);
  }

  @override
  void send(Map<String, dynamic> request) {
    final delegate = _delegate;
    if (delegate == null) {
      throw StateError('TDLib bridge is not bound to an active account.');
    }
    delegate.send(request);
  }

  @override
  void dispose() {
    _updatesSubscription?.cancel();
    _updatesController.close();
  }
}
