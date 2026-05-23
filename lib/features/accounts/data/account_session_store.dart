import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenogram/features/accounts/domain/account_session.dart';

@immutable
class PersistedAccountSessions {
  const PersistedAccountSessions({
    required this.selectedAccountId,
    required this.cachedSessions,
  });

  final int? selectedAccountId;
  final List<AccountSession> cachedSessions;
}

abstract class AccountSessionStore {
  Future<PersistedAccountSessions> load();
  Future<void> save({
    required int? selectedAccountId,
    required List<AccountSession> sessions,
  });
}

class SharedPreferencesAccountSessionStore implements AccountSessionStore {
  static const _selectedAccountIdKey = 'accounts.selected_account_id';
  static const _sessionsCacheKey = 'accounts.cached_sessions';

  @override
  Future<PersistedAccountSessions> load() async {
    final prefs = await SharedPreferences.getInstance();
    final selectedAccountId = prefs.getInt(_selectedAccountIdKey);
    final rawSessions = prefs.getString(_sessionsCacheKey);

    return PersistedAccountSessions(
      selectedAccountId: selectedAccountId,
      cachedSessions: _decodeSessions(rawSessions),
    );
  }

  @override
  Future<void> save({
    required int? selectedAccountId,
    required List<AccountSession> sessions,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (selectedAccountId == null) {
      await prefs.remove(_selectedAccountIdKey);
    } else {
      await prefs.setInt(_selectedAccountIdKey, selectedAccountId);
    }

    await prefs.setString(_sessionsCacheKey, _encodeSessions(sessions));
  }

  String _encodeSessions(List<AccountSession> sessions) {
    final payload = sessions
        .map(
          (session) => <String, Object>{
            'accountId': session.accountId,
            'displayName': session.displayName,
            'isPremium': session.isPremium,
          },
        )
        .toList(growable: false);

    return jsonEncode(payload);
  }

  List<AccountSession> _decodeSessions(String? rawSessions) {
    if (rawSessions == null || rawSessions.isEmpty) {
      return const [];
    }

    final decoded = jsonDecode(rawSessions);
    if (decoded is! List) {
      return const [];
    }

    return decoded
        .whereType<Map>()
        .map(
          (entry) => AccountSession(
            accountId: entry['accountId'] as int,
            displayName: entry['displayName'] as String,
            isPremium: entry['isPremium'] as bool? ?? false,
            isSelected: false,
          ),
        )
        .toList(growable: false);
  }
}
