import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/typing_text.dart';

void main() {
  group('typingText', () {
    test('returns empty for no names', () {
      expect(typingText(const []), '');
      expect(typingText(const ['  ']), '');
    });

    test('formats one and two typists', () {
      expect(typingText(const ['Ada']), 'Ada is typing…');
      expect(typingText(const ['Ada', 'Bob']), 'Ada and Bob are typing…');
    });

    test('collapses three or more typists', () {
      expect(
        typingText(const ['Ada', 'Bob', 'Cid']),
        'Ada and 2 others are typing…',
      );
    });

    test('dedupes repeated names', () {
      expect(typingText(const ['Ada', 'Ada']), 'Ada is typing…');
    });
  });
}
