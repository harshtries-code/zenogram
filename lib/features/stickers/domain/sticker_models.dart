import 'package:flutter/foundation.dart';

/// One installed sticker set.
@immutable
class StickerSetSummary {
  const StickerSetSummary({
    required this.id,
    required this.title,
    required this.name,
  });

  final int id;
  final String title;
  final String name;
}

/// One sendable sticker inside a set.
@immutable
class StickerItem {
  const StickerItem({
    required this.fileId,
    required this.emoji,
    required this.width,
    required this.height,
    required this.isAnimated,
    this.thumbnailFileId,
    this.thumbnailPath,
  });

  final int fileId;
  final String emoji;
  final int width;
  final int height;

  /// Animated (.tgs) and video stickers play after sending; the picker
  /// shows a placeholder tile because it cannot render them inline.
  final bool isAnimated;
  final int? thumbnailFileId;
  final String? thumbnailPath;

  StickerItem withThumbnailPath(String path) => StickerItem(
    fileId: fileId,
    emoji: emoji,
    width: width,
    height: height,
    isAnimated: isAnimated,
    thumbnailFileId: thumbnailFileId,
    thumbnailPath: path,
  );
}

/// One trending sticker set with its install state.
@immutable
class TrendingSetSummary {
  const TrendingSetSummary({
    required this.id,
    required this.title,
    required this.name,
    required this.stickerCount,
    required this.isInstalled,
  });

  final int id;
  final String title;
  final String name;
  final int stickerCount;
  final bool isInstalled;

  TrendingSetSummary toggled(bool installed) => TrendingSetSummary(
    id: id,
    title: title,
    name: name,
    stickerCount: stickerCount,
    isInstalled: installed,
  );
}

/// One page of trending sticker sets.
@immutable
class TrendingSetsPage {
  const TrendingSetsPage({required this.sets, required this.totalCount});

  final List<TrendingSetSummary> sets;
  final int totalCount;
}

/// Parses a `getTrendingStickerSets` response.
TrendingSetsPage parseTrendingSets(Map<String, dynamic>? response) {
  final sets = response?['sets'];
  final total = response?['total_count'] as int? ?? 0;
  if (sets is! List) {
    return TrendingSetsPage(sets: const [], totalCount: total);
  }
  final parsed = <TrendingSetSummary>[];
  for (final raw in sets.whereType<Map<String, dynamic>>()) {
    final id = raw['id'] as int?;
    if (id == null) {
      continue;
    }
    parsed.add(
      TrendingSetSummary(
        id: id,
        title: (raw['title'] as String?)?.trim() ?? '',
        name: (raw['name'] as String?)?.trim() ?? '',
        stickerCount: (raw['stickers'] as List?)?.length ?? 0,
        isInstalled: raw['is_installed'] as bool? ?? false,
      ),
    );
  }
  return TrendingSetsPage(sets: parsed, totalCount: total);
}

/// Parses a `getInstalledStickerSets` response.
List<StickerSetSummary> parseStickerSets(Map<String, dynamic>? response) {
  final sets = response?['sets'];
  if (sets is! List) {
    return const [];
  }
  final parsed = <StickerSetSummary>[];
  for (final raw in sets.whereType<Map<String, dynamic>>()) {
    final id = raw['id'] as int?;
    if (id == null) {
      continue;
    }
    parsed.add(
      StickerSetSummary(
        id: id,
        title: (raw['title'] as String?)?.trim() ?? '',
        name: (raw['name'] as String?)?.trim() ?? '',
      ),
    );
  }
  return parsed;
}

/// Parses a `getStickerSet` response into sendable items.
List<StickerItem> parseStickerSet(Map<String, dynamic>? response) {
  final stickers = response?['stickers'];
  if (stickers is! List) {
    return const [];
  }
  final parsed = <StickerItem>[];
  for (final raw in stickers.whereType<Map<String, dynamic>>()) {
    final file = raw['sticker'] as Map<String, dynamic>?;
    final fileId = file?['id'] as int?;
    if (fileId == null) {
      continue;
    }
    final format = raw['format'] as Map<String, dynamic>?;
    final formatType = format?['@type'] as String?;
    final thumbnail = raw['thumbnail'] as Map<String, dynamic>?;
    final thumbFile = thumbnail?['file'] as Map<String, dynamic>?;
    parsed.add(
      StickerItem(
        fileId: fileId,
        emoji: (raw['emoji'] as String?) ?? '',
        width: raw['width'] as int? ?? 0,
        height: raw['height'] as int? ?? 0,
        isAnimated: formatType != null && formatType != 'stickerFormatStatic',
        thumbnailFileId: thumbFile?['id'] as int?,
        thumbnailPath: _completedPath(thumbFile),
      ),
    );
  }
  return parsed;
}

String? _completedPath(Map<String, dynamic>? file) {
  final local = file?['local'] as Map<String, dynamic>?;
  final completed = local?['is_downloading_completed'] as bool? ?? false;
  final path = local?['path'] as String?;
  if (!completed || path == null || path.isEmpty) {
    return null;
  }
  return path;
}
