import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/contacts/domain/new_chat_form.dart';

void main() {
  group('validateNewContact', () {
    test('accepts a valid form', () {
      expect(
        validateNewContact(phoneNumber: '+1 555-123-4567', firstName: 'Ada'),
        isNull,
      );
    });

    test('rejects bad phones and missing names', () {
      expect(
        validateNewContact(phoneNumber: 'abc', firstName: 'Ada'),
        isNotNull,
      );
      expect(
        validateNewContact(phoneNumber: '123', firstName: 'Ada'),
        isNotNull,
      );
      expect(
        validateNewContact(phoneNumber: '+15551234567', firstName: '  '),
        isNotNull,
      );
    });
  });

  group('validateUsername', () {
    test('accepts plain and @-prefixed names', () {
      expect(validateUsername('durov'), isNull);
      expect(validateUsername('@durov'), isNull);
    });

    test('rejects invalid names', () {
      expect(validateUsername(''), isNotNull);
      expect(validateUsername('x'), isNotNull);
      expect(validateUsername('has space'), isNotNull);
    });
  });

  test('normalizeUsername strips @ and whitespace', () {
    expect(normalizeUsername('  @durov '), 'durov');
  });
}
