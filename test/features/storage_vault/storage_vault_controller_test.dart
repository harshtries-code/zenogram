import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/storage_vault/application/storage_vault_controller.dart';
import 'package:zenogram/features/storage_vault/data/storage_vault_repository.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';
import 'package:zenogram/features/storage_vault/domain/vault_transfer.dart';

void main() {
  test('storage vault controller filters entries and preserves selection state', () async {
    final repository = FakeStorageVaultRepository(
      entries: const [
        VaultEntry(
          id: 'image_1',
          title: 'Photo 1',
          kind: VaultEntryKind.image,
          sizeBytes: 100,
          dateSeconds: 1000,
          deleteMessageIds: [1],
        ),
        VaultEntry(
          id: 'doc_1',
          title: 'Report.pdf',
          kind: VaultEntryKind.document,
          sizeBytes: 250,
          dateSeconds: 900,
          deleteMessageIds: [2],
        ),
      ],
    );
    final controller = StorageVaultController(repository: repository);

    await controller.initialize();
    expect(controller.visibleEntries.length, 2);

    controller.setFilter(StorageVaultFilter.docs);
    expect(controller.visibleEntries.single.title, 'Report.pdf');

    controller.toggleSelection(repository.entries.first);
    expect(controller.selectionMode, isTrue);
    expect(controller.selectedEntries.single.id, 'image_1');

    await controller.deleteSelected();
    expect(repository.deletedEntryIds, ['image_1']);
    expect(controller.selectionMode, isFalse);
  });
}

class FakeStorageVaultRepository implements StorageVaultRepository {
  FakeStorageVaultRepository({
    required List<VaultEntry> entries,
  }) : _entries = entries;

  final StreamController<List<VaultEntry>> _entriesController =
      StreamController<List<VaultEntry>>.broadcast();
  final StreamController<List<VaultTransfer>> _transfersController =
      StreamController<List<VaultTransfer>>.broadcast();

  List<VaultEntry> _entries;
  final List<String> deletedEntryIds = [];

  @override
  List<VaultEntry> get currentEntries => _entries;

  List<VaultEntry> get entries => _entries;

  @override
  List<VaultTransfer> get currentTransfers => const [];

  @override
  bool get hasMoreHistory => false;

  @override
  Future<void> deleteEntries(List<VaultEntry> entries) async {
    deletedEntryIds.addAll(entries.map((entry) => entry.id));
    _entries = _entries.where((entry) => !deletedEntryIds.contains(entry.id)).toList(growable: false);
    _entriesController.add(_entries);
  }

  @override
  Future<VaultEntry> ensureEntryAvailable(VaultEntry entry) async => entry;

  @override
  Future<void> loadMore() async {}

  @override
  Future<void> refresh() async {
    _entriesController.add(_entries);
  }

  @override
  Future<String> restoreEntry(
    VaultEntry entry, {
    String? destinationDirectory,
  }) async {
    return destinationDirectory ?? entry.title;
  }

  @override
  Future<void> uploadFiles(List<String> filePaths) async {}

  @override
  Future<void> uploadFolder(String directoryPath) async {}

  @override
  Stream<List<VaultEntry>> watchEntries() async* {
    yield _entries;
    yield* _entriesController.stream;
  }

  @override
  Stream<List<VaultTransfer>> watchTransfers() => _transfersController.stream;
}
