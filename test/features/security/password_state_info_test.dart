import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/security/domain/password_state_info.dart';

void main() {
  group('parsePasswordState', () {
    test('parses an enabled password state', () {
      final state = parsePasswordState({
        '@type': 'passwordState',
        'has_password': true,
        'password_hint': ' pet name ',
        'has_recovery_email_address': true,
      });

      expect(state, isNotNull);
      expect(state!.hasPassword, isTrue);
      expect(state.hint, 'pet name');
      expect(state.hasRecoveryEmailAddress, isTrue);
    });

    test('parses a disabled password state', () {
      final state = parsePasswordState({
        '@type': 'passwordState',
        'has_password': false,
      });

      expect(state, isNotNull);
      expect(state!.hasPassword, isFalse);
      expect(state.hint, '');
      expect(state.hasRecoveryEmailAddress, isFalse);
    });

    test('parses a pending recovery code', () {
      final state = parsePasswordState({
        '@type': 'passwordState',
        'has_password': true,
        'has_recovery_email_address': false,
        'recovery_email_address_code_info': {
          '@type': 'emailAddressAuthenticationCodeInfo',
          'email_address_pattern': 'a***@gmail.com',
          'length': 6,
        },
      });

      expect(state, isNotNull);
      expect(state!.hasPendingRecoveryCode, isTrue);
      expect(state.pendingRecoveryEmailPattern, 'a***@gmail.com');
      expect(state.pendingRecoveryCodeLength, 6);
    });

    test('reports no pending code without code info', () {
      final state = parsePasswordState({
        '@type': 'passwordState',
        'has_password': true,
        'has_recovery_email_address': true,
      });

      expect(state!.hasPendingRecoveryCode, isFalse);
      expect(state.pendingRecoveryEmailPattern, isNull);
      expect(state.pendingRecoveryCodeLength, 0);
    });

    test('returns null for errors and missing data', () {
      expect(parsePasswordState(null), isNull);
      expect(parsePasswordState({'@type': 'error', 'message': 'X'}), isNull);
    });
  });
}
