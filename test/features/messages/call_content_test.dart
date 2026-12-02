import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/message_call.dart';

void main() {
  group('parseCallContent', () {
    test('labels answered calls with duration', () {
      final incoming = parseCallContent({
        '@type': 'messageCall',
        'is_video': false,
        'discard_reason': {'@type': 'callDiscardReasonHungUp'},
        'duration': 125,
      }, isOutgoing: false);
      expect(incoming.label, 'Incoming call (2:05)');
      expect(incoming.missed, isFalse);
      expect(incoming.isVideo, isFalse);

      final outgoing = parseCallContent({
        'is_video': true,
        'discard_reason': {'@type': 'callDiscardReasonHungUp'},
        'duration': 5,
      }, isOutgoing: true);
      expect(outgoing.label, 'Outgoing call (0:05)');
      expect(outgoing.isVideo, isTrue);
    });

    test('distinguishes missed, cancelled, and declined', () {
      final missed = parseCallContent({
        'discard_reason': {'@type': 'callDiscardReasonMissed'},
        'duration': 0,
      }, isOutgoing: false);
      expect(missed.label, 'Missed call');
      expect(missed.missed, isTrue);

      final cancelled = parseCallContent({
        'discard_reason': {'@type': 'callDiscardReasonMissed'},
        'duration': 0,
      }, isOutgoing: true);
      expect(cancelled.label, 'Cancelled call');
      expect(cancelled.missed, isTrue);

      final declined = parseCallContent({
        'discard_reason': {'@type': 'callDiscardReasonDeclined'},
        'duration': 0,
      }, isOutgoing: false);
      expect(declined.label, 'Declined call');
      expect(declined.missed, isTrue);
    });

    test('falls back for pending and malformed content', () {
      final pending = parseCallContent({
        'discard_reason': {'@type': 'callDiscardReasonEmpty'},
        'duration': 0,
      }, isOutgoing: true);
      expect(pending.label, 'Outgoing call');
      expect(pending.missed, isFalse);

      final malformed = parseCallContent(null, isOutgoing: false);
      expect(malformed.label, 'Incoming call');
    });
  });
}
