import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:handy_tdlib/handy_tdlib.dart';
import 'package:path_provider/path_provider.dart';

class TdlibBridge {
  TdlibBridge({required this.databaseDirectoryName});

  final String databaseDirectoryName;
  final StreamController<Map<String, dynamic>> _updatesController =
      StreamController<Map<String, dynamic>>.broadcast();
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  int? _clientId;
  Timer? _pollTimer;
  int _nextExtra = 0;
  bool _initialized = false;
  late final String databaseDirectoryPath;
  late final String filesDirectoryPath;

  Stream<Map<String, dynamic>> get updates => _updatesController.stream;
  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    await TdPlugin.initialize();

    final appSupportDirectory = await getApplicationSupportDirectory();
    final databaseDirectory = Directory(
      '${appSupportDirectory.path}/$databaseDirectoryName',
    );
    final filesDirectory = Directory(
      '${appSupportDirectory.path}/${databaseDirectoryName}_files',
    );

    databaseDirectory.createSync(recursive: true);
    filesDirectory.createSync(recursive: true);
    databaseDirectoryPath = databaseDirectory.path;
    filesDirectoryPath = filesDirectory.path;

    _clientId = TdPlugin.instance.tdCreateClientId();
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 24),
      (_) => _poll(),
    );
    _initialized = true;
  }

  Future<Map<String, dynamic>> request(
    Map<String, dynamic> request, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final extra = 'zenogram-${_nextExtra++}';
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests[extra] = completer;

    send(<String, dynamic>{
      ...request,
      '@extra': extra,
    });

    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingRequests.remove(extra);
        throw TimeoutException(
          'TDLib request timed out for ${request['@type']}.',
        );
      },
    );
  }

  void send(Map<String, dynamic> request) {
    final clientId = _clientId;
    if (clientId == null) {
      throw StateError('TDLib bridge is not initialized.');
    }

    TdPlugin.instance.tdSend(clientId, jsonEncode(request));
  }

  void dispose() {
    _pollTimer?.cancel();
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('TDLib bridge disposed before request completion.'),
        );
      }
    }
    _pendingRequests.clear();
    _updatesController.close();
  }

  void _poll() {
    final response = TdPlugin.instance.tdReceive(0.0);
    if (response == null || response.isEmpty) {
      return;
    }

    Map<String, dynamic>? payload;
    try {
      final decoded = jsonDecode(response);
      payload = decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      payload = null;
    }

    if (payload == null) {
      return;
    }

    final extra = payload['@extra'];
    if (extra is String) {
      final completer = _pendingRequests.remove(extra);
      if (completer != null && !completer.isCompleted) {
        completer.complete(payload);
      }
    }

    _updatesController.add(payload);
  }
}
