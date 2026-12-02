import 'package:flutter/foundation.dart';

/// A parsed `messageCall` history entry.
@immutable
class CallContent {
  const CallContent({
    required this.isVideo,
    required this.label,
    required this.missed,
  });

  final bool isVideo;

  /// Human label, e.g. `Incoming call (2:05)` or `Missed call`.
  final String label;

  /// True for missed/declined/cancelled calls (rendered red).
  final bool missed;
}

/// Parses `messageCall` content into a history label.
///
/// Direction comes from the enclosing message's `is_outgoing` flag:
/// an unanswered outgoing call reads `Cancelled call`, an unanswered
/// incoming one reads `Missed call`, matching official clients.
CallContent parseCallContent(
  Map<String, dynamic>? content, {
  required bool isOutgoing,
}) {
  final isVideo = content?['is_video'] as bool? ?? false;
  final duration = content?['duration'] as int? ?? 0;
  if (duration > 0) {
    return CallContent(
      isVideo: isVideo,
      label:
          '${isOutgoing ? 'Outgoing' : 'Incoming'} call (${_format(duration)})',
      missed: false,
    );
  }
  final reason =
      (content?['discard_reason'] as Map<String, dynamic>?)?['@type']
          as String?;
  return switch (reason) {
    'callDiscardReasonMissed' => CallContent(
      isVideo: isVideo,
      label: isOutgoing ? 'Cancelled call' : 'Missed call',
      missed: true,
    ),
    'callDiscardReasonDeclined' => CallContent(
      isVideo: isVideo,
      label: 'Declined call',
      missed: true,
    ),
    _ => CallContent(
      isVideo: isVideo,
      label: isOutgoing ? 'Outgoing call' : 'Incoming call',
      missed: false,
    ),
  };
}

String _format(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
