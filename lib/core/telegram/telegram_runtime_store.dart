import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenogram/core/telegram/telegram_account_slot.dart';

@immutable
class PersistedTelegramRuntime {
  const PersistedTelegramRuntime({
    required this.activeSlotId,
    required this.slots,
  });

  final String? activeSlotId;
  final List<TelegramAccountSlot> slots;
}

abstract class TelegramRuntimeStore {
  Future<PersistedTelegramRuntime> load();
  Future<void> save({
    required String? activeSlotId,
    required List<TelegramAccountSlot> slots,
  });
}

class SharedPreferencesTelegramRuntimeStore implements TelegramRuntimeStore {
  static const _activeSlotIdKey = 'telegram.runtime.active_slot_id';
  static const _slotsKey = 'telegram.runtime.slots';

  @override
  Future<PersistedTelegramRuntime> load() async {
    final prefs = await SharedPreferences.getInstance();
    final activeSlotId = prefs.getString(_activeSlotIdKey);
    final rawSlots = prefs.getString(_slotsKey);

    return PersistedTelegramRuntime(
      activeSlotId: activeSlotId,
      slots: _decodeSlots(rawSlots),
    );
  }

  @override
  Future<void> save({
    required String? activeSlotId,
    required List<TelegramAccountSlot> slots,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (activeSlotId == null) {
      await prefs.remove(_activeSlotIdKey);
    } else {
      await prefs.setString(_activeSlotIdKey, activeSlotId);
    }
    await prefs.setString(_slotsKey, _encodeSlots(slots));
  }

  String _encodeSlots(List<TelegramAccountSlot> slots) {
    return jsonEncode(
      slots
          .map(
            (slot) => <String, Object?>{
              'slotId': slot.slotId,
              'databaseDirectoryName': slot.databaseDirectoryName,
              'accountId': slot.accountId,
              'displayName': slot.displayName,
              'isPremium': slot.isPremium,
            },
          )
          .toList(growable: false),
    );
  }

  List<TelegramAccountSlot> _decodeSlots(String? rawSlots) {
    if (rawSlots == null || rawSlots.isEmpty) {
      return const [];
    }

    final decoded = jsonDecode(rawSlots);
    if (decoded is! List) {
      return const [];
    }

    return decoded
        .whereType<Map>()
        .map(
          (entry) => TelegramAccountSlot(
            slotId: entry['slotId'] as String,
            databaseDirectoryName: entry['databaseDirectoryName'] as String,
            accountId: entry['accountId'] as int?,
            displayName: entry['displayName'] as String?,
            isPremium: entry['isPremium'] as bool? ?? false,
          ),
        )
        .toList(growable: false);
  }
}
