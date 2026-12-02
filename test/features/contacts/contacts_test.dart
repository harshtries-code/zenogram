import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/contacts/application/contacts_controller.dart';
import 'package:zenogram/features/contacts/data/contacts_repository.dart';
import 'package:zenogram/features/contacts/domain/contact_entry.dart';

void main() {
  group('parseContactEntry', () {
    test('parses users and detects bots', () {
      final user = parseContactEntry({
        'id': 7,
        'first_name': 'Ada',
        'last_name': 'Lovelace',
        'phone_number': '+15550100',
        'type': {'@type': 'userTypeRegular'},
      });
      expect(user?.userId, 7);
      expect(user?.phone, '+15550100');
      expect(user?.isBot, isFalse);

      final bot = parseContactEntry({
        'id': 8,
        'first_name': 'Bot',
        'type': {'@type': 'userTypeBot'},
      });
      expect(bot?.isBot, isTrue);
    });

    test('rejects errors and missing ids', () {
      expect(parseContactEntry(null), isNull);
      expect(parseContactEntry({'@type': 'error'}), isNull);
      expect(parseContactEntry({'first_name': 'x'}), isNull);
    });
  });

  group('ContactsController', () {
    test('searches by name and phone', () async {
      final repository = _FakeContactsRepository();
      final controller = ContactsController(repository: repository);
      await controller.refresh();
      expect(controller.visibleEntries.length, 2);

      controller.setQuery('ada');
      expect(controller.visibleEntries.map((entry) => entry.userId), [7]);

      controller.setQuery('999');
      expect(controller.visibleEntries.map((entry) => entry.userId), [8]);

      controller.setQuery('');
      expect(controller.visibleEntries.length, 2);

      controller.dispose();
    });

    test('delete removes the entry', () async {
      final repository = _FakeContactsRepository();
      final controller = ContactsController(repository: repository);
      await controller.refresh();

      final deleted = await controller.deleteContact(
        controller.visibleEntries.first,
      );
      expect(deleted, isTrue);
      expect(repository.deletedIds, [7]);
      expect(controller.visibleEntries.map((entry) => entry.userId), [8]);

      controller.dispose();
    });
  });
}

class _FakeContactsRepository implements ContactsRepository {
  final deletedIds = <int>[];

  @override
  Future<List<ContactEntry>> loadContacts() async {
    return const [
      ContactEntry(
        userId: 7,
        displayName: 'Ada Lovelace',
        phone: '+15550100',
        isBot: false,
      ),
      ContactEntry(
        userId: 8,
        displayName: 'Helper Bot',
        phone: '+15550999',
        isBot: true,
      ),
    ];
  }

  @override
  Future<void> deleteContact(int userId) async {
    deletedIds.add(userId);
  }

  @override
  Future<ChatSummary?> openDirectChat(int userId) async {
    return const ChatSummary(
      chatId: 1,
      title: 'Ada',
      preview: '',
      timestampLabel: '',
      unreadCount: 0,
      avatarLabel: 'A',
      avatarColor: Color(0xFF2AABEE),
      type: TelegramConversationType.privateChat,
      isMuted: false,
      isPinned: false,
      isArchived: false,
      folderIds: [],
      peerUserId: 7,
    );
  }
}
