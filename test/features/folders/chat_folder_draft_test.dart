import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/folders/domain/chat_folder_draft.dart';

void main() {
  group('ChatFolderDraft', () {
    test('parses a full folder object', () {
      final draft = ChatFolderDraft.fromJson({
        'title': ' Work ',
        'include_contacts': true,
        'include_non_contacts': false,
        'include_bots': true,
        'include_groups': true,
        'include_channels': false,
        'exclude_muted': true,
        'exclude_read': false,
        'exclude_archived': true,
        'included_chat_ids': [1, 2],
        'excluded_chat_ids': [3],
      });

      expect(draft.title, 'Work');
      expect(draft.includeContacts, isTrue);
      expect(draft.includeBots, isTrue);
      expect(draft.excludeMuted, isTrue);
      expect(draft.includedChatIds, [1, 2]);
      expect(draft.excludedChatIds, [3]);
    });

    test('tolerates missing data', () {
      final draft = ChatFolderDraft.fromJson(null);

      expect(draft.title, '');
      expect(draft.includeGroups, isFalse);
      expect(draft.includedChatIds, isEmpty);
    });

    test('round-trips through json preserving server fields', () {
      final existing = {
        'title': 'Old',
        'icon': {'@type': 'chatFolderIcon', 'name': 'Work'},
        'color_id': 3,
        'is_shareable': true,
        'pinned_chat_ids': [9],
        'include_groups': true,
      };
      final json = ChatFolderDraft.fromJson(
        existing,
      ).copyWith(title: 'New').toJson(existing: existing);

      expect(json['@type'], 'chatFolder');
      expect(json['title'], 'New');
      expect(json['icon'], isNotNull);
      expect(json['color_id'], 3);
      expect(json['is_shareable'], isTrue);
      expect(json['pinned_chat_ids'], [9]);
      expect(json['include_groups'], isTrue);
    });

    test('defaults server fields for new folders', () {
      final json = ChatFolderDraft.blank().copyWith(title: 'X').toJson();

      expect(json['icon'], isNull);
      expect(json['color_id'], 0);
      expect(json['pinned_chat_ids'], isEmpty);
    });
  });

  group('validateFolderTitle', () {
    test('accepts short names and rejects the rest', () {
      expect(validateFolderTitle('Work'), isNull);
      expect(validateFolderTitle('  '), isNotNull);
      expect(validateFolderTitle('A very long folder name'), isNotNull);
    });
  });
}
