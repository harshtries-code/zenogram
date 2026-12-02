/// Human-readable error text for user-visible surfaces.
///
/// Repository and TDLib errors arrive as raw Dart strings
/// (`Bad state: ...`, `TimeoutException after ...`, protocol codes).
/// Screens must never show those verbatim. Custom messages that are
/// already human (vault, send failures) pass through untouched.
String presentableError(Object error) {
  var raw = error.toString().trim();

  for (final prefix in [
    'Bad state:',
    'StateError:',
    'Unsupported operation:',
    'UnsupportedError:',
  ]) {
    if (raw.startsWith(prefix)) {
      raw = raw.substring(prefix.length).trim();
    }
  }
  if (raw.startsWith('TimeoutException')) {
    final separator = raw.indexOf(': ');
    if (separator != -1) {
      raw = raw.substring(separator + 2).trim();
    }
  }

  final normalized = raw.toUpperCase();
  if (normalized.contains('FLOOD_WAIT')) {
    return 'Too many attempts. Wait a moment and try again.';
  }
  if (normalized.contains('TIMEOUT') || normalized.contains('TIMED OUT')) {
    return 'This is taking too long. Check your connection and try again.';
  }
  if (normalized.contains('SOCKET') ||
      normalized.contains('NETWORK') ||
      normalized.contains('CONNECTION') ||
      normalized.contains('UNREACHABLE')) {
    return 'Check your connection and try again.';
  }
  if (normalized.contains('MESSAGE_TOO_LONG')) {
    return 'This item is too large to send as one message.';
  }
  if (normalized.contains('PREMIUM')) {
    return 'This needs Telegram Premium on your account.';
  }
  if (normalized.contains('FILE_PART_') || normalized.contains('FILE_UPLOAD')) {
    return 'The upload was interrupted. Try again.';
  }
  if (normalized.contains('AUTH_') ||
      normalized.contains('SESSION_REVOKED') ||
      normalized.contains('USER_DEACTIVATED')) {
    return 'Your session is no longer valid. Please log in again.';
  }
  if (normalized.contains('BRIDGE') ||
      normalized.contains('TDLIB') ||
      normalized.contains('NOT INITIALIZED') ||
      normalized.contains('NOT BOUND') ||
      normalized.contains('NOT AVAILABLE HERE')) {
    return 'Zenogram could not reach Telegram. Try again in a moment.';
  }
  if (raw.isEmpty) {
    return 'Something went wrong. Try again.';
  }

  final capped = raw.length > 180 ? '${raw.substring(0, 180).trim()}…' : raw;
  return '${capped[0].toUpperCase()}${capped.substring(1)}';
}
