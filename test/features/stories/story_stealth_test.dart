import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stories/domain/story_stealth.dart';

void main() {
  final now = DateTime(2026, 6, 1, 12, 0, 0);
  int unix(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

  group('parseStealthState', () {
    test('parses response timestamps', () {
      final state = parseStealthState({
        '@type': 'storyStealthMode',
        'active_until_date': 100,
        'cooldown_until_date': 200,
      });
      expect(state.known, isTrue);
      expect(state.activeUntilDate, 100);
      expect(state.cooldownUntilDate, 200);
    });

    test('null and missing fields degrade gracefully', () {
      expect(parseStealthState(null).known, isFalse);
      final empty = parseStealthState({'@type': 'storyStealthMode'});
      expect(empty.known, isTrue);
      expect(empty.activeUntilDate, 0);
      expect(empty.cooldownUntilDate, 0);
    });
  });

  group('StoryStealthState gating', () {
    test('active window enables views hiding', () {
      final state = StoryStealthState(
        activeUntilDate: unix(now.add(const Duration(minutes: 10))),
        cooldownUntilDate: 0,
      );
      expect(state.isActiveAt(now), isTrue);
      expect(state.inCooldownAt(now), isFalse);
      expect(state.canEnableAt(now), isFalse);
    });

    test('expired activity falls back to cooldown', () {
      final state = StoryStealthState(
        activeUntilDate: unix(now.subtract(const Duration(minutes: 1))),
        cooldownUntilDate: unix(now.add(const Duration(hours: 2))),
      );
      expect(state.isActiveAt(now), isFalse);
      expect(state.inCooldownAt(now), isTrue);
      expect(state.canEnableAt(now), isFalse);
    });

    test('idle state can enable', () {
      const state = StoryStealthState(activeUntilDate: 0, cooldownUntilDate: 0);
      expect(state.canEnableAt(now), isTrue);
    });

    test('unknown state enables nothing', () {
      const state = StoryStealthState.unknown();
      expect(state.canEnableAt(now), isFalse);
      expect(state.isActiveAt(now), isFalse);
      expect(state.inCooldownAt(now), isFalse);
    });
  });

  group('describeAt', () {
    test('describes each phase', () {
      expect(
        const StoryStealthState.unknown().describeAt(now),
        'Checking status…',
      );
      expect(
        const StoryStealthState(
          activeUntilDate: 0,
          cooldownUntilDate: 0,
        ).describeAt(now),
        'Off — your story views are visible',
      );

      final active = StoryStealthState(
        activeUntilDate: unix(DateTime(2026, 6, 1, 14, 32)),
        cooldownUntilDate: 0,
      );
      expect(active.describeAt(now), 'Active until 14:32');

      final cooldown = StoryStealthState(
        activeUntilDate: 0,
        cooldownUntilDate: unix(now.add(const Duration(hours: 3, minutes: 5))),
      );
      expect(cooldown.describeAt(now), 'Available again in 3h 05m');

      final shortCooldown = StoryStealthState(
        activeUntilDate: 0,
        cooldownUntilDate: unix(now.add(const Duration(minutes: 7))),
      );
      expect(shortCooldown.describeAt(now), 'Available again in 7m');
    });
  });
}
