import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';

void main() {
  group('parseStickerSets', () {
    test('parses installed sets', () {
      final sets = parseStickerSets({
        'sets': [
          {'id': 1, 'title': 'Cats', 'name': 'cats'},
          {'id': 2, 'title': 'Dogs', 'name': 'dogs'},
        ],
      });

      expect(sets.length, 2);
      expect(sets.first.title, 'Cats');
      expect(sets.last.id, 2);
    });

    test('tolerates missing data', () {
      expect(parseStickerSets(null), isEmpty);
      expect(parseStickerSets({}), isEmpty);
      expect(
        parseStickerSets({
          'sets': [
            {'title': 'no id'},
          ],
        }),
        isEmpty,
      );
    });
  });

  group('parseStickerSet', () {
    test('parses static and animated stickers', () {
      final items = parseStickerSet({
        'stickers': [
          {
            'sticker': {'id': 10},
            'emoji': '🐱',
            'width': 512,
            'height': 512,
            'format': {'@type': 'stickerFormatStatic'},
            'thumbnail': {
              'file': {
                'id': 11,
                'local': {
                  'is_downloading_completed': true,
                  'path': '/tmp/t.webp',
                },
              },
            },
          },
          {
            'sticker': {'id': 20},
            'emoji': '🐶',
            'width': 512,
            'height': 512,
            'format': {'@type': 'stickerFormatTgs'},
          },
        ],
      });

      expect(items.length, 2);
      expect(items.first.fileId, 10);
      expect(items.first.isAnimated, isFalse);
      expect(items.first.thumbnailPath, '/tmp/t.webp');
      expect(items.last.isAnimated, isTrue);
      expect(items.last.thumbnailFileId, isNull);
    });

    test('skips stickers without files', () {
      expect(
        parseStickerSet({
          'stickers': [
            {'emoji': 'x'},
          ],
        }),
        isEmpty,
      );
      expect(parseStickerSet(null), isEmpty);
    });
  });

  group('parseTrendingSets', () {
    test('parses sets with install flags and counts', () {
      final page = parseTrendingSets({
        'total_count': 12,
        'sets': [
          {
            'id': 1,
            'title': 'Cats',
            'name': 'cats',
            'is_installed': true,
            'stickers': [{}, {}, {}],
          },
          {
            'id': 2,
            'title': 'Dogs',
            'name': 'dogs',
            'is_installed': false,
            'stickers': [{}],
          },
          {'title': 'no id'},
        ],
      });

      expect(page.totalCount, 12);
      expect(page.sets.length, 2);
      expect(page.sets.first.isInstalled, isTrue);
      expect(page.sets.first.stickerCount, 3);
      expect(page.sets.last.isInstalled, isFalse);
      expect(page.sets.last.stickerCount, 1);
    });

    test('tolerates missing data', () {
      expect(parseTrendingSets(null).sets, isEmpty);
      expect(parseTrendingSets({}).totalCount, 0);
    });

    test('toggled flips install state only', () {
      const set = TrendingSetSummary(
        id: 1,
        title: 'Cats',
        name: 'cats',
        stickerCount: 3,
        isInstalled: false,
      );
      final flipped = set.toggled(true);
      expect(flipped.isInstalled, isTrue);
      expect(flipped.title, 'Cats');
      expect(flipped.stickerCount, 3);
    });
  });
}
