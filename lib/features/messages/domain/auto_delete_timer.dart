import 'package:flutter/foundation.dart';

/// One auto-delete timer choice.
@immutable
class AutoDeleteOption {
  const AutoDeleteOption({required this.label, required this.seconds});

  final String label;
  final int seconds;
}

/// The timer choices Telegram offers per chat.
const autoDeleteOptions = [
  AutoDeleteOption(label: 'Off', seconds: 0),
  AutoDeleteOption(label: 'After 1 day', seconds: 86400),
  AutoDeleteOption(label: 'After 1 week', seconds: 604800),
  AutoDeleteOption(label: 'After 1 month', seconds: 2592000),
];

/// Reads `message_auto_delete_time` from a `getChat` response.
int parseAutoDeleteSeconds(Map<String, dynamic>? response) {
  return response?['message_auto_delete_time'] as int? ?? 0;
}

/// Labels a timer value, including server values outside the presets.
String autoDeleteLabel(int seconds) {
  for (final option in autoDeleteOptions) {
    if (option.seconds == seconds) {
      return option.label;
    }
  }
  if (seconds <= 0) {
    return 'Off';
  }
  final days = seconds ~/ 86400;
  if (days >= 1) {
    return 'After $days day${days == 1 ? '' : 's'}';
  }
  final hours = seconds ~/ 3600;
  return 'After $hours hour${hours == 1 ? '' : 's'}';
}
