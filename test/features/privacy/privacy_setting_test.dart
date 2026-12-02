import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/privacy/domain/privacy_setting.dart';

void main() {
  group('parseVisibility', () {
    test('maps the three simple rules', () {
      expect(
        parseVisibility({
          'rules': [
            {'@type': 'userPrivacySettingRuleAllowAll'},
          ],
        }),
        PrivacyVisibility.everybody,
      );
      expect(
        parseVisibility({
          'rules': [
            {'@type': 'userPrivacySettingRuleAllowContacts'},
          ],
        }),
        PrivacyVisibility.contacts,
      );
      expect(
        parseVisibility({
          'rules': [
            {'@type': 'userPrivacySettingRuleRestrictAll'},
          ],
        }),
        PrivacyVisibility.nobody,
      );
    });

    test('treats exception combinations as custom', () {
      expect(
        parseVisibility({
          'rules': [
            {
              '@type': 'userPrivacySettingRuleAllowUsers',
              'user_ids': [1, 2],
            },
            {'@type': 'userPrivacySettingRuleRestrictAll'},
          ],
        }),
        PrivacyVisibility.custom,
      );
      expect(
        parseVisibility({
          'rules': [
            {'@type': 'userPrivacySettingRuleAllowPremiumUsers'},
          ],
        }),
        PrivacyVisibility.custom,
      );
    });

    test('treats missing and malformed responses as custom', () {
      expect(parseVisibility(null), PrivacyVisibility.custom);
      expect(parseVisibility({}), PrivacyVisibility.custom);
      expect(parseVisibility({'rules': []}), PrivacyVisibility.custom);
      expect(
        parseVisibility({
          'rules': ['not-a-map'],
        }),
        PrivacyVisibility.custom,
      );
    });
  });

  group('PrivacyVisibility', () {
    test('serializes the three writable visibilities', () {
      expect(PrivacyVisibility.everybody.toRulesJson(), [
        {'@type': 'userPrivacySettingRuleAllowAll'},
      ]);
      expect(PrivacyVisibility.contacts.toRulesJson(), [
        {'@type': 'userPrivacySettingRuleAllowContacts'},
      ]);
      expect(PrivacyVisibility.nobody.toRulesJson(), [
        {'@type': 'userPrivacySettingRuleRestrictAll'},
      ]);
    });

    test('refuses to serialize custom', () {
      expect(() => PrivacyVisibility.custom.toRulesJson(), throwsStateError);
    });
  });

  group('PrivacySettingKey', () {
    test('serializes every setting', () {
      for (final key in PrivacySettingKey.values) {
        expect(key.toJson()['@type'], key.tdType);
        expect(key.label, isNotEmpty);
      }
      expect(PrivacySettingKey.values.length, 6);
    });
  });
}
