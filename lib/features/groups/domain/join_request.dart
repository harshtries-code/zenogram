import 'package:flutter/foundation.dart';

/// One pending join request with a resolved display name.
@immutable
class JoinRequestEntry {
  const JoinRequestEntry({
    required this.userId,
    required this.displayName,
    required this.dateSeconds,
    required this.bio,
  });

  final int userId;
  final String displayName;
  final int dateSeconds;
  final String bio;
}

/// One raw join request row.
@immutable
class JoinRequestRow {
  const JoinRequestRow({
    required this.userId,
    required this.dateSeconds,
    required this.bio,
  });

  final int userId;
  final int dateSeconds;
  final String bio;
}

/// Parses a `getChatJoinRequests` response.
({List<JoinRequestRow> rows, int totalCount}) parseJoinRequests(
  Map<String, dynamic>? response,
) {
  final total = response?['total_count'] as int? ?? 0;
  final raw = response?['requests'];
  if (raw is! List) {
    return (rows: const <JoinRequestRow>[], totalCount: total);
  }
  return (
    rows: [
      for (final item in raw.whereType<Map<String, dynamic>>())
        if (item['user_id'] is int)
          JoinRequestRow(
            userId: item['user_id'] as int,
            dateSeconds: item['date'] as int? ?? 0,
            bio: (item['bio'] as String?)?.trim() ?? '',
          ),
    ],
    totalCount: total,
  );
}
