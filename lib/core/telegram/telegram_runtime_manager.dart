import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zenogram/core/telegram/active_tdlib_bridge.dart';
import 'package:zenogram/core/telegram/active_telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_account_slot.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_runtime_factory.dart';
import 'package:zenogram/core/telegram/telegram_runtime_store.dart';

class TelegramRuntimeManager extends ChangeNotifier {
  TelegramRuntimeManager({
    required TelegramAppConfig appConfig,
    required TelegramRuntimeStore store,
    required TelegramRuntimeFactory runtimeFactory,
  }) : _appConfig = appConfig,
       _store = store,
       _runtimeFactory = runtimeFactory;

  final TelegramAppConfig _appConfig;
  final TelegramRuntimeStore _store;
  final TelegramRuntimeFactory _runtimeFactory;

  final ActiveTelegramClient client = ActiveTelegramClient();
  final ActiveTdlibBridge bridge = ActiveTdlibBridge();

  List<TelegramAccountSlot> _slots = const [];
  String? _activeSlotId;
  bool _initialized = false;

  TelegramClient? _concreteClient;
  TelegramPlatformRuntime? _concreteRuntime;
  StreamSubscription<TelegramAuthState>? _authSubscription;
  StreamSubscription<List<TelegramSessionSummary>>? _sessionsSubscription;

  List<TelegramAccountSlot> get slots => _slots;
  String? get activeSlotId => _activeSlotId;
  bool get initialized => _initialized;

  TelegramAccountSlot? get activeSlot {
    final activeSlotId = _activeSlotId;
    if (activeSlotId == null) {
      return null;
    }
    for (final slot in _slots) {
      if (slot.slotId == activeSlotId) {
        return slot;
      }
    }
    return null;
  }

  int? get activeAccountId => activeSlot?.accountId;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    final persisted = await _store.load();
    _slots = persisted.slots;
    _activeSlotId = persisted.activeSlotId;

