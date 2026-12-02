import 'dart:async';

import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/stickers/data/sticker_repository.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';

class TelegramStickerRepository implements StickerRepository {
  TelegramStickerRepository._({required TdlibBridge bridge}) : _bridge = bridge;

  static StickerRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedStickerRepository.instance();
    }
    return _instance ??= TelegramStickerRepository._(bridge: bridge);
  }

  static TelegramStickerRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<List<StickerSetSummary>> installedSets() async {
    final response = await _bridge.request({
      '@type': 'getInstalledStickerSets',
      'sticker_type': {'@type': 'stickerTypeRegular'},
    });
    _throwIfError(response);
    return parseStickerSets(response);
  }

  @override
  Future<List<StickerItem>> stickersInSet(int setId) async {
    final response = await _bridge.request({
      '@type': 'getStickerSet',
      'set_id': setId,
    });
    _throwIfError(response);
    return _hydrateThumbnails(parseStickerSet(response));
  }

  @override
  Future<List<StickerItem>> recentStickers() async {
    final response = await _bridge.request({
      '@type': 'getRecentStickers',
      'is_attached': false,
    });
    _throwIfError(response);
    return _hydrateThumbnails(parseStickerSet(response));
  }

  @override
  Future<void> trackRecentSticker(int fileId) async {
    _bridge.send({
      '@type': 'addRecentSticker',
      'is_attached': false,
      'sticker': {'@type': 'inputFileId', 'id': fileId},
    });
  }

  @override
  Future<List<StickerItem>> favoriteStickers() async {
    final response = await _bridge.request({'@type': 'getFavoriteStickers'});
    _throwIfError(response);
    return _hydrateThumbnails(parseStickerSet(response));
  }

  @override
  Future<void> setFavorite({
    required int fileId,
    required bool favorite,
  }) async {
    final response = await _bridge.request({
      '@type': favorite ? 'addFavoriteSticker' : 'removeFavoriteSticker',
      'sticker': {'@type': 'inputFileId', 'id': fileId},
    });
    _throwIfError(response);
  }

  Future<List<StickerItem>> _hydrateThumbnails(List<StickerItem> items) async {
    final paths = await Future.wait([
      for (final item in items)
        item.thumbnailPath != null ||
                item.isAnimated ||
                item.thumbnailFileId == null
            ? Future<String?>.value(item.thumbnailPath)
            : _downloadThumbnail(item.thumbnailFileId!),
    ]);
    return [
      for (var index = 0; index < items.length; index++)
        paths[index] == null || items[index].thumbnailPath != null
            ? items[index]
            : items[index].withThumbnailPath(paths[index]!),
    ];
  }

  @override
  Future<TrendingSetsPage> trendingSets({int offset = 0}) async {
    final response = await _bridge.request({
      '@type': 'getTrendingStickerSets',
      'sticker_type': {'@type': 'stickerTypeRegular'},
      'offset': offset,
      'limit': 50,
    });
    _throwIfError(response);
    return parseTrendingSets(response);
  }

  @override
  Future<void> viewTrendingSets(List<int> setIds) async {
    if (setIds.isEmpty) {
      return;
    }
    _bridge.send({
      '@type': 'viewTrendingStickerSets',
      'sticker_set_ids': setIds,
    });
  }

  @override
  Future<void> setInstalled({
    required int setId,
    required bool installed,
  }) async {
    final response = await _bridge.request({
      '@type': 'changeStickerSet',
      'set_id': setId,
      'is_installed': installed,
      'is_archived': false,
    });
    _throwIfError(response);
  }

  Future<String?> _downloadThumbnail(int fileId) async {
    _bridge.send({
      '@type': 'downloadFile',
      'file_id': fileId,
      'priority': 16,
      'synchronous': false,
    });
    final completer = Completer<String?>();
    late final StreamSubscription<Map<String, dynamic>> subscription;
    subscription = _bridge.updates.listen((update) {
      if (update['@type'] != 'updateFile') {
        return;
      }
      final file = update['file'] as Map<String, dynamic>?;
      if (file == null || file['id'] != fileId) {
        return;
      }
      final local = file['local'] as Map<String, dynamic>?;
      if (local?['is_downloading_completed'] != true) {
        return;
      }
      final path = local?['path'] as String?;
      if (path == null || path.isEmpty) {
        return;
      }
      if (!completer.isCompleted) {
        completer.complete(path);
      }
      subscription.cancel();
    });
    try {
      return await completer.future.timeout(const Duration(seconds: 8));
    } on TimeoutException {
      return null;
    } finally {
      await subscription.cancel();
    }
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedStickerRepository implements StickerRepository {
  UnsupportedStickerRepository._();

  static UnsupportedStickerRepository? _instance;

  static UnsupportedStickerRepository instance() {
    return _instance ??= UnsupportedStickerRepository._();
  }

  @override
  Future<List<StickerSetSummary>> installedSets() async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<List<StickerItem>> stickersInSet(int setId) async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<TrendingSetsPage> trendingSets({int offset = 0}) async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<void> viewTrendingSets(List<int> setIds) async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<void> setInstalled({
    required int setId,
    required bool installed,
  }) async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<List<StickerItem>> recentStickers() async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<void> trackRecentSticker(int fileId) async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<List<StickerItem>> favoriteStickers() async {
    throw UnsupportedError('Stickers are not available here.');
  }

  @override
  Future<void> setFavorite({
    required int fileId,
    required bool favorite,
  }) async {
    throw UnsupportedError('Stickers are not available here.');
  }
}
