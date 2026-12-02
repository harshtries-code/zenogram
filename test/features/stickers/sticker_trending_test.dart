import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stickers/application/sticker_picker_controller.dart';
import 'package:zenogram/features/stickers/data/sticker_repository.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';

void main() {
  group('StickerPickerController trending', () {
    test('loadTrending marks sets viewed', () async {
      final repository = _FakeStickerRepository();
      final controller = StickerPickerController(repository: repository);

      await controller.loadTrending();
      expect(controller.trending.length, 2);
      expect(controller.trendingTotal, 2);
      expect(repository.viewedIds, [1, 2]);
      expect(controller.trendingError, isNull);

      controller.dispose();
    });

    test('toggle installs and refreshes installed sets', () async {
      final repository = _FakeStickerRepository();
      final controller = StickerPickerController(repository: repository);
      await controller.loadSets();
      await controller.loadTrending();

      await controller.toggleTrendingInstall(controller.trending.last);
      expect(repository.changes.single, (setId: 2, installed: true));
      expect(controller.trending.last.isInstalled, isTrue);
      expect(controller.sets.map((set) => set.id), containsAll([1, 2]));
      expect(controller.isChangingInstall, isFalse);

      controller.dispose();
    });

    test('failed toggle keeps local state and records error', () async {
      final repository = _FakeStickerRepository()..failNextChange = true;
      final controller = StickerPickerController(repository: repository);
      await controller.loadTrending();

      await controller.toggleTrendingInstall(controller.trending.last);
      expect(controller.trending.last.isInstalled, isFalse);
      expect(controller.trendingError, contains('denied'));
      expect(controller.isChangingInstall, isFalse);

      controller.dispose();
    });

    test('removing the selected set reselects', () async {
      final repository = _FakeStickerRepository();
      final controller = StickerPickerController(repository: repository);
      await controller.loadSets();
      expect(controller.selectedSetId, 1);

      await controller.removeInstalledSet(1);
      expect(controller.sets.map((set) => set.id), [2]);
      expect(controller.selectedSetId, 2);

      controller.dispose();
    });
  });

  group('StickerPickerController recents', () {
    const recent = StickerItem(
      fileId: 9,
      emoji: '🔥',
      width: 512,
      height: 512,
      isAnimated: false,
    );

    test('picker opens on recents when present', () async {
      final repository = _FakeStickerRepository()..recents = [recent];
      final controller = StickerPickerController(repository: repository);

      await controller.loadSets();
      expect(controller.showingRecents, isTrue);
      expect(controller.selectedSetId, isNull);
      expect(controller.stickers, [recent]);

      await controller.selectSet(1);
      expect(controller.showingRecents, isFalse);
      expect(controller.selectedSetId, 1);

      controller.showRecents();
      expect(controller.showingRecents, isTrue);
      expect(controller.stickers, [recent]);

      controller.dispose();
    });

    test('recents failure falls back to installed sets', () async {
      final repository = _FakeStickerRepository()..failRecents = true;
      final controller = StickerPickerController(repository: repository);

      await controller.loadSets();
      expect(controller.recents, isEmpty);
      expect(controller.showingRecents, isFalse);
      expect(controller.selectedSetId, 1);
      expect(controller.lastError, isNull);

      controller.dispose();
    });

    test('tracking records sent stickers', () async {
      final repository = _FakeStickerRepository();
      await repository.trackRecentSticker(9);
      expect(repository.tracked, [9]);
    });
  });

  group('StickerPickerController favorites', () {
    const sticker = StickerItem(
      fileId: 9,
      emoji: '🔥',
      width: 512,
      height: 512,
      isAnimated: false,
    );

    test('toggle adds and removes favorites', () async {
      final repository = _FakeStickerRepository();
      final controller = StickerPickerController(repository: repository);
      await controller.loadSets();
      expect(controller.isFavorite(9), isFalse);

      await controller.toggleFavorite(sticker);
      expect(controller.isFavorite(9), isTrue);

      controller.showFavorites();
      expect(controller.showingFavorites, isTrue);
      expect(controller.stickers.map((entry) => entry.fileId), [9]);

      await controller.toggleFavorite(sticker);
      expect(controller.isFavorite(9), isFalse);
      expect(controller.stickers, isEmpty);

      controller.dispose();
    });

    test('failed toggle keeps state and records error', () async {
      final repository = _FakeStickerRepository()..failFavorite = true;
      final controller = StickerPickerController(repository: repository);
      await controller.loadSets();

      await controller.toggleFavorite(sticker);
      expect(controller.isFavorite(9), isFalse);
      expect(controller.lastError, contains('denied'));

      controller.dispose();
    });
  });
}

class _FakeStickerRepository implements StickerRepository {
  final installedIds = <int>{1, 2};
  final changes = <({int setId, bool installed})>[];
  List<int> viewedIds = const [];
  bool failNextChange = false;
  bool failRecents = false;
  List<StickerItem> recents = const [];
  final tracked = <int>[];
  final favoriteIds = <int>{};
  bool failFavorite = false;

  @override
  Future<List<StickerSetSummary>> installedSets() async {
    return [
      for (final id in installedIds.toList()..sort())
        StickerSetSummary(id: id, title: 'Set $id', name: 'set$id'),
    ];
  }

  @override
  Future<List<StickerItem>> stickersInSet(int setId) async => const [];

  @override
  Future<TrendingSetsPage> trendingSets({int offset = 0}) async {
    return const TrendingSetsPage(
      sets: [
        TrendingSetSummary(
          id: 1,
          title: 'Cats',
          name: 'cats',
          stickerCount: 3,
          isInstalled: true,
        ),
        TrendingSetSummary(
          id: 2,
          title: 'Dogs',
          name: 'dogs',
          stickerCount: 5,
          isInstalled: false,
        ),
      ],
      totalCount: 2,
    );
  }

  @override
  Future<void> viewTrendingSets(List<int> setIds) async {
    viewedIds = setIds;
  }

  @override
  Future<List<StickerItem>> recentStickers() async {
    if (failRecents) {
      throw StateError('recents unavailable');
    }
    return recents;
  }

  @override
  Future<void> trackRecentSticker(int fileId) async {
    tracked.add(fileId);
  }

  @override
  Future<List<StickerItem>> favoriteStickers() async {
    return [
      for (final id in favoriteIds.toList()..sort())
        StickerItem(
          fileId: id,
          emoji: '⭐',
          width: 512,
          height: 512,
          isAnimated: false,
        ),
    ];
  }

  @override
  Future<void> setFavorite({
    required int fileId,
    required bool favorite,
  }) async {
    if (failFavorite) {
      failFavorite = false;
      throw StateError('favorite denied');
    }
    if (favorite) {
      favoriteIds.add(fileId);
    } else {
      favoriteIds.remove(fileId);
    }
  }

  @override
  Future<void> setInstalled({
    required int setId,
    required bool installed,
  }) async {
    if (failNextChange) {
      failNextChange = false;
      throw StateError('change denied');
    }
    changes.add((setId: setId, installed: installed));
    if (installed) {
      installedIds.add(setId);
    } else {
      installedIds.remove(setId);
    }
  }
}