    final slot = _resolveInitialSlot();
    await _activateSlot(slot, persist: true);
    _initialized = true;
    notifyListeners();
  }

  Future<void> startAddAccount() async {
    final activeSlot = this.activeSlot;
    if (activeSlot != null && !activeSlot.isAuthorized) {
      return;
    }

    final slot = _createProvisionalSlot();
    _slots = [..._slots.where((entry) => entry.slotId != slot.slotId), slot];
    await _activateSlot(slot, persist: true);
  }

  Future<void> cancelPendingAccount() async {
    final slot = activeSlot;
    if (slot == null || slot.isAuthorized) {
      return;
    }

    _slots = _slots
        .where((entry) => entry.slotId != slot.slotId)
        .toList(growable: false);
    final fallback = _slots.firstWhere(
      (entry) => entry.isAuthorized,
      orElse: _createBootstrapSlot,
    );
    if (!_slots.any((entry) => entry.slotId == fallback.slotId)) {
      _slots = [..._slots, fallback];
    }
    await _activateSlot(fallback, persist: true);
  }

  Future<void> switchToAccount(int accountId) async {
    final slot = _slots.cast<TelegramAccountSlot?>().firstWhere(
      (entry) => entry?.accountId == accountId,
      orElse: () => null,
    );
    if (slot == null) {
      throw StateError(
        'Account $accountId is not registered in runtime slots.',
      );
    }
    await _activateSlot(slot, persist: true);
  }

  Future<void> logoutAccount(int accountId) async {
    final previousActiveSlotId = _activeSlotId;
    final target = _slots.cast<TelegramAccountSlot?>().firstWhere(
      (entry) => entry?.accountId == accountId,
      orElse: () => null,
    );
    if (target == null) {
      return;
    }

    if (_activeSlotId != target.slotId) {
      await _activateSlot(target, persist: true);
    }

    await client.logout(accountId: accountId);
    _slots = _slots
        .where((slot) => slot.slotId != target.slotId)
        .toList(growable: false);

    TelegramAccountSlot nextSlot;
    if (_slots.isEmpty) {
      nextSlot = _createBootstrapSlot();
      _slots = [nextSlot];
    } else {
      nextSlot = _slots.firstWhere(
        (slot) =>
            slot.slotId == previousActiveSlotId && slot.accountId != accountId,
        orElse: () => _slots.first,
      );
    }

    await _activateSlot(nextSlot, persist: true);
  }

  Future<void> _activateSlot(
    TelegramAccountSlot slot, {
    required bool persist,
  }) async {
    await _authSubscription?.cancel();
    await _sessionsSubscription?.cancel();
    _authSubscription = null;
    _sessionsSubscription = null;

    final previousClient = _concreteClient;
    final previousRuntime = _concreteRuntime;

    final nextRuntime = await _runtimeFactory.create(
      slot: slot,
      appConfig: _appConfig,
    );
    final nextClient = nextRuntime.client;
    final nextBridge = nextRuntime.bridge;

    _concreteRuntime = nextRuntime;
    _concreteClient = nextClient;
    _activeSlotId = slot.slotId;

    client.bind(nextClient);
    bridge.bind(nextBridge);

    _authSubscription = nextClient.authStateStream().listen((state) {
      if (state == TelegramAuthState.loggedOut) {
        final activeSlot = this.activeSlot;
        if (activeSlot != null &&
            activeSlot.accountId == null &&
            _slots.length > 1) {
          // Best effort: persistence failures here must not crash the
          // auth-state listener.
          unawaited(cancelPendingAccount().then((_) {}, onError: (_) {}));
        }
      }
    });
    _sessionsSubscription = nextClient.sessionsStream().listen(
      _handleSessionSummaries,
    );

    if (nextClient.currentSessions.isNotEmpty) {
      _handleSessionSummaries(nextClient.currentSessions);
    }

    if (persist) {
      await _persist();
    }

    if (!identical(previousClient, nextClient)) {
      await previousRuntime?.dispose();
    }

    notifyListeners();
  }

  void _handleSessionSummaries(List<TelegramSessionSummary> summaries) {
    if (summaries.isEmpty) {
      return;
    }

    final activeSlotId = _activeSlotId;
    if (activeSlotId == null) {
      return;
    }

    final summary = summaries.first;
    final nextSlots = <TelegramAccountSlot>[];
    var changed = false;

    for (final slot in _slots) {
      if (slot.slotId == activeSlotId) {
        if (slot.accountId != summary.accountId ||
            slot.displayName != summary.displayName ||
            slot.isPremium != summary.isPremium) {
          nextSlots.add(
            slot.copyWith(
              accountId: summary.accountId,
              displayName: summary.displayName,
              isPremium: summary.isPremium,
            ),
          );
          changed = true;
        } else {
          nextSlots.add(slot);
        }
        continue;
      }

      if (slot.accountId == summary.accountId) {
        changed = true;
        continue;
      }

      nextSlots.add(slot);
    }

    if (!changed) {
      return;
    }

    _slots = nextSlots;
    // Best effort: SharedPreferences failures must not crash the
    // session listener.
    unawaited(_persist().then((_) {}, onError: (_) {}));
    notifyListeners();
  }

  TelegramAccountSlot _resolveInitialSlot() {
    final activeSlot = this.activeSlot;
    if (activeSlot != null) {
      return activeSlot;
    }
    if (_slots.isNotEmpty) {
      final first = _slots.first;
      _activeSlotId = first.slotId;
      return first;
    }

    final bootstrap = _createBootstrapSlot();
    _slots = [bootstrap];
    _activeSlotId = bootstrap.slotId;
    return bootstrap;
  }

  TelegramAccountSlot _createBootstrapSlot() {
    return TelegramAccountSlot(
      slotId: 'bootstrap',
      databaseDirectoryName: 'tdlib_bootstrap',
    );
  }

  TelegramAccountSlot _createProvisionalSlot() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    return TelegramAccountSlot(
      slotId: 'slot_$stamp',
      databaseDirectoryName: 'tdlib_slot_$stamp',
    );
  }

  Future<void> _persist() {
    return _store.save(activeSlotId: _activeSlotId, slots: _slots);
  }
}
