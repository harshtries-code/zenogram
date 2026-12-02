import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_runtime_manager.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/accounts/data/account_session_store.dart';
import 'package:zenogram/features/accounts/domain/account_session.dart';

class AccountSessionController extends ChangeNotifier {
  AccountSessionController({
    TelegramClient? telegramClient,
    AccountSessionStore? store,
    TelegramRuntimeManager? runtimeManager,
  }) : _telegramClient = telegramClient,
       _store = store,
       _runtimeManager = runtimeManager;

  factory AccountSessionController.instance() {
    return _instance ??= AccountSessionController(
      runtimeManager: TelegramServiceLocator.instance.runtime,
    );
  }

  static AccountSessionController? _instance;

  final TelegramClient? _telegramClient;
  final AccountSessionStore? _store;
  final TelegramRuntimeManager? _runtimeManager;

  StreamSubscription<List<TelegramSessionSummary>>? _sessionsSubscription;
  List<AccountSession> _sessions = const [];
  int? _selectedAccountId;
  bool _initialized = false;
  String? _lastError;

  List<AccountSession> get sessions => _sessions;
  int? get selectedAccountId => _selectedAccountId;
  bool get initialized => _initialized;
  String? get lastError => _lastError;
  bool get canAddAccount => _runtimeManager != null;
  bool get hasPendingAccount =>
      _runtimeManager?.activeSlot?.isAuthorized == false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    if (_runtimeManager != null) {
      _refreshFromRuntime();
      _runtimeManager.addListener(_handleRuntimeChanged);
      _initialized = true;
      notifyListeners();
      return;
    }

    final telegramClient = _telegramClient;
    final store = _store;
    if (telegramClient == null || store == null) {
      throw StateError(
        'Legacy account session controller dependencies missing.',
      );
    }

    final persisted = await store.load();
    _selectedAccountId = persisted.selectedAccountId;
    _sessions = telegramClient.currentSessions
        .map(
          (summary) => AccountSession(
            accountId: summary.accountId,
            displayName: summary.displayName,
            isPremium: summary.isPremium,
            isSelected: false,
          ),
        )
        .toList(growable: false);
    if (_sessions.isEmpty) {
      _sessions = persisted.cachedSessions;
    }
    _sessions = _applySelection(
      _sessions,
      selectedAccountId: _selectedAccountId,
    );

    _sessionsSubscription = telegramClient.sessionsStream().listen(
      _handleSessionUpdate,
      onError: (Object error) {
        _lastError = error.toString();
        notifyListeners();
      },
    );

    _initialized = true;
    notifyListeners();
  }

  Future<void> selectAccount(int accountId) async {
    if (_runtimeManager != null) {
      try {
        await _runtimeManager.switchToAccount(accountId);
        _refreshFromRuntime();
      } catch (error) {
        _lastError = error.toString();
        notifyListeners();
      }
      return;
    }

    _selectedAccountId = accountId;
    _sessions = _applySelection(_sessions, selectedAccountId: accountId);
    notifyListeners();
    await _persistLegacy();
  }

  Future<void> beginAddAccount() async {
    final runtimeManager = _runtimeManager;
    if (runtimeManager == null) {
      return;
    }
    try {
      await runtimeManager.startAddAccount();
      _refreshFromRuntime();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<void> cancelPendingAccount() async {
    final runtimeManager = _runtimeManager;
    if (runtimeManager == null) {
      return;
    }
    try {
      await runtimeManager.cancelPendingAccount();
      _refreshFromRuntime();
    } catch (error) {
      _lastError = error.toString();
      notifyListeners();
    }
  }

  Future<void> logoutAccount(int accountId) async {
    if (_runtimeManager != null) {
      try {
        await _runtimeManager.logoutAccount(accountId);
        _refreshFromRuntime();
      } catch (error) {
        _lastError = error.toString();
        notifyListeners();
      }
      return;
    }

    await _telegramClient!.logout(accountId: accountId);
  }

  @override
  void dispose() {
    _runtimeManager?.removeListener(_handleRuntimeChanged);
    _sessionsSubscription?.cancel();
    super.dispose();
  }

  void _refreshFromRuntime() {
    final runtimeManager = _runtimeManager;
    if (runtimeManager == null) {
      return;
    }

    _lastError = null;
    _selectedAccountId = runtimeManager.activeAccountId;
    _sessions = _applySelection(
      runtimeManager.slots
          .where((slot) => slot.accountId != null)
          .map(
            (slot) => AccountSession(
              accountId: slot.accountId!,
              displayName: slot.displayName ?? 'Account ${slot.accountId}',
              isPremium: slot.isPremium,
              isSelected: false,
            ),
          )
          .toList(growable: false),
      selectedAccountId: _selectedAccountId,
    );
    notifyListeners();
  }

  void _handleRuntimeChanged() {
    _refreshFromRuntime();
  }

  void _handleSessionUpdate(List<TelegramSessionSummary> summaries) {
    _lastError = null;
    final nextSessions = summaries
        .map(
          (summary) => AccountSession(
            accountId: summary.accountId,
            displayName: summary.displayName,
            isPremium: summary.isPremium,
            isSelected: false,
          ),
        )
        .toList(growable: false);

    final fallbackSelected = nextSessions.isEmpty
        ? null
        : nextSessions.first.accountId;
    _selectedAccountId =
        nextSessions.any((session) => session.accountId == _selectedAccountId)
        ? _selectedAccountId
        : fallbackSelected;

    _sessions = _applySelection(
      nextSessions,
      selectedAccountId: _selectedAccountId,
    );
    notifyListeners();
    // Best effort: SharedPreferences failures must not crash the
    // session listener.
    unawaited(_persistLegacy().then((_) {}, onError: (_) {}));
  }

  List<AccountSession> _applySelection(
    List<AccountSession> sessions, {
    required int? selectedAccountId,
  }) {
    return sessions
        .map(
          (session) => session.copyWith(
            isSelected: session.accountId == selectedAccountId,
          ),
        )
        .toList(growable: false);
  }

  Future<void> _persistLegacy() async {
    final store = _store;
    if (store == null) {
      return;
    }

    await store.save(
      selectedAccountId: _selectedAccountId,
      sessions: _sessions,
    );
  }
}
