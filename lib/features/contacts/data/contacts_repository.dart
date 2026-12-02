import 'dart:ui' show Color;

import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/contacts/domain/contact_entry.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';

abstract class ContactsRepository {
  Future<List<ContactEntry>> loadContacts();
  Future<void> deleteContact(int userId);

  /// Creates (or opens) the private chat with [userId].
  Future<ChatSummary?> openDirectChat(int userId);
}

class TelegramContactsRepository implements ContactsRepository {
  TelegramContactsRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static ContactsRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedContactsRepository.instance();
    }
    return _instance ??= TelegramContactsRepository._(bridge: bridge);
  }

  static TelegramContactsRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<List<ContactEntry>> loadContacts() async {
    final response = await _bridge.request({'@type': 'getContacts'});
    _throwIfError(response);
    final ids = (response['user_ids'] as List?)?.whereType<int>().toList();
    if (ids == null || ids.isEmpty) {
      return const [];
    }
    final users = await Future.wait([
      for (final id in ids)
        _bridge.request({'@type': 'getUser', 'user_id': id}),
    ]);
    final entries = [
      for (final user in users) parseContactEntry(user),
    ].whereType<ContactEntry>().toList(growable: false);
    entries.sort(
      (left, right) => left.displayName.toLowerCase().compareTo(
        right.displayName.toLowerCase(),
      ),
    );
    return entries;
  }

  @override
  Future<void> deleteContact(int userId) async {
    final response = await _bridge.request({
      '@type': 'removeContacts',
      'user_ids': [userId],
    });
    _throwIfError(response);
  }

  @override
  Future<ChatSummary?> openDirectChat(int userId) async {
    final created = await _bridge.request({
      '@type': 'createPrivateChat',
      'user_id': userId,
      'force': false,
    });
    if (created['@type'] == 'error') {
      return null;
    }
    final chatId = created['id'] as int?;
    if (chatId == null) {
      return null;
    }
    final results = await Future.wait([
      _bridge.request({'@type': 'getChat', 'chat_id': chatId}),
      _bridge.request({'@type': 'getUser', 'user_id': userId}),
    ]);
    final chat = results[0];
    if (chat['@type'] == 'error') {
      return null;
    }
    final user = results[1];
    final title =
        (chat['title'] as String?)?.trim() ?? displayNameForUser(user);
    final isBot =
        (user['type'] as Map<String, dynamic>?)?['@type'] == 'userTypeBot';
    final type = isBot
        ? TelegramConversationType.bot
        : TelegramConversationType.privateChat;
    return ChatSummary(
      chatId: chatId,
      title: title.isEmpty ? 'Telegram user' : title,
      preview: '',
      timestampLabel: '',
      unreadCount: 0,
      avatarLabel: _avatarLabel(title),
      avatarColor: _colorForChat(chatId, type),
      type: type,
      isMuted: false,
      isPinned: false,
      isArchived: false,
      folderIds: const [],
      peerUserId: userId,
    );
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }

  String _avatarLabel(String title) {
    final words = title
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) {
      return '?';
    }
    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }
    return '${words.first[0]}${words[1][0]}'.toUpperCase();
  }

  Color _colorForChat(int chatId, TelegramConversationType type) {
    const palette = [
      Color(0xFF2AABEE),
      Color(0xFF7B5CF0),
      Color(0xFF34C759),
      Color(0xFFFF9500),
      Color(0xFFFF3B30),
      Color(0xFF5C7CFA),
    ];
    return palette[(chatId.abs() + type.index) % palette.length];
  }
}

class UnsupportedContactsRepository implements ContactsRepository {
  UnsupportedContactsRepository._();

  static UnsupportedContactsRepository? _instance;

  static UnsupportedContactsRepository instance() {
    return _instance ??= UnsupportedContactsRepository._();
  }

  @override
  Future<List<ContactEntry>> loadContacts() async {
    throw UnsupportedError('Contacts are not available here.');
  }

  @override
  Future<void> deleteContact(int userId) async {
    throw UnsupportedError('Contacts are not available here.');
  }

  @override
  Future<ChatSummary?> openDirectChat(int userId) async {
    throw UnsupportedError('Contacts are not available here.');
  }
}
