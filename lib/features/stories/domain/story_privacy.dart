/// Who can see a posted story.
enum StoryPrivacy {
  everyone(label: 'Everyone'),
  contacts(label: 'My contacts'),
  closeFriends(label: 'Close friends');

  const StoryPrivacy({required this.label});

  final String label;

  Map<String, dynamic> toJson() => switch (this) {
    StoryPrivacy.everyone => {'@type': 'storyPrivacySettingsEveryone'},
    StoryPrivacy.contacts => {'@type': 'storyPrivacySettingsContacts'},
    StoryPrivacy.closeFriends => {'@type': 'storyPrivacySettingsCloseFriends'},
  };
}
