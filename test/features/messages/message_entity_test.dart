import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/message_entity.dart';

Map<String, dynamic> entity(
  String type,
  int offset,
  int length, [
  Map<String, dynamic>? extra,
]) {
  return {
    '@type': 'textEntity',
    'offset': offset,
    'length': length,
    'type': {'@type': type, ...?extra},
  };
}

void main() {
  group('parseEntities', () {
    test('returns empty for missing or malformed input', () {
      expect(parseEntities(null), isEmpty);
      expect(parseEntities({'@type': 'formattedText'}), isEmpty);
      expect(parseEntities({'entities': 'nope'}), isEmpty);
    });

    test('parses styling and link entities', () {
      final entities = parseEntities({
        '@type': 'formattedText',
        'text': 'hello world, see this',
        'entities': [
          entity('textEntityTypeBold', 0, 5),
          entity('textEntityTypeTextUrl', 17, 4, {'url': 'https://a.io'}),
        ],
      });

      expect(entities.length, 2);
      expect(entities[0].kind, MessageEntityKind.bold);
      expect(entities[0].offset, 0);
      expect(entities[0].length, 5);
      expect(entities[1].kind, MessageEntityKind.textUrl);
      expect(entities[1].url, 'https://a.io');
    });

    test('skips unknown types and invalid ranges', () {
      final entities = parseEntities({
        '@type': 'formattedText',
        'text': 'hello',
        'entities': [
          entity('textEntityTypeSpoiler', 0, 5),
          entity('textEntityTypeBold', -1, 5),
          entity('textEntityTypeBold', 0, 0),
          {'@type': 'notAnEntity'},
          entity('textEntityTypeItalic', 1, 2),
        ],
      });

      expect(entities.length, 1);
      expect(entities.single.kind, MessageEntityKind.italic);
    });
  });
}
