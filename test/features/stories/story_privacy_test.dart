import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';

void main() {
  group('StoryPrivacy', () {
    test('serializes every option to TDLib JSON', () {
      expect(StoryPrivacy.everyone.toJson(), {
        '@type': 'storyPrivacySettingsEveryone',
      });
      expect(StoryPrivacy.contacts.toJson(), {
        '@type': 'storyPrivacySettingsContacts',
      });
      expect(StoryPrivacy.closeFriends.toJson(), {
        '@type': 'storyPrivacySettingsCloseFriends',
      });
    });

    test('labels every option', () {
      expect(StoryPrivacy.values.map((option) => option.label), [
        'Everyone',
        'My contacts',
        'Close friends',
      ]);
    });
  });
}
