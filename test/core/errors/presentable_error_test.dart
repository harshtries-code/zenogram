import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/errors/presentable_error.dart';

void main() {
  group('presentableError', () {
    test('strips Dart exception wrappers', () {
      expect(presentableError(StateError('vault is empty')), 'Vault is empty');
      expect(
        presentableError('TimeoutException after 0:00:15.000000: stalled here'),
        'Stalled here',
      );
      expect(
        presentableError(
          UnsupportedError('Message repository is not available here.'),
        ),
        'Zenogram could not reach Telegram. Try again in a moment.',
      );
    });

    test('maps protocol noise to calm copy', () {
      expect(
        presentableError(StateError('FLOOD_WAIT_30')),
        'Too many attempts. Wait a moment and try again.',
      );
      expect(
        presentableError(StateError('NETWORK_UNREACHABLE')),
        'Check your connection and try again.',
      );
      expect(
        presentableError(StateError('SESSION_REVOKED')),
        'Your session is no longer valid. Please log in again.',
      );
    });

    test('passes human messages through and caps length', () {
      const human = 'This folder has too many files for one vault manifest.';
      expect(presentableError(StateError(human)), human);

      final long = 'x' * 300;
      final capped = presentableError(StateError(long));
      expect(capped.length, lessThanOrEqualTo(181));
      expect(capped.endsWith('…'), isTrue);
    });

    test('falls back on empty input', () {
      expect(
        presentableError(StateError('')),
        'Something went wrong. Try again.',
      );
    });
  });
}
