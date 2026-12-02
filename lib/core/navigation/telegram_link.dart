/// A Telegram link that Zenogram can open without leaving the app.
class TelegramLink {
  const TelegramLink.publicChat(this.username, {this.messageId})
    : chatId = null,
      inviteLink = null,
      storyId = null;

  const TelegramLink.privateChat(this.chatId, {this.messageId})
    : username = null,
      inviteLink = null,
      storyId = null;

  const TelegramLink.invite(this.inviteLink)
    : username = null,
      chatId = null,
      messageId = null,
      storyId = null;

  const TelegramLink.story(this.username, this.storyId)
    : chatId = null,
      messageId = null,
      inviteLink = null;

  /// Public username without the leading `@`, for [publicChat] links.
  final String? username;

  /// Full chat id (negative `-100…` form), for [privateChat] links.
  final int? chatId;

  /// Message to jump to after opening, when the link carries one.
  final int? messageId;

  /// Normalized invite URL, for [invite] links.
  final String? inviteLink;

  /// Story id, for [story] links.
  final int? storyId;

  bool get isPublic => username != null && storyId == null;
  bool get isInvite => inviteLink != null;
  bool get isStory => storyId != null;
}

/// Parses in-app Telegram links: `t.me/<name>[/<msg>]`,
/// `t.me/c/<internalId>[/<msg>]`, `tg://resolve?domain=<name>`,
/// invite links (`t.me/+…`, `t.me/joinchat/…`, `tg://join`),
/// and story links (`t.me/<name>/s/<storyId>`).
///
/// Share links and anything else return null so the caller falls
/// back to the external browser.
TelegramLink? parseTelegramLink(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null) {
    return null;
  }
  if (uri.scheme == 'tg') {
    return _parseTgLink(uri);
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return null;
  }
  final host = uri.host.toLowerCase();
  if (host != 't.me' &&
      host != 'www.t.me' &&
      host != 'telegram.me' &&
      host != 'www.telegram.me') {
    return null;
  }
  final segments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (segments.isEmpty) {
    return null;
  }
  if (segments.first == 'joinchat' && segments.length >= 2) {
    return TelegramLink.invite('https://t.me/joinchat/${segments[1]}');
  }
  if (segments.first.startsWith('+') && segments.first.length > 1) {
    return TelegramLink.invite('https://t.me/${segments.first}');
  }
  if (segments.first == 'c' && segments.length >= 2) {
    final internalId = segments[1];
    if (int.tryParse(internalId) == null) {
      return null;
    }
    final chatId = int.tryParse('-100$internalId');
    if (chatId == null) {
      return null;
    }
    final messageId = segments.length >= 3 ? int.tryParse(segments[2]) : null;
    if (segments.length >= 3 && messageId == null) {
      return null;
    }
    return TelegramLink.privateChat(chatId, messageId: messageId);
  }
  final username = segments.first;
  if (!_looksLikeUsername(username) || _reservedPaths.contains(username)) {
    return null;
  }
  if (segments.length == 1) {
    final commentId = _queryMessageId(uri);
    return TelegramLink.publicChat(username, messageId: commentId);
  }
  if (segments.length == 3 && segments[1] == 's') {
    final storyId = int.tryParse(segments[2]);
    if (storyId == null) {
      return null;
    }
    return TelegramLink.story(username, storyId);
  }
  final messageId = int.tryParse(segments[1]);
  if (messageId == null || segments.length > 3) {
    return null;
  }
  if (segments.length == 3 && segments[2] != 'single') {
    return null;
  }
  return TelegramLink.publicChat(username, messageId: messageId);
}

TelegramLink? _parseTgLink(Uri uri) {
  if (uri.host == 'join') {
    final invite = uri.queryParameters['invite']?.trim() ?? '';
    if (invite.isEmpty) {
      return null;
    }
    return TelegramLink.invite('https://t.me/joinchat/$invite');
  }
  if (uri.host != 'resolve') {
    return null;
  }
  final domain = uri.queryParameters['domain']?.trim() ?? '';
  if (!_looksLikeUsername(domain)) {
    return null;
  }
  return TelegramLink.publicChat(domain, messageId: _queryMessageId(uri));
}

int? _queryMessageId(Uri uri) {
  final post = uri.queryParameters['post'] ?? uri.queryParameters['comment'];
  if (post == null) {
    return null;
  }
  return int.tryParse(post);
}

bool _looksLikeUsername(String value) {
  if (value.length < 2 || value.startsWith('_')) {
    return false;
  }
  return RegExp(r'^[A-Za-z0-9_]+$').hasMatch(value);
}

/// First path segments that are service pages, never usernames.
const _reservedPaths = {
  's',
  'iv',
  'share',
  'joinchat',
  'addstickers',
  'addemoji',
  'proxy',
  'socks',
  'confirmphone',
  'login',
  'setlanguage',
};
