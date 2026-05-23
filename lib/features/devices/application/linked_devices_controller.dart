import 'package:flutter/material.dart';
import 'package:zenogram/features/devices/data/linked_devices_repository.dart';
import 'package:zenogram/features/devices/domain/connected_website.dart';
import 'package:zenogram/features/devices/domain/linked_device.dart';

class LinkedDevicesController extends ChangeNotifier {
  LinkedDevicesController({
    required LinkedDevicesRepository repository,
  }) : _repository = repository;

  factory LinkedDevicesController.instance() {
    return _instance ??= LinkedDevicesController(
      repository: TelegramLinkedDevicesRepository.instance(),
    );
  }

  static LinkedDevicesController? _instance;

  final LinkedDevicesRepository _repository;

  List<LinkedDevice> _devices = const [];
  List<ConnectedWebsite> _websites = const [];
  int _inactiveSessionTtlDays = 180;
  bool _loading = false;
  bool _busy = false;
  String? _error;

  List<LinkedDevice> get devices => _devices;
  List<ConnectedWebsite> get websites => _websites;
  int get inactiveSessionTtlDays => _inactiveSessionTtlDays;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final snapshot = await _repository.loadSnapshot();
      _devices = snapshot.devices;
      _websites = snapshot.websites;
      _inactiveSessionTtlDays = snapshot.inactiveSessionTtlDays;
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> terminateDevice(int sessionId) async {
    await _run(() => _repository.terminateDevice(sessionId));
  }

  Future<void> terminateAllOtherDevices() async {
    await _run(_repository.terminateAllOtherDevices);
  }

  Future<void> toggleAcceptCalls({
    required LinkedDevice device,
    required bool canAcceptCalls,
  }) async {
    await _run(
      () => _repository.toggleAcceptCalls(
        sessionId: device.sessionId,
        canAcceptCalls: canAcceptCalls,
      ),
      optimisticUpdate: () {
        _devices = _devices
            .map(
              (entry) => entry.sessionId == device.sessionId
                  ? entry.copyWith(canAcceptCalls: canAcceptCalls)
                  : entry,
            )
            .toList(growable: false);
      },
    );
  }

  Future<void> toggleAcceptSecretChats({
    required LinkedDevice device,
    required bool canAcceptSecretChats,
  }) async {
    await _run(
      () => _repository.toggleAcceptSecretChats(
        sessionId: device.sessionId,
        canAcceptSecretChats: canAcceptSecretChats,
      ),
      optimisticUpdate: () {
        _devices = _devices
            .map(
              (entry) => entry.sessionId == device.sessionId
                  ? entry.copyWith(
                      canAcceptSecretChats: canAcceptSecretChats,
                    )
                  : entry,
            )
            .toList(growable: false);
      },
    );
  }

  Future<void> updateInactiveSessionTtlDays(int days) async {
    await _run(
      () => _repository.setInactiveSessionTtlDays(days),
      optimisticUpdate: () {
        _inactiveSessionTtlDays = days;
      },
    );
  }

  Future<void> disconnectWebsite(int websiteId) async {
    await _run(
      () => _repository.disconnectWebsite(websiteId),
      optimisticUpdate: () {
        _websites = _websites
            .where((website) => website.websiteId != websiteId)
            .toList(growable: false);
      },
    );
  }

  Future<void> _run(
    Future<void> Function() action, {
    VoidCallback? optimisticUpdate,
  }) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _error = null;
    final previousDevices = _devices;
    final previousWebsites = _websites;
    final previousTtl = _inactiveSessionTtlDays;
    optimisticUpdate?.call();
    notifyListeners();
    try {
      await action();
      final snapshot = await _repository.loadSnapshot();
      _devices = snapshot.devices;
      _websites = snapshot.websites;
      _inactiveSessionTtlDays = snapshot.inactiveSessionTtlDays;
    } catch (error) {
      _devices = previousDevices;
      _websites = previousWebsites;
      _inactiveSessionTtlDays = previousTtl;
      _error = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
