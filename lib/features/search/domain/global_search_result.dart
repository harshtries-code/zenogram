import 'package:flutter/foundation.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';

enum GlobalSearchFilter {
  all(label: 'All'),
  chats(label: 'Chats'),
  messages(label: 'Messages'),
  media(label: 'Media'),
  files(label: 'Files');

  const GlobalSearchFilter({required this.label});

  final String label;
}

@immutable
class GlobalMessageSearchHit {
  const GlobalMessageSearchHit({
    required this.chat,
    required this.message,
  });

  final ChatSummary chat;
  final ChatMessage message;
}

@immutable
class GlobalSearchResult {
  const GlobalSearchResult({
    required this.chatResults,
    required this.messageResults,
  });

  static const empty = GlobalSearchResult(
    chatResults: <ChatSummary>[],
    messageResults: <GlobalMessageSearchHit>[],
  );

  final List<ChatSummary> chatResults;
  final List<GlobalMessageSearchHit> messageResults;

  bool get isEmpty => chatResults.isEmpty && messageResults.isEmpty;
}
