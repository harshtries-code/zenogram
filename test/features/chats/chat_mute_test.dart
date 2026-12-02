import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/chats/domain/chat_mute.dart';

void main() {
  group('formatMuteDuration', () {
    test('labels every option', () {
      expect(formatMuteDuration(3600), '1 hour');
      expect(formatMuteDuration(8 * 3600), '8 hours');
      expect(formatMuteDuration(2 * 86400), '2 days');
      expect(formatMuteDuration(2147483647), 'Forever');
      expect(formatMuteDuration(999), 'Forever');
    });
  });

  group('parseMuteState', () {
    test('reads mute_for countdowns', () {
      final muted = parseMuteState({
        'notification_settings': {'mute_for': 3600},
      });
      expect(muted.muted, isTrue);
      expect(muted.muteForSeconds, 3600);

      final open = parseMuteState({
        'notification_settings': {'mute_for': 0},
      });
      expect(open.muted, isFalse);
    });

    test('tolerates missing data', () {
      expect(parseMuteState(null).muted, isFalse);
      expect(parseMuteState({}).muted, isFalse);
      expect(parseMuteState({'notification_settings': {}}).muted, isFalse);
    });
  });
}
