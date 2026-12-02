/// Composes a Telegram-style typing indicator line from sender names.
String typingText(List<String> names) {
  final unique = names
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toSet()
      .toList(growable: false);
  if (unique.isEmpty) {
    return '';
  }
  if (unique.length == 1) {
    return '${unique.first} is typing…';
  }
  if (unique.length == 2) {
    return '${unique.first} and ${unique[1]} are typing…';
  }
  return '${unique.first} and ${unique.length - 1} others are typing…';
}
