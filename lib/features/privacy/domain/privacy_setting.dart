/// The privacy settings Zenogram can view and edit.
enum PrivacySettingKey {
  status(label: 'Last seen & online', tdType: 'userPrivacySettingShowStatus'),
  profilePhoto(
    label: 'Profile photo',
    tdType: 'userPrivacySettingShowProfilePhoto',
  ),
  bio(label: 'Bio', tdType: 'userPrivacySettingShowBio'),
  forwardedLinks(
    label: 'Forwarded messages',
    tdType: 'userPrivacySettingShowLinkInForwardedMessages',
  ),
  calls(label: 'Voice calls', tdType: 'userPrivacySettingAllowCalls'),
  chatInvites(
    label: 'Group invites',
    tdType: 'userPrivacySettingAllowChatInvites',
  );

  const PrivacySettingKey({required this.label, required this.tdType});

  final String label;
  final String tdType;

  Map<String, dynamic> toJson() => {'@type': tdType};
}

/// Who a privacy setting applies to.
enum PrivacyVisibility {
  everybody(label: 'Everybody'),
  contacts(label: 'My contacts'),
  nobody(label: 'Nobody'),
  custom(label: 'Custom');

  const PrivacyVisibility({required this.label});

  final String label;

  /// TDLib rules that produce this visibility. Custom combinations can
  /// only be replaced, never written back.
  List<Map<String, dynamic>> toRulesJson() => switch (this) {
    PrivacyVisibility.everybody => [
      {'@type': 'userPrivacySettingRuleAllowAll'},
    ],
    PrivacyVisibility.contacts => [
      {'@type': 'userPrivacySettingRuleAllowContacts'},
    ],
    PrivacyVisibility.nobody => [
      {'@type': 'userPrivacySettingRuleRestrictAll'},
    ],
    PrivacyVisibility.custom => throw StateError(
      'Custom rule combinations cannot be written back.',
    ),
  };
}

/// One privacy setting with its resolved visibility.
class PrivacySettingState {
  const PrivacySettingState({required this.key, required this.visibility});

  final PrivacySettingKey key;
  final PrivacyVisibility visibility;
}

/// Resolves a `userPrivacySettingRules` response to a visibility.
///
/// Exact single-rule answers map to Everybody, Contacts, or Nobody;
/// anything with user/chat exceptions or premium splits is Custom.
PrivacyVisibility parseVisibility(Map<String, dynamic>? response) {
  final rules = response?['rules'];
  if (rules is! List || rules.length != 1) {
    return PrivacyVisibility.custom;
  }
  final rule = rules.single;
  if (rule is! Map<String, dynamic>) {
    return PrivacyVisibility.custom;
  }
  return switch (rule['@type'] as String?) {
    'userPrivacySettingRuleAllowAll' => PrivacyVisibility.everybody,
    'userPrivacySettingRuleAllowContacts' => PrivacyVisibility.contacts,
    'userPrivacySettingRuleRestrictAll' => PrivacyVisibility.nobody,
    _ => PrivacyVisibility.custom,
  };
}
