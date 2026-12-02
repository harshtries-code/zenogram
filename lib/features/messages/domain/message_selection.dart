import 'package:flutter/foundation.dart';

/// The set of message ids picked in multi-select mode.
@immutable
class MessageSelection {
  const MessageSelection([this.ids = const <int>{}]);

  final Set<int> ids;

  bool get isActive => ids.isNotEmpty;

  int get count => ids.length;

  bool contains(int messageId) => ids.contains(messageId);

  MessageSelection toggle(int messageId) {
    final next = Set<int>.of(ids);
    if (!next.remove(messageId)) {
      next.add(messageId);
    }
    return MessageSelection(next);
  }

  MessageSelection clear() => const MessageSelection();

  /// Chronological (ascending id) order for batch TDLib calls.
  List<int> ordered() => ids.toList(growable: false)..sort();
}
