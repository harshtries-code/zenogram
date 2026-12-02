import 'package:flutter/foundation.dart';

/// A styled range inside a message's text, from TDLib formatting entities.
@immutable
class MessageEntity {
  const MessageEntity({
    required this.kind,
    required this.offset,
    required this.length,
    this.url,
  });

  final MessageEntityKind kind;
  final int offset;
  final int length;
  final String? url;
}

enum MessageEntityKind {
  bold,
  italic,
  underline,
  strikethrough,
  code,
  pre,
  textUrl,
  mention,
  hashtag,
}

/// Extracts formatting entities from a TDLib `formattedText` object.
///
/// Unknown or malformed entity types are skipped; offsets are clamped to
/// the text length by callers during rendering.
List<MessageEntity> parseEntities(Map<String, dynamic>? formattedText) {
  final rawList = formattedText?['entities'];
  if (rawList is! List || rawList.isEmpty) {
    return const [];
  }
  final rawEntities = rawList;

  final entities = <MessageEntity>[];
  for (final raw in rawEntities.whereType<Map<String, dynamic>>()) {
    if ((raw['@type'] as String?) != 'textEntity') {
      continue;
    }
    final type = raw['type'] as Map<String, dynamic>?;
    final kind = _kindFromName(type?['@type'] as String?);
    if (kind == null) {
      continue;
    }
    final offset = raw['offset'] as int?;
    final length = raw['length'] as int?;
    if (offset == null || length == null || offset < 0 || length <= 0) {
      continue;
    }
    entities.add(
      MessageEntity(
        kind: kind,
        offset: offset,
        length: length,
        url: kind == MessageEntityKind.textUrl
            ? (type?['url'] as String?)
            : null,
      ),
    );
  }
  return entities;
}

MessageEntityKind? _kindFromName(String? name) {
  return switch (name) {
    'textEntityTypeBold' => MessageEntityKind.bold,
    'textEntityTypeItalic' => MessageEntityKind.italic,
    'textEntityTypeUnderline' => MessageEntityKind.underline,
    'textEntityTypeStrikethrough' => MessageEntityKind.strikethrough,
    'textEntityTypeCode' => MessageEntityKind.code,
    'textEntityTypePre' => MessageEntityKind.pre,
    'textEntityTypeTextUrl' => MessageEntityKind.textUrl,
    'textEntityTypeMention' ||
    'textEntityTypeMentionName' => MessageEntityKind.mention,
    'textEntityTypeHashtag' => MessageEntityKind.hashtag,
    _ => null,
  };
}
