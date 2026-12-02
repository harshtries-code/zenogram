import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/auto_delete_timer.dart';

void main() {
  group('parseAutoDeleteSeconds', () {
    test('reads the timer value', () {
      expect(
        parseAutoDeleteSeconds({'message_auto_delete_time': 604800}),
        604800,
      );
    });

    test('defaults missing values to off', () {
      expect(parseAutoDeleteSeconds(null), 0);
      expect(parseAutoDeleteSeconds({}), 0);
    });
  });

  group('autoDeleteLabel', () {
    test('labels the presets', () {
      expect(autoDeleteLabel(0), 'Off');
      expect(autoDeleteLabel(86400), 'After 1 day');
      expect(autoDeleteLabel(604800), 'After 1 week');
      expect(autoDeleteLabel(2592000), 'After 1 month');
    });

    test('labels off-preset server values', () {
      expect(autoDeleteLabel(-5), 'Off');
      expect(autoDeleteLabel(172800), 'After 2 days');
      expect(autoDeleteLabel(7200), 'After 2 hours');
    });
  });
}
