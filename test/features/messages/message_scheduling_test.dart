import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/message_scheduling.dart';

void main() {
  group('schedulingOptionsJson', () {
    test('returns null for immediate sends', () {
      expect(schedulingOptionsJson(null), isNull);
    });

    test('builds a send-at-date scheduling state', () {
      final options = schedulingOptionsJson(
        DateTime.fromMillisecondsSinceEpoch(1_700_000_000 * 1000, isUtc: true),
      );

      expect(options?['@type'], 'messageSendOptions');
      final state = options?['scheduling_state'] as Map<String, dynamic>?;
      expect(state?['@type'], 'messageSchedulingStateSendAtDate');
      expect(state?['send_date'], 1700000000);
    });
  });

  group('rescheduleStateJson', () {
    test('returns null to send immediately', () {
      expect(rescheduleStateJson(null), isNull);
    });

    test('builds a send-at-date state', () {
      final state = rescheduleStateJson(
        DateTime.fromMillisecondsSinceEpoch(1_700_000_000 * 1000, isUtc: true),
      );
      expect(state?['@type'], 'messageSchedulingStateSendAtDate');
      expect(state?['send_date'], 1700000000);
    });
  });

  group('validateScheduledDate', () {
    final now = DateTime(2026, 6, 1, 12);

    test('accepts a near-future date', () {
      expect(
        validateScheduledDate(DateTime(2026, 6, 1, 12, 5), now: now),
        isNull,
      );
    });

    test('rejects past and too-close dates', () {
      expect(
        validateScheduledDate(DateTime(2026, 6, 1, 11), now: now),
        isNotNull,
      );
      expect(
        validateScheduledDate(DateTime(2026, 6, 1, 12, 0, 5), now: now),
        isNotNull,
      );
    });

    test('rejects dates over a year out', () {
      expect(validateScheduledDate(DateTime(2027, 6, 2), now: now), isNotNull);
    });
  });
}
