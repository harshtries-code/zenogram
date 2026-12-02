import 'package:flutter/foundation.dart';

/// Mute durations the chats UI offers, in seconds.
/// `0` unmutes; `2147483647` mutes forever.
const List<int> muteDurationOptions = [3600, 8 * 3600, 2 * 86400, 2147483647];

/// Human label for a mute duration option.
String formatMuteDuration(int seconds) {
  return switch (seconds) {
    3600 => '1 hour',
    28800 => '8 hours', // 8 * 3600
    172800 => '2 days', // 2 * 86400
    _ => 'Forever',
  };
}

/// Mute state parsed from a chat's `notification_settings`.
@immutable
class ChatMuteState {
  const ChatMuteState({required this.muted, required this.muteForSeconds});

  final bool muted;
  final int muteForSeconds;
}

/// Parses `getChat` notification settings into mute state.
///
/// `mute_for` counts down server-side: anything above zero means muted.
ChatMuteState parseMuteState(Map<String, dynamic>? chat) {
  final settings = chat?['notification_settings'];
  final muteFor = settings is Map ? settings['mute_for'] as int? ?? 0 : 0;
  return ChatMuteState(muted: muteFor > 0, muteForSeconds: muteFor);
}
