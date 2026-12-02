/// Builds the TDLib `options` block that schedules a message.
///
/// Returns null when [sendAt] is null (send immediately).
Map<String, dynamic>? schedulingOptionsJson(DateTime? sendAt) {
  if (sendAt == null) {
    return null;
  }
  return {
    '@type': 'messageSendOptions',
    'disable_notification': false,
    'from_background': false,
    'protect_content': false,
    'update_order_of_installed_sticker_sets': false,
    'scheduling_state': {
      '@type': 'messageSchedulingStateSendAtDate',
      'send_date': sendAt.millisecondsSinceEpoch ~/ 1000,
    },
  };
}

/// Builds the `scheduling_state` argument for
/// `editMessageSchedulingState`.
///
/// Returns null when [sendAt] is null, which sends immediately.
Map<String, dynamic>? rescheduleStateJson(DateTime? sendAt) {
  if (sendAt == null) {
    return null;
  }
  return {
    '@type': 'messageSchedulingStateSendAtDate',
    'send_date': sendAt.millisecondsSinceEpoch ~/ 1000,
  };
}

/// Validates a user-picked send date: at least 10 seconds out and within
/// a year, matching the server's accepted window.
String? validateScheduledDate(DateTime picked, {required DateTime now}) {
  final earliest = now.add(const Duration(seconds: 10));
  final latest = DateTime(
    now.year + 1,
    now.month,
    now.day,
    now.hour,
    now.minute,
  );
  if (picked.isBefore(earliest)) {
    return 'Pick a time at least 10 seconds in the future.';
  }
  if (picked.isAfter(latest)) {
    return 'Scheduled messages cannot be more than a year out.';
  }
  return null;
}
