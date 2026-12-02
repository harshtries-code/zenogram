import 'package:flutter/foundation.dart';
import 'package:zenogram/features/stickers/data/sticker_repository.dart';
import 'package:zenogram/features/stickers/data/telegram_sticker_repository.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';

/// Browsing state for one sticker picker session.
class StickerPickerController extends ChangeNotifier {
  StickerPickerController({required StickerRepository repository})
    : _repository = repository;

  factory StickerPickerController.create() {
    return StickerPickerController(
      repository: TelegramStickerRepository.instance(),
    );
  }

  final StickerRepository _repository;

  List<StickerSetSummary> _sets = const [];
  int? _selectedSetId;
  List<StickerItem> _stickers = const [];
  List<StickerItem> _recents = const [];
  bool _showingRecents = false;
  List<StickerItem> _favorites = const [];
  bool _showingFavorites = false;
  bool _loadingSets = false;
  bool _loadingStickers = false;
  String? _lastError;
  List<TrendingSetSummary> _trending = const [];
  int _trendingTotal = 0;
  bool _loadingTrending = false;
  bool _changingInstall = false;
  String? _trendingError;

  List<StickerSetSummary> get sets => _sets;
  int? get selectedSetId => _selectedSetId;
  List<StickerItem> get stickers => _stickers;
  List<StickerItem> get recents => _recents;
  bool get showingRecents => _showingRecents;
  List<StickerItem> get favorites => _favorites;
  bool get showingFavorites => _showingFavorites;

  bool isFavorite(int fileId) =>
      _favorites.any((sticker) => sticker.fileId == fileId);
  bool get isLoadingSets => _loadingSets;
  bool get isLoadingStickers => _loadingStickers;
  String? get lastError => _lastError;
  List<TrendingSetSummary> get trending => _trending;
  int get trendingTotal => _trendingTotal;
  bool get isLoadingTrending => _loadingTrending;
  bool get isChangingInstall => _changingInstall;
  String? get trendingError => _trendingError;

  Future<void> loadSets() async {
    _loadingSets = true;
    _lastError = null;
    notifyListeners();
    try {
      _sets = await _repository.installedSets();
      try {
        _recents = await _repository.recentStickers();
      } catch (_) {
        // Recents are an enhancement; the picker works without them.
        _recents = const [];
      }
      try {
        _favorites = await _repository.favoriteStickers();
      } catch (_) {
        _favorites = const [];
      }
      if (_recents.isNotEmpty) {
        showRecents();
      } else if (_sets.isNotEmpty) {
        await selectSet(_sets.first.id);
      }
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loadingSets = false;
      notifyListeners();
    }
  }

  /// Shows the cached recent stickers without a server round-trip.
  void showRecents() {
    _showingRecents = true;
    _showingFavorites = false;
    _selectedSetId = null;
    _stickers = _recents;
    _lastError = null;
    notifyListeners();
  }

  /// Shows the cached favorite stickers without a server round-trip.
  void showFavorites() {
    _showingFavorites = true;
    _showingRecents = false;
    _selectedSetId = null;
    _stickers = _favorites;
    _lastError = null;
    notifyListeners();
  }

  /// Toggles the favorite state of [sticker] and refreshes the cache.
  Future<void> toggleFavorite(StickerItem sticker) async {
    try {
      await _repository.setFavorite(
        fileId: sticker.fileId,
        favorite: !isFavorite(sticker.fileId),
      );
      _favorites = await _repository.favoriteStickers();
      if (_showingFavorites) {
        _stickers = _favorites;
      }
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
    }
    notifyListeners();
  }

  Future<void> selectSet(int setId) async {
    _selectedSetId = setId;
    _showingRecents = false;
    _showingFavorites = false;
    _loadingStickers = true;
    _lastError = null;
    notifyListeners();
    try {
      _stickers = await _repository.stickersInSet(setId);
    } catch (error) {
      _lastError = error.toString();
      _stickers = const [];
    } finally {
      _loadingStickers = false;
      notifyListeners();
    }
  }

  Future<void> loadTrending() async {
    _loadingTrending = true;
    _trendingError = null;
    notifyListeners();
    try {
      final page = await _repository.trendingSets(offset: 0);
      _trending = page.sets;
      _trendingTotal = page.totalCount;
      await _repository.viewTrendingSets([for (final set in page.sets) set.id]);
    } catch (error) {
      _trendingError = error.toString();
    } finally {
      _loadingTrending = false;
      notifyListeners();
    }
  }

  /// Installs or removes a trending set, then refreshes installed sets.
  Future<void> toggleTrendingInstall(TrendingSetSummary set) async {
    await _changeInstall(setId: set.id, installed: !set.isInstalled);
    if (_trendingError != null) {
      return;
    }
    _trending = [
      for (final entry in _trending)
        entry.id == set.id ? entry.toggled(!set.isInstalled) : entry,
    ];
    notifyListeners();
  }

  /// Removes an installed set from the picker.
  Future<void> removeInstalledSet(int setId) async {
    await _changeInstall(setId: setId, installed: false);
  }

  Future<void> _changeInstall({
    required int setId,
    required bool installed,
  }) async {
    if (_changingInstall) {
      return;
    }
    _changingInstall = true;
    _trendingError = null;
    notifyListeners();
    try {
      await _repository.setInstalled(setId: setId, installed: installed);
      _sets = await _repository.installedSets();
      if (_selectedSetId != null &&
          _sets.every((set) => set.id != _selectedSetId)) {
        _selectedSetId = _sets.isEmpty ? null : _sets.first.id;
        _stickers = _selectedSetId == null
            ? const []
            : await _repository.stickersInSet(_selectedSetId!);
      }
    } catch (error) {
      _trendingError = error.toString();
    } finally {
      _changingInstall = false;
      notifyListeners();
    }
  }
}
