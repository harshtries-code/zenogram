import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/link_preview.dart';

void main() {
  group('parseLinkPreview', () {
    test('parses a full preview', () {
      final preview = parseLinkPreview({
        '@type': 'messageText',
        'text': {'@type': 'formattedText', 'text': 'see https://a.io/x'},
        'link_preview': {
          '@type': 'linkPreview',
          'url': 'https://a.io/x',
          'display_url': 'a.io/x',
          'site_name': 'A Site',
          'title': 'A Title',
          'description': {'@type': 'formattedText', 'text': 'A summary.'},
        },
      });

      expect(preview, isNotNull);
      expect(preview!.url, 'https://a.io/x');
      expect(preview.displayUrl, 'a.io/x');
      expect(preview.siteName, 'A Site');
      expect(preview.title, 'A Title');
      expect(preview.description, 'A summary.');
      expect(preview.hasBody, isTrue);
    });

    test('returns null without usable preview data', () {
      expect(parseLinkPreview(null), isNull);
      expect(parseLinkPreview({'@type': 'messagePhoto'}), isNull);
      expect(parseLinkPreview({'@type': 'messageText', 'text': 'x'}), isNull);
      expect(
        parseLinkPreview({
          '@type': 'messageText',
          'link_preview': {'@type': 'linkPreview', 'url': '  '},
        }),
        isNull,
      );
    });

    test('tolerates missing optional fields', () {
      final preview = parseLinkPreview({
        '@type': 'messageText',
        'link_preview': {'@type': 'linkPreview', 'url': 'https://a.io'},
      });

      expect(preview, isNotNull);
      expect(preview!.title, '');
      expect(preview.hasBody, isFalse);
    });
  });
}
