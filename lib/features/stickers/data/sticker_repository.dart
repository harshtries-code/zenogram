import 'package:zenogram/features/stickers/domain/sticker_models.dart';

abstract class StickerRepository {
  Future<List<StickerSetSummary>> installedSets();
  Future<List<StickerItem>> stickersInSet(int setId);
  Future<TrendingSetsPage> trendingSets({int offset});
  Future<void> viewTrendingSets(List<int> setIds);
  Future<void> setInstalled({required int setId, required bool installed});
  Future<List<StickerItem>> recentStickers();
  Future<void> trackRecentSticker(int fileId);
  Future<List<StickerItem>> favoriteStickers();
  Future<void> setFavorite({required int fileId, required bool favorite});
}
