import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/message_selection.dart';

void main() {
  group('MessageSelection', () {
    test('starts inactive and empty', () {
      const selection = MessageSelection();
      expect(selection.isActive, isFalse);
      expect(selection.count, 0);
      expect(selection.contains(1), isFalse);
      expect(selection.ordered(), isEmpty);
    });

    test('toggle adds then removes', () {
      var selection = const MessageSelection().toggle(7);
      expect(selection.isActive, isTrue);
      expect(selection.count, 1);
      expect(selection.contains(7), isTrue);

      selection = selection.toggle(7);
      expect(selection.isActive, isFalse);
      expect(selection.count, 0);
    });

    test('holds several ids and orders them ascending', () {
      final selection = const MessageSelection()
          .toggle(30)
          .toggle(5)
          .toggle(12);
      expect(selection.count, 3);
      expect(selection.ordered(), [5, 12, 30]);
    });

    test('clear empties the selection', () {
      final selection = const MessageSelection().toggle(1).toggle(2).clear();
      expect(selection.isActive, isFalse);
    });

    test('toggle does not mutate the previous instance', () {
      const first = MessageSelection();
      final second = first.toggle(9);
      expect(first.count, 0);
      expect(second.count, 1);
    });
  });
}
