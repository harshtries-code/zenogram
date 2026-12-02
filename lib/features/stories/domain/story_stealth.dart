import 'package:flutter/foundation.dart';

/// Story stealth mode state (Telegram Premium).
///
/// Mirrors the `storyStealthMode` TDLib object and the
/// `updateStoryStealthMode` update: both carry the same two timestamps.
@immutable
class StoryStealthState {
  const StoryStealthState({
    required this.activeUntilDate,
    required this.cooldownUntilDate,
  });

  /// Initial state before the first server response or update.
  const StoryStealthState.unknown()
    : activeUntilDate = -1,
      cooldownUntilDate = -1;

  /// Unix timestamp until stealth mode stays active; 0 when disabled.
  final int activeUntilDate;

  /// Unix timestamp when stealth mode can be enabled again;
  /// 0 when there is no cooldown.
  final int cooldownUntilDate;

  bool get known => activeUntilDate >= 0;

  bool isActiveAt(DateTime now) =>
      known &&
      activeUntilDate > 0 &&
      now.millisecondsSinceEpoch < activeUntilDate * 1000;

  bool inCooldownAt(DateTime now) =>
      known &&
      !isActiveAt(now) &&
      cooldownUntilDate > 0 &&
      now.millisecondsSinceEpoch < cooldownUntilDate * 1000;

  bool canEnableAt(DateTime now) =>
      known && !isActiveAt(now) && !inCooldownAt(now);

  /// One-line human status, e.g. `Active until 14:32`.
  String describeAt(DateTime now) {
    if (!known) {
      return 'Checking status…';
    }
    if (isActiveAt(now)) {
      return 'Active until ${_clock(activeUntilDate)}';
    }
    if (inCooldownAt(now)) {
      final remaining = DateTime.fromMillisecondsSinceEpoch(
        cooldownUntilDate * 1000,
      ).difference(now);
      return 'Available again in ${_duration(remaining)}';
    }
    return 'Off — your story views are visible';
  }

  static String _clock(int unixSeconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static String _duration(Duration remaining) {
    if (remaining.inHours >= 1) {
      final minutes = remaining.inMinutes.remainder(60);
      return '${remaining.inHours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    if (remaining.inMinutes >= 1) {
      return '${remaining.inMinutes}m';
    }
    return '${remaining.inSeconds.clamp(1, 59)}s';
  }
}

/// Parses a `storyStealthMode` response or `updateStoryStealthMode` update.
StoryStealthState parseStealthState(Map<String, dynamic>? json) {
  if (json == null) {
    return const StoryStealthState.unknown();
  }
  return StoryStealthState(
    activeUntilDate: json['active_until_date'] as int? ?? 0,
    cooldownUntilDate: json['cooldown_until_date'] as int? ?? 0,
  );
}
