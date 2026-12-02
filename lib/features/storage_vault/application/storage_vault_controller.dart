import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/features/storage_vault/data/storage_vault_repository.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';
import 'package:zenogram/features/storage_vault/domain/vault_transfer.dart';

enum StorageVaultFilter {
  all('All'),
  photos('Photos'),
  videos('Videos'),
  docs('Docs'),
  audio('Audio');

  const StorageVaultFilter(this.label);

  final String label;
}

class StorageVaultController extends ChangeNotifier {
  StorageVaultController({required StorageVaultRepository repository})
    : _repository = repository;

  factory StorageVaultController.instance() {
    return _instance ??= StorageVaultController(
      repository: TelegramStorageVaultRepository.instance(),
    );
  }

  static StorageVaultController? _instance;

  final StorageVaultRepository _repository;

  StreamSubscription<List<VaultEntry>>? _entriesSubscription;
  StreamSubscription<List<VaultTransfer>>? _transfersSubscription;

  List<VaultEntry> _entries = const [];
  List<VaultTransfer> _transfers = const [];
  StorageVaultFilter _filter = StorageVaultFilter.all;
  String _query = '';
  final Set<String> _selectedIds = <String>{};
  bool _initialized = false;
  bool _loading = false;
  bool _loadingMore = false;
  String? _lastError;

  List<VaultEntry> get entries => _entries;
  List<VaultTransfer> get transfers => _transfers;
  StorageVaultFilter get filter => _filter;
  String get query => _query;
  bool get initialized => _initialized;
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get selectionMode => _selectedIds.isNotEmpty;
  bool get hasMoreHistory => _repository.hasMoreHistory;
  bool get hasLargeActiveTransfer => _transfers.any(
    (transfer) =>
        (transfer.status == VaultTransferStatus.running ||
            transfer.status == VaultTransferStatus.preparing) &&
        transfer.totalBytes >= 100 * 1024 * 1024,
  );
  String? get lastError => _lastError;

  List<VaultEntry> get visibleEntries => _entries
      .where(_matchesFilter)
      .where(_matchesQuery)
      .toList(growable: false);

  void setQuery(String query) {
    final normalized = query.trim();
    if (normalized == _query) {
      return;
    }
    _query = normalized;
    notifyListeners();
  }

  List<VaultEntry> get selectedEntries => _selectedIds.isEmpty
      ? const []
      : _entries
            .where((entry) => _selectedIds.contains(entry.id))
            .toList(growable: false);

  bool isSelected(VaultEntry entry) => _selectedIds.contains(entry.id);

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _entriesSubscription = _repository.watchEntries().listen((entries) {
      _entries = entries;
      _selectedIds.removeWhere(
        (id) => !_entries.any((entry) => entry.id == id),
      );
      _lastError = null;
      notifyListeners();
    }, onError: _captureError);

    _transfersSubscription = _repository.watchTransfers().listen((transfers) {
      _transfers = transfers;
      notifyListeners();
    }, onError: _captureError);

    _initialized = true;
    await refresh();
  }

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.refresh();
    } catch (error) {
      _captureError(error);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_repository.hasMoreHistory) {
      return;
    }
    _loadingMore = true;
    notifyListeners();
    try {
      await _repository.loadMore();
    } catch (error) {
      _captureError(error);
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  void setFilter(StorageVaultFilter filter) {
    if (_filter == filter) {
      return;
    }
    _filter = filter;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedIds.isEmpty) {
      return;
    }
    _selectedIds.clear();
    notifyListeners();
  }

  void toggleSelection(VaultEntry entry) {
    if (_selectedIds.contains(entry.id)) {
      _selectedIds.remove(entry.id);
    } else {
      _selectedIds.add(entry.id);
    }
    notifyListeners();
  }

  void selectAll(Iterable<VaultEntry> entries) {
    final ids = entries.map((entry) => entry.id);
    final everySelected = ids.every(_selectedIds.contains);
    if (everySelected) {
      _selectedIds.removeAll(ids);
    } else {
      _selectedIds.addAll(ids);
    }
    notifyListeners();
  }

  Future<void> uploadFiles(List<String> filePaths) async {
    try {
      await _repository.uploadFiles(filePaths);
      _lastError = null;
      notifyListeners();
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  Future<void> uploadFolder(String directoryPath) async {
    try {
      await _repository.uploadFolder(directoryPath);
      _lastError = null;
      notifyListeners();
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  Future<VaultEntry> ensureEntryAvailable(VaultEntry entry) async {
    try {
      final updated = await _repository.ensureEntryAvailable(entry);
      _lastError = null;
      notifyListeners();
      return updated;
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  Future<String> restoreEntry(
    VaultEntry entry, {
    String? destinationDirectory,
  }) async {
    try {
      final outputPath = await _repository.restoreEntry(
        entry,
        destinationDirectory: destinationDirectory,
      );
      _lastError = null;
      notifyListeners();
      return outputPath;
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  Future<void> downloadSelected({String? destinationDirectory}) async {
    final entries = selectedEntries;
    if (entries.isEmpty) {
      return;
    }
    for (final entry in entries) {
      await restoreEntry(entry, destinationDirectory: destinationDirectory);
    }
    clearSelection();
  }

  Future<void> deleteSelected() async {
    final entries = selectedEntries;
    if (entries.isEmpty) {
      return;
    }
    try {
      await _repository.deleteEntries(entries);
      _selectedIds.clear();
      _lastError = null;
      notifyListeners();
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  /// Renames the single selected entry. No-op unless exactly one is
  /// selected; ids survive renames so the selection is kept.
  Future<void> renameSelected(String title) async {
    final entries = selectedEntries;
    if (entries.length != 1) {
      return;
    }
    try {
      await _repository.renameEntry(entryId: entries.single.id, title: title);
      _lastError = null;
      notifyListeners();
    } catch (error) {
      _captureError(error);
      rethrow;
    }
  }

  @override
  void dispose() {
    _entriesSubscription?.cancel();
    _transfersSubscription?.cancel();
    super.dispose();
  }

  bool _matchesFilter(VaultEntry entry) {
    return switch (_filter) {
      StorageVaultFilter.all => true,
      StorageVaultFilter.photos =>
        entry.kind == VaultEntryKind.image || entry.isFolder,
      StorageVaultFilter.videos =>
        entry.kind == VaultEntryKind.video || entry.isFolder,
      StorageVaultFilter.docs => entry.kind == VaultEntryKind.document,
      StorageVaultFilter.audio => entry.kind == VaultEntryKind.audio,
    };
  }

  bool _matchesQuery(VaultEntry entry) {
    return vaultEntryMatchesQuery(entry, _query);
  }

  void _captureError(Object error) {
    _lastError = presentableError(error);
    notifyListeners();
  }
}
