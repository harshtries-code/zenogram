import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/storage_vault/data/vault_manifest_codec.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';
import 'package:zenogram/features/storage_vault/domain/vault_transfer.dart';

abstract class StorageVaultRepository {
  List<VaultEntry> get currentEntries;
  List<VaultTransfer> get currentTransfers;
  bool get hasMoreHistory;

  Stream<List<VaultEntry>> watchEntries();
  Stream<List<VaultTransfer>> watchTransfers();

  Future<void> refresh();
  Future<void> loadMore();
  Future<void> uploadFiles(List<String> filePaths);
  Future<void> uploadFolder(String directoryPath);
  Future<VaultEntry> ensureEntryAvailable(VaultEntry entry);
  Future<String> restoreEntry(
    VaultEntry entry, {
    String? destinationDirectory,
  });
  Future<void> deleteEntries(List<VaultEntry> entries);
}

class TelegramStorageVaultRepository implements StorageVaultRepository {
  TelegramStorageVaultRepository._({required TdlibBridge bridge}) : _bridge = bridge {
    _updatesSubscription = _bridge.updates.listen(_handleUpdate);
    TelegramServiceLocator.instance.runtime.addListener(_handleRuntimeChanged);
  }

  static TelegramStorageVaultRepository? _instance;

  static StorageVaultRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedStorageVaultRepository.instance();
    }
    return _instance ??= TelegramStorageVaultRepository._(bridge: bridge);
  }

  static const int _historyPageSize = 120;
  static const int _directUploadLimitBytes = 1900 * 1024 * 1024;
  static const int _chunkSizeBytes = 256 * 1024 * 1024;
  static const int _streamBufferBytes = 1024 * 1024;
  static const String _chunkFilePrefix = '.zenogram_chunk_';

  final TdlibBridge _bridge;
  final StreamController<List<VaultEntry>> _entriesController =
      StreamController<List<VaultEntry>>.broadcast();
  final StreamController<List<VaultTransfer>> _transfersController =
      StreamController<List<VaultTransfer>>.broadcast();

  final Map<int, Map<String, dynamic>> _rootMessagesById = {};
  final Map<int, _PendingMessageSend> _pendingSends = {};
  final Map<int, _TrackedFileTransfer> _trackedFileTransfers = {};

  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;
  Timer? _refreshDebounce;

  List<VaultEntry> _entries = const [];
  List<VaultTransfer> _transfers = const [];
  int? _savedMessagesChatId;
  int? _oldestLoadedMessageId;
  bool _hasMoreHistory = true;
  bool _refreshInFlight = false;
  bool _autoRefreshSuspended = false;
  int _nextTransferId = 0;

  @override
  List<VaultEntry> get currentEntries => _entries;

  @override
  List<VaultTransfer> get currentTransfers => _transfers;

  @override
  bool get hasMoreHistory => _hasMoreHistory;

  @override
  Stream<List<VaultEntry>> watchEntries() async* {
    yield _entries;
    yield* _entriesController.stream;
  }

  @override
  Stream<List<VaultTransfer>> watchTransfers() async* {
    yield _transfers;
    yield* _transfersController.stream;
  }

  @override
  Future<void> refresh() async {
    if (_refreshInFlight) {
      return;
    }

    _refreshInFlight = true;
    try {
      final chatId = await _ensureSavedMessagesChatId();
      final response = await _bridge.request({
        '@type': 'getChatHistory',
        'chat_id': chatId,
        'from_message_id': 0,
        'offset': 0,
        'limit': _historyPageSize,
        'only_local': false,
      });
      _throwIfError(response);

      _rootMessagesById
        ..clear()
        ..addAll(_messagesById(response['messages'] as List<dynamic>?));

      _oldestLoadedMessageId = _lowestMessageId(_rootMessagesById.values);
      _hasMoreHistory = _rootMessagesById.length >= _historyPageSize;
      _rebuildEntries();
    } finally {
      _refreshInFlight = false;
    }
  }

  @override
  Future<void> loadMore() async {
    final oldestMessageId = _oldestLoadedMessageId;
    if (!_hasMoreHistory || oldestMessageId == null || _refreshInFlight) {
      return;
    }

    final chatId = await _ensureSavedMessagesChatId();
    final response = await _bridge.request({
      '@type': 'getChatHistory',
      'chat_id': chatId,
      'from_message_id': oldestMessageId,
      'offset': 0,
      'limit': _historyPageSize,
      'only_local': false,
    });
    _throwIfError(response);

    final nextMessages = _messagesById(response['messages'] as List<dynamic>?);
    if (nextMessages.isEmpty) {
      _hasMoreHistory = false;
      return;
    }

    _rootMessagesById.addAll(nextMessages);
    _oldestLoadedMessageId = _lowestMessageId(_rootMessagesById.values);
    _hasMoreHistory = nextMessages.length >= _historyPageSize;
    _rebuildEntries();
  }

  @override
  Future<void> uploadFiles(List<String> filePaths) async {
    final chatId = await _ensureSavedMessagesChatId();
    _autoRefreshSuspended = true;
    try {
      for (final path in filePaths) {
        final file = File(path);
        if (!file.existsSync()) {
          continue;
        }
        final sizeBytes = await file.length();
        final transferId = _beginTransfer(
          kind: VaultTransferKind.upload,
          label: p.basename(path),
          totalBytes: sizeBytes,
          detail: 'Preparing upload',
        );
        try {
          final uploaded = await _uploadStandaloneFile(
            chatId: chatId,
            sourceFile: file,
            transferId: transferId,
          );
          _completeTransfer(
            transferId,
            completedBytes: sizeBytes,
            detail: 'Uploaded ${uploaded.title}',
          );
        } catch (error) {
          _failTransfer(transferId, error.toString());
          rethrow;
        }
      }
    } finally {
      _autoRefreshSuspended = false;
      await refresh();
    }
  }

  @override
  Future<void> uploadFolder(String directoryPath) async {
    final directory = Directory(directoryPath);
    if (!directory.existsSync()) {
      throw StateError('Folder does not exist: $directoryPath');
    }

    final files = await _listFiles(directory);
    final totalBytes = await _totalSize(files);
    final transferId = _beginTransfer(
      kind: VaultTransferKind.upload,
      label: p.basename(directory.path),
      totalBytes: totalBytes,
      detail: 'Preparing folder',
    );
    final chatId = await _ensureSavedMessagesChatId();

    _autoRefreshSuspended = true;
    try {
      var committedBytes = 0;
      final flatChildren = <VaultEntry>[];
      for (final file in files) {
        final relativePath = p.relative(file.path, from: directory.path);
        final child = await _uploadFileForFolder(
          chatId: chatId,
          sourceFile: file,
          relativePath: relativePath,
          transferId: transferId,
          totalTransferBytes: totalBytes,
          committedBytes: committedBytes,
        );
        flatChildren.add(child);
        committedBytes += child.sizeBytes;
      }

      final manifestChildren = _buildFolderChildren(flatChildren);
      final manifestMessage = await _sendMessageAndAwaitFinal(
        chatId: chatId,
        inputMessageContent: _textInputContent(
          VaultManifestCodec.encodeFolderManifest(
            manifestId: _newManifestId(),
            title: p.basename(directory.path),
            dateSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            children: manifestChildren,
          ),
        ),
      );
      final manifestEntry = _decodeManifestMessage(manifestMessage);
      if (manifestEntry == null) {
        throw StateError('Folder manifest was not created correctly.');
      }

      _completeTransfer(
        transferId,
        completedBytes: totalBytes,
        detail: 'Uploaded ${manifestEntry.entry.title}',
      );
    } catch (error) {
      _failTransfer(transferId, error.toString());
      rethrow;
    } finally {
      _autoRefreshSuspended = false;
      await refresh();
    }
  }

  @override
  Future<VaultEntry> ensureEntryAvailable(VaultEntry entry) async {
    if (entry.isFolder) {
      throw StateError('Folders cannot be opened as a single file.');
    }
    if (entry.localPath != null && File(entry.localPath!).existsSync()) {
      return entry;
    }

    if (entry.isChunked) {
      final tempDirectory = await getTemporaryDirectory();
      final targetPath = p.join(
        tempDirectory.path,
        'zenogram_vault',
        _safeFileName(entry.title),
      );
      final transferId = _beginTransfer(
        kind: VaultTransferKind.download,
        label: entry.title,
        totalBytes: entry.sizeBytes,
        detail: 'Downloading',
      );
      try {
        await _restoreChunkedEntry(
          entry,
          outputPath: targetPath,
          transferId: transferId,
        );
        final updated = entry.copyWith(localPath: targetPath);
        _replaceEntry(updated);
        _completeTransfer(
          transferId,
          completedBytes: entry.sizeBytes,
          detail: 'Ready',
        );
        return updated;
      } catch (error) {
        _failTransfer(transferId, error.toString());
        rethrow;
      }
    }

    final resolved = await _resolveDirectEntry(entry);
    if (resolved.localPath != null && File(resolved.localPath!).existsSync()) {
      _replaceEntry(resolved);
      return resolved;
    }

    final transferId = _beginTransfer(
      kind: VaultTransferKind.download,
      label: resolved.title,
      totalBytes: resolved.sizeBytes,
      detail: 'Downloading',
    );
    try {
      final localPath = await _downloadTelegramFile(
        fileId: resolved.fileId!,
        transferId: transferId,
        baseBytes: 0,
        segmentBytes: resolved.sizeBytes,
        totalTransferBytes: resolved.sizeBytes,
      );
      final updated = resolved.copyWith(localPath: localPath);
      _replaceEntry(updated);
      _completeTransfer(
        transferId,
        completedBytes: resolved.sizeBytes,
        detail: 'Ready',
      );
      return updated;
    } catch (error) {
      _failTransfer(transferId, error.toString());
      rethrow;
    }
  }

  @override
  Future<String> restoreEntry(
    VaultEntry entry, {
    String? destinationDirectory,
  }) async {
    final rootDirectory =
        destinationDirectory ?? await _defaultExportDirectoryPath();
    final transferId = _beginTransfer(
      kind: VaultTransferKind.download,
      label: entry.title,
      totalBytes: entry.sizeBytes,
      detail: entry.isFolder ? 'Restoring folder' : 'Saving file',
    );
    try {
      final outputPath = await _restoreEntryToDirectory(
        entry: entry,
        rootDirectory: rootDirectory,
        transferId: transferId,
      );
      _completeTransfer(
        transferId,
        completedBytes: entry.sizeBytes,
        detail: 'Saved to $outputPath',
      );
      return outputPath;
    } catch (error) {
      _failTransfer(transferId, error.toString());
      rethrow;
    }
  }

  @override
  Future<void> deleteEntries(List<VaultEntry> entries) async {
    final chatId = await _ensureSavedMessagesChatId();
    final messageIds = entries
        .expand((entry) => entry.deleteMessageIds)
        .whereType<int>()
        .toSet()
        .toList(growable: false);
    if (messageIds.isEmpty) {
      return;
    }

    _autoRefreshSuspended = true;
    try {
      final response = await _bridge.request({
        '@type': 'deleteMessages',
        'chat_id': chatId,
        'message_ids': messageIds,
        'revoke': true,
      });
      _throwIfError(response);
    } finally {
      _autoRefreshSuspended = false;
      await refresh();
    }
  }

  Future<VaultEntry> _uploadStandaloneFile({
    required int chatId,
    required File sourceFile,
    required String transferId,
  }) async {
    final sizeBytes = await sourceFile.length();
    if (sizeBytes > _directUploadLimitBytes) {
      return _uploadChunkedFile(
        chatId: chatId,
        sourceFile: sourceFile,
        relativePath: null,
        transferId: transferId,
        totalTransferBytes: sizeBytes,
        committedBytes: 0,
      );
    }

    final finalMessage = await _sendMessageAndAwaitFinal(
      chatId: chatId,
      inputMessageContent: _inputMessageContentForPath(sourceFile.path),
      transferId: transferId,
      baseTransferBytes: 0,
      segmentBytes: sizeBytes,
      totalTransferBytes: sizeBytes,
    );
    final entry = _directEntryFromMessage(finalMessage);
    if (entry == null) {
      throw StateError('Uploaded file did not resolve into a vault entry.');
    }
    return entry;
  }

  Future<VaultEntry> _uploadFileForFolder({
    required int chatId,
    required File sourceFile,
    required String relativePath,
    required String transferId,
    required int totalTransferBytes,
    required int committedBytes,
  }) async {
    final sizeBytes = await sourceFile.length();
    if (sizeBytes > _directUploadLimitBytes) {
      return _uploadChunkedFile(
        chatId: chatId,
        sourceFile: sourceFile,
        relativePath: relativePath,
        transferId: transferId,
        totalTransferBytes: totalTransferBytes,
        committedBytes: committedBytes,
      );
    }

    final finalMessage = await _sendMessageAndAwaitFinal(
      chatId: chatId,
      inputMessageContent: _inputMessageContentForPath(sourceFile.path),
      transferId: transferId,
      baseTransferBytes: committedBytes,
      segmentBytes: sizeBytes,
      totalTransferBytes: totalTransferBytes,
    );
    final entry = _directEntryFromMessage(finalMessage);
    if (entry == null) {
      throw StateError('Folder file upload did not resolve into a vault entry.');
    }
    return entry.copyWith(
      id: 'folder_child_${relativePath.replaceAll('\\', '/')}',
      relativePath: relativePath.replaceAll('\\', '/'),
      localPath: sourceFile.path,
    );
  }

  Future<VaultEntry> _uploadChunkedFile({
    required int chatId,
    required File sourceFile,
    required String? relativePath,
    required String transferId,
    required int totalTransferBytes,
    required int committedBytes,
  }) async {
    final manifestId = _newManifestId();
    final sizeBytes = await sourceFile.length();
    final chunkMessageIds = <int>[];
    var uploadedBytes = committedBytes;
    final input = await sourceFile.open();
    final tempDirectory = await getTemporaryDirectory();

    try {
      var remaining = sizeBytes;
      var chunkIndex = 0;
      while (remaining > 0) {
        final chunkLength = math.min(_chunkSizeBytes, remaining).toInt();
        final chunkFile = File(
          p.join(
            tempDirectory.path,
            '$_chunkFilePrefix${manifestId}_$chunkIndex.part',
          ),
        );
        await chunkFile.parent.create(recursive: true);
        await _writeChunk(
          input: input,
          output: chunkFile,
          length: chunkLength,
        );
        final finalChunkMessage = await _sendMessageAndAwaitFinal(
          chatId: chatId,
          inputMessageContent: _documentInputContent(chunkFile.path),
          transferId: transferId,
          baseTransferBytes: uploadedBytes,
          segmentBytes: chunkLength,
          totalTransferBytes: totalTransferBytes,
        );
        final chunkMessageId = finalChunkMessage['id'] as int?;
        if (chunkMessageId == null) {
          throw StateError('Chunk upload completed without a final message id.');
        }
        chunkMessageIds.add(chunkMessageId);
        uploadedBytes += chunkLength;
        remaining -= chunkLength;
        chunkIndex += 1;
        if (await chunkFile.exists()) {
          await chunkFile.delete();
        }
      }
    } finally {
      await input.close();
    }

    final manifestMessage = await _sendMessageAndAwaitFinal(
      chatId: chatId,
      inputMessageContent: _textInputContent(
        VaultManifestCodec.encodeFileManifest(
          manifestId: manifestId,
          title: p.basename(sourceFile.path),
          kind: _kindForPath(sourceFile.path),
          sizeBytes: sizeBytes,
          dateSeconds: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          chunkMessageIds: chunkMessageIds,
        ),
      ),
    );
    final manifestEntry = _decodeManifestMessage(manifestMessage);
    if (manifestEntry == null) {
      throw StateError('Chunked file manifest was not created correctly.');
    }
    return manifestEntry.entry.copyWith(relativePath: relativePath);
  }

  Future<void> _writeChunk({
    required RandomAccessFile input,
    required File output,
    required int length,
  }) async {
    final sink = output.openWrite();
    try {
      var remaining = length;
      while (remaining > 0) {
        final block = await input.read(math.min(_streamBufferBytes, remaining));
        if (block.isEmpty) {
          throw StateError('Unexpected end of file while creating a chunk.');
        }
        sink.add(block);
        remaining -= block.length;
      }
    } finally {
      await sink.close();
    }
  }

  Future<VaultEntry> _resolveDirectEntry(VaultEntry entry) async {
    if (entry.fileId != null) {
      return entry;
    }

    final messageId = entry.messageId;
    if (messageId == null) {
      throw StateError('Vault entry does not reference a direct Telegram message.');
    }

    final chatId = await _ensureSavedMessagesChatId();
    final response = await _bridge.request({
      '@type': 'getMessage',
      'chat_id': chatId,
      'message_id': messageId,
    });
    _throwIfError(response);
    final resolved = _directEntryFromMessage(response);
    if (resolved == null) {
      throw StateError('Message $messageId is no longer a supported vault item.');
    }
    return resolved.copyWith(
      id: entry.id,
      relativePath: entry.relativePath,
      deleteMessageIds: entry.deleteMessageIds,
    );
  }

  Future<String> _downloadTelegramFile({
    required int fileId,
    required String transferId,
    required int baseBytes,
    required int segmentBytes,
    required int totalTransferBytes,
  }) async {
    final completer = Completer<String>();
    _trackedFileTransfers[fileId] = _TrackedFileTransfer(
      transferId: transferId,
      kind: VaultTransferKind.download,
      baseBytes: baseBytes,
      segmentBytes: segmentBytes,
      totalTransferBytes: totalTransferBytes,
      downloadCompleter: completer,
    );
    _updateTransfer(
      transferId,
      status: VaultTransferStatus.running,
      completedBytes: baseBytes,
      totalBytes: totalTransferBytes,
      detail: 'Downloading',
    );
    _bridge.send({
      '@type': 'downloadFile',
      'file_id': fileId,
      'priority': 20,
      'synchronous': false,
    });
    return completer.future.timeout(
      const Duration(minutes: 20),
      onTimeout: () {
        _trackedFileTransfers.remove(fileId);
        throw TimeoutException('Timed out while downloading file $fileId.');
      },
    );
  }

  Future<Map<String, dynamic>> _sendMessageAndAwaitFinal({
    required int chatId,
    required Map<String, dynamic> inputMessageContent,
    String? transferId,
    int baseTransferBytes = 0,
    int segmentBytes = 0,
    int totalTransferBytes = 0,
  }) async {
    final response = await _bridge.request({
      '@type': 'sendMessage',
      'chat_id': chatId,
      'message_thread_id': 0,
      'reply_to': null,
      'options': null,
      'reply_markup': null,
      'input_message_content': inputMessageContent,
    }, timeout: const Duration(minutes: 20));
    _throwIfError(response);

    final pendingMessageId = response['id'] as int?;
    final fileId = _primaryFileIdFromMessage(response);

    if (transferId != null && fileId != null && segmentBytes > 0) {
      _trackedFileTransfers[fileId] = _TrackedFileTransfer(
        transferId: transferId,
        kind: VaultTransferKind.upload,
        baseBytes: baseTransferBytes,
        segmentBytes: segmentBytes,
        totalTransferBytes: totalTransferBytes,
      );
      _updateTransfer(
        transferId,
        status: VaultTransferStatus.running,
        completedBytes: baseTransferBytes,
        totalBytes: totalTransferBytes,
        detail: 'Uploading',
      );
    }

    if (pendingMessageId == null || pendingMessageId > 0) {
      if (transferId != null && segmentBytes > 0) {
        _updateTransfer(
          transferId,
          status: baseTransferBytes + segmentBytes >= totalTransferBytes
              ? VaultTransferStatus.completed
              : VaultTransferStatus.running,
          completedBytes: baseTransferBytes + segmentBytes,
          totalBytes: totalTransferBytes,
        );
      }
      return response;
    }

    final completer = Completer<Map<String, dynamic>>();
    _pendingSends[pendingMessageId] = _PendingMessageSend(
      completer: completer,
      transferId: transferId,
      fileId: fileId,
      completedBytesOnSuccess: baseTransferBytes + segmentBytes,
      totalTransferBytes: totalTransferBytes,
    );
    return completer.future.timeout(
      const Duration(minutes: 20),
      onTimeout: () {
        _pendingSends.remove(pendingMessageId);
        throw TimeoutException('Timed out while waiting for Telegram to send a message.');
      },
    );
  }

  Future<String> _restoreEntryToDirectory({
    required VaultEntry entry,
    required String rootDirectory,
    required String transferId,
  }) async {
    if (entry.isFolder) {
      final folderRoot = Directory(
        p.join(rootDirectory, _safeFileName(entry.title)),
      );
      await folderRoot.create(recursive: true);
      for (final child in entry.children) {
        await _restoreFolderChild(
          child,
          folderRootPath: folderRoot.path,
          transferId: transferId,
          totalTransferBytes: entry.sizeBytes,
          completedBytes: 0,
        );
      }
      return folderRoot.path;
    }

    final outputPath = p.join(rootDirectory, _relativeOutputPath(entry));
    await Directory(p.dirname(outputPath)).create(recursive: true);
    if (entry.isChunked) {
      await _restoreChunkedEntry(
        entry,
        outputPath: outputPath,
        transferId: transferId,
      );
      return outputPath;
    }

    final resolved = await _resolveDirectEntry(entry);
    final localPath = resolved.localPath ??
        await _downloadTelegramFile(
          fileId: resolved.fileId!,
          transferId: transferId,
          baseBytes: 0,
          segmentBytes: resolved.sizeBytes,
          totalTransferBytes: resolved.sizeBytes,
        );
    await File(localPath).copy(outputPath);
    _replaceEntry(resolved.copyWith(localPath: localPath));
    return outputPath;
  }

  Future<void> _restoreFolderChild(
    VaultEntry entry, {
    required String folderRootPath,
    required String transferId,
    required int totalTransferBytes,
    required int completedBytes,
  }) async {
    if (entry.isFolder) {
      for (final child in entry.children) {
        await _restoreFolderChild(
          child,
          folderRootPath: folderRootPath,
          transferId: transferId,
          totalTransferBytes: totalTransferBytes,
          completedBytes: completedBytes,
        );
      }
      return;
    }

    final outputPath = p.join(folderRootPath, _relativeOutputPath(entry));
    await Directory(p.dirname(outputPath)).create(recursive: true);
    if (entry.isChunked) {
      await _restoreChunkedEntry(
        entry,
        outputPath: outputPath,
        transferId: transferId,
      );
      return;
    }

    final resolved = await _resolveDirectEntry(entry);
    final localPath = resolved.localPath ??
        await _downloadTelegramFile(
          fileId: resolved.fileId!,
          transferId: transferId,
          baseBytes: completedBytes,
          segmentBytes: resolved.sizeBytes,
          totalTransferBytes: totalTransferBytes,
        );
    await File(localPath).copy(outputPath);
  }

  Future<void> _restoreChunkedEntry(
    VaultEntry entry, {
    required String outputPath,
    required String transferId,
  }) async {
    final chatId = await _ensureSavedMessagesChatId();
    final messages = await _loadMessages(chatId, entry.chunkMessageIds);
    final messagesById = <int, Map<String, dynamic>>{
      for (final message in messages)
        if (message['id'] is int) message['id'] as int: message,
    };

    await Directory(p.dirname(outputPath)).create(recursive: true);
    final sink = File(outputPath).openWrite();
    try {
      var completedBytes = 0;
      for (final chunkMessageId in entry.chunkMessageIds) {
        final rawMessage = messagesById[chunkMessageId];
        if (rawMessage == null) {
          throw StateError('Chunk message $chunkMessageId was not found.');
        }
        final chunkEntry = _directEntryFromMessage(rawMessage);
        if (chunkEntry == null || chunkEntry.fileId == null) {
          throw StateError('Chunk message $chunkMessageId is not a downloadable file.');
        }
        final localPath = chunkEntry.localPath ??
            await _downloadTelegramFile(
              fileId: chunkEntry.fileId!,
              transferId: transferId,
              baseBytes: completedBytes,
              segmentBytes: chunkEntry.sizeBytes,
              totalTransferBytes: entry.sizeBytes,
            );
        await for (final chunk in File(localPath).openRead()) {
          sink.add(chunk);
        }
        completedBytes += chunkEntry.sizeBytes;
        _updateTransfer(
          transferId,
          status: VaultTransferStatus.running,
          completedBytes: math.min(completedBytes, entry.sizeBytes),
          totalBytes: entry.sizeBytes,
          detail: 'Restoring',
        );
      }
    } finally {
      await sink.close();
    }
  }

  Future<List<Map<String, dynamic>>> _loadMessages(
    int chatId,
    List<int> messageIds,
  ) async {
    if (messageIds.isEmpty) {
      return const [];
    }
    final response = await _bridge.request({
      '@type': 'getMessages',
      'chat_id': chatId,
      'message_ids': messageIds,
    });
    _throwIfError(response);
    return (response['messages'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<int> _ensureSavedMessagesChatId() async {
    final cached = _savedMessagesChatId;
    if (cached != null) {
      return cached;
    }

    final me = await _bridge.request({'@type': 'getMe'});
    _throwIfError(me);
    final userId = me['id'] as int?;
    if (userId == null) {
      throw StateError('TDLib did not return the current Telegram user id.');
    }

    final chatResponse = await _bridge.request({
      '@type': 'createPrivateChat',
      'user_id': userId,
      'force': false,
    });
    _throwIfError(chatResponse);
    final chatId = chatResponse['id'] as int?;
    if (chatId == null) {
      throw StateError('TDLib did not return the Saved Messages chat id.');
    }
    _savedMessagesChatId = chatId;
    return chatId;
  }

  void _rebuildEntries() {
    final sortedMessages = _rootMessagesById.values.toList(growable: false)
      ..sort(
        (left, right) =>
            (right['id'] as int? ?? 0).compareTo(left['id'] as int? ?? 0),
      );

    final manifestEntries = <VaultEntry>[];
    final referencedMessageIds = <int>{};

    for (final message in sortedMessages) {
      final decoded = _decodeManifestMessage(message);
      if (decoded == null) {
        continue;
      }
      manifestEntries.add(decoded.entry);
      referencedMessageIds.addAll(decoded.referencedMessageIds);
    }

    final directEntries = <VaultEntry>[];
    for (final message in sortedMessages) {
      final messageId = message['id'] as int?;
      if (messageId == null) {
        continue;
      }
      if (referencedMessageIds.contains(messageId)) {
        continue;
      }
      if (_decodeManifestMessage(message) != null || _isInternalChunkMessage(message)) {
        continue;
      }
      final entry = _directEntryFromMessage(message);
      if (entry != null) {
        directEntries.add(entry);
      }
    }

    _entries = [...manifestEntries, ...directEntries]
      ..sort((left, right) => right.dateSeconds.compareTo(left.dateSeconds));
    _entriesController.add(_entries);
  }

  DecodedVaultManifest? _decodeManifestMessage(Map<String, dynamic> message) {
    final content = message['content'] as Map<String, dynamic>?;
    if ((content?['@type'] as String?) != 'messageText') {
      return null;
    }
    final text = (content?['text'] as Map<String, dynamic>?)?['text'] as String?;
    final messageId = message['id'] as int?;
    if (text == null || messageId == null) {
      return null;
    }
    return VaultManifestCodec.decode(
      manifestMessageId: messageId,
      text: text,
    );
  }

  VaultEntry? _directEntryFromMessage(Map<String, dynamic>? message) {
    if (message == null) {
      return null;
    }

    final messageId = message['id'] as int?;
    if (messageId == null) {
      return null;
    }

    final dateSeconds = message['date'] as int? ?? 0;
    final content = message['content'] as Map<String, dynamic>?;
    final contentType = content?['@type'] as String?;

    switch (contentType) {
      case 'messagePhoto':
        final sizes = (content?['photo'] as Map<String, dynamic>?)?['sizes']
                as List<dynamic>? ??
            const [];
        final selected = sizes.isEmpty ? null : sizes.last as Map<String, dynamic>?;
        final file = selected?['photo'] as Map<String, dynamic>?;
        return VaultEntry(
          id: 'message_$messageId',
          title: 'Photo $messageId',
          kind: VaultEntryKind.image,
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      case 'messageVideo':
        final video = content?['video'] as Map<String, dynamic>?;
        final file = video?['video'] as Map<String, dynamic>?;
        final fileName = video?['file_name'] as String?;
        return VaultEntry(
          id: 'message_$messageId',
          title: _nonEmptyOrNull(fileName) ?? 'Video $messageId',
          kind: VaultEntryKind.video,
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      case 'messageAnimation':
        final animation = content?['animation'] as Map<String, dynamic>?;
        final file = animation?['animation'] as Map<String, dynamic>?;
        final fileName = animation?['file_name'] as String?;
        return VaultEntry(
          id: 'message_$messageId',
          title: _nonEmptyOrNull(fileName) ?? 'Animation $messageId',
          kind: VaultEntryKind.video,
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      case 'messageDocument':
        final document = content?['document'] as Map<String, dynamic>?;
        final file = document?['document'] as Map<String, dynamic>?;
        final fileName = document?['file_name'] as String?;
        final resolvedName = _nonEmptyOrNull(fileName) ?? 'Document $messageId';
        if (resolvedName.startsWith(_chunkFilePrefix)) {
          return null;
        }
        return VaultEntry(
          id: 'message_$messageId',
          title: resolvedName,
          kind: _kindForPath(resolvedName),
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      case 'messageAudio':
        final audio = content?['audio'] as Map<String, dynamic>?;
        final file = audio?['audio'] as Map<String, dynamic>?;
        final performer = audio?['performer'] as String?;
        final title = audio?['title'] as String?;
        final parts = [
          if (_nonEmptyOrNull(performer) != null) performer!,
          if (_nonEmptyOrNull(title) != null) title!,
        ];
        return VaultEntry(
          id: 'message_$messageId',
          title: parts.isEmpty ? 'Audio $messageId' : parts.join(' - '),
          kind: VaultEntryKind.audio,
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      case 'messageVoiceNote':
        final voice = content?['voice_note'] as Map<String, dynamic>?;
        final file = voice?['voice'] as Map<String, dynamic>?;
        return VaultEntry(
          id: 'message_$messageId',
          title: 'Voice message $messageId',
          kind: VaultEntryKind.audio,
          sizeBytes: _fileSize(file),
          dateSeconds: dateSeconds,
          messageId: messageId,
          fileId: file?['id'] as int?,
          localPath: _completedPath(file),
          deleteMessageIds: [messageId],
        );
      default:
        return null;
    }
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateMessageSendSucceeded':
        final oldMessageId = update['old_message_id'] as int?;
        final pending =
            oldMessageId == null ? null : _pendingSends.remove(oldMessageId);
        final finalMessage = update['message'] as Map<String, dynamic>?;
        if (pending != null && finalMessage != null) {
          pending.completer.complete(finalMessage);
          if (pending.fileId != null) {
            _trackedFileTransfers.remove(pending.fileId);
          }
          if (pending.transferId != null) {
            _updateTransfer(
              pending.transferId!,
              status: pending.completedBytesOnSuccess >= pending.totalTransferBytes
                  ? VaultTransferStatus.completed
                  : VaultTransferStatus.running,
              completedBytes: pending.completedBytesOnSuccess,
              totalBytes: pending.totalTransferBytes,
            );
          }
        }
        _maybeRefreshForVaultUpdate(finalMessage?['chat_id'] as int?);
        break;
      case 'updateMessageSendFailed':
        final oldMessageId = update['old_message_id'] as int?;
        final pending =
            oldMessageId == null ? null : _pendingSends.remove(oldMessageId);
        if (pending != null) {
          final error = update['error'] as Map<String, dynamic>?;
          final message =
              error?['message'] as String? ?? 'Telegram failed to send a vault message.';
          pending.completer.completeError(StateError(message));
          if (pending.fileId != null) {
            _trackedFileTransfers.remove(pending.fileId);
          }
          if (pending.transferId != null) {
            _failTransfer(pending.transferId!, message);
          }
        }
        break;
      case 'updateNewMessage':
        final message = update['message'] as Map<String, dynamic>?;
        _maybeRefreshForVaultUpdate(message?['chat_id'] as int?);
        break;
      case 'updateDeleteMessages':
        _maybeRefreshForVaultUpdate(update['chat_id'] as int?);
        break;
      case 'updateFile':
        _handleFileUpdate(update['file'] as Map<String, dynamic>?);
        break;
    }
  }

  void _handleFileUpdate(Map<String, dynamic>? file) {
    if (file == null) {
      return;
    }

    final fileId = file['id'] as int?;
    if (fileId == null) {
      return;
    }

    final tracked = _trackedFileTransfers[fileId];
    if (tracked != null) {
      final local = file['local'] as Map<String, dynamic>?;
      final remote = file['remote'] as Map<String, dynamic>?;
      final downloaded = local?['downloaded_size'] as int? ?? 0;
      final uploaded = remote?['uploaded_size'] as int? ?? 0;
      final completed = (tracked.kind == VaultTransferKind.upload
          ? tracked.baseBytes + math.min(uploaded, tracked.segmentBytes)
          : tracked.baseBytes + math.min(downloaded, tracked.segmentBytes))
          .toInt();

      _updateTransfer(
        tracked.transferId,
        status: VaultTransferStatus.running,
        completedBytes: completed,
        totalBytes: tracked.totalTransferBytes,
        detail: tracked.kind == VaultTransferKind.upload ? 'Uploading' : 'Downloading',
      );

      final localPath = _completedPath(file);
      if (localPath != null) {
        tracked.downloadCompleter?.complete(localPath);
        if (tracked.downloadCompleter != null) {
          _trackedFileTransfers.remove(fileId);
        }
        _replaceEntryByFileId(fileId, localPath);
      }
    }

    final completedPath = _completedPath(file);
    if (completedPath != null) {
      _replaceEntryByFileId(fileId, completedPath);
    }
  }

  void _maybeRefreshForVaultUpdate(int? chatId) {
    if (_autoRefreshSuspended || chatId == null) {
      return;
    }
    final savedMessagesChatId = _savedMessagesChatId;
    if (savedMessagesChatId != null && chatId != savedMessagesChatId) {
      return;
    }
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(
      const Duration(milliseconds: 220),
      () => unawaited(refresh()),
    );
  }

  void _handleRuntimeChanged() {
    _refreshDebounce?.cancel();
    _savedMessagesChatId = null;
    _oldestLoadedMessageId = null;
    _hasMoreHistory = true;
    _rootMessagesById.clear();
    _pendingSends.clear();
    _trackedFileTransfers.clear();
    _entries = const [];
    _transfers = const [];
    _entriesController.add(_entries);
    _transfersController.add(_transfers);
  }

  Future<List<File>> _listFiles(Directory root) async {
    final files = <File>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }
    files.sort((left, right) => left.path.compareTo(right.path));
    return files;
  }

  Future<int> _totalSize(List<File> files) async {
    var total = 0;
    for (final file in files) {
      total += await file.length();
    }
    return total;
  }

  Map<int, Map<String, dynamic>> _messagesById(List<dynamic>? rawMessages) {
    return {
      for (final raw in rawMessages ?? const [])
        if (raw is Map<String, dynamic> && raw['id'] is int)
          raw['id'] as int: raw,
    };
  }

  int? _lowestMessageId(Iterable<Map<String, dynamic>> messages) {
    int? lowest;
    for (final message in messages) {
      final id = message['id'] as int?;
      if (id == null) {
        continue;
      }
      if (lowest == null || id < lowest) {
        lowest = id;
      }
    }
    return lowest;
  }

  String _beginTransfer({
    required VaultTransferKind kind,
    required String label,
    required int totalBytes,
    String? detail,
  }) {
    final id = 'vault_transfer_${_nextTransferId++}';
    _transfers = [
      VaultTransfer(
        id: id,
        kind: kind,
        label: label,
        status: VaultTransferStatus.preparing,
        totalBytes: totalBytes,
        completedBytes: 0,
        detail: detail,
      ),
      ..._transfers.where((transfer) => transfer.id != id),
    ];
    _transfersController.add(_transfers);
    return id;
  }

  void _updateTransfer(
    String transferId, {
    VaultTransferStatus? status,
    int? totalBytes,
    int? completedBytes,
    String? detail,
    bool clearDetail = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    _transfers = _transfers
        .map(
          (transfer) => transfer.id == transferId
              ? transfer.copyWith(
                  status: status,
                  totalBytes: totalBytes,
                  completedBytes: completedBytes,
                  detail: detail,
                  clearDetail: clearDetail,
                  errorMessage: errorMessage,
                  clearErrorMessage: clearErrorMessage,
                )
              : transfer,
        )
        .toList(growable: false);
    _transfersController.add(_transfers);
  }

  void _completeTransfer(
    String transferId, {
    required int completedBytes,
    String? detail,
  }) {
    _updateTransfer(
      transferId,
      status: VaultTransferStatus.completed,
      completedBytes: completedBytes,
      detail: detail,
      clearErrorMessage: true,
    );
  }

  void _failTransfer(String transferId, String error) {
    _updateTransfer(
      transferId,
      status: VaultTransferStatus.failed,
      errorMessage: error,
      clearDetail: true,
    );
  }

  void _replaceEntry(VaultEntry entry) {
    _entries =
        _entries.map((root) => _replaceRecursive(root, entry)).toList(growable: false);
    _entriesController.add(_entries);
  }

  VaultEntry _replaceRecursive(VaultEntry current, VaultEntry replacement) {
    if (current.id == replacement.id) {
      return replacement;
    }
    if (current.children.isEmpty) {
      return current;
    }
    return current.copyWith(
      children: current.children
          .map((child) => _replaceRecursive(child, replacement))
          .toList(growable: false),
    );
  }

  void _replaceEntryByFileId(int fileId, String localPath) {
    _entries = _entries
        .map((entry) => _replaceByFileIdRecursive(entry, fileId, localPath))
        .toList(growable: false);
    _entriesController.add(_entries);
  }

  VaultEntry _replaceByFileIdRecursive(
    VaultEntry current,
    int fileId,
    String localPath,
  ) {
    var next = current;
    if (current.fileId == fileId) {
      next = current.copyWith(localPath: localPath);
    }
    if (next.children.isEmpty) {
      return next;
    }
    return next.copyWith(
      children: next.children
          .map((child) => _replaceByFileIdRecursive(child, fileId, localPath))
          .toList(growable: false),
    );
  }

  List<VaultEntry> _buildFolderChildren(List<VaultEntry> flatEntries) {
    final root = _FolderNode(name: '', relativePath: '');
    for (final entry in flatEntries) {
      final relativePath = entry.relativePath ?? entry.title;
      final parts = p.split(relativePath);
      var node = root;
      for (final part in parts.take(parts.length - 1)) {
        final nextPath =
            node.relativePath.isEmpty ? part : p.join(node.relativePath, part);
        node = node.folders.putIfAbsent(
          part,
          () => _FolderNode(name: part, relativePath: nextPath),
        );
      }
      node.files.add(entry);
    }
    return root.toVaultChildren();
  }

  String _newManifestId() =>
      'manifest_${DateTime.now().microsecondsSinceEpoch}_${_nextTransferId++}';

  String _safeFileName(String input) {
    return input.replaceAll(RegExp(r'[<>:\"/\\\\|?*]'), '_');
  }

  String _relativeOutputPath(VaultEntry entry) =>
      entry.relativePath?.replaceAll('\\', '/') ?? _safeFileName(entry.title);

  String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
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

  int _fileSize(Map<String, dynamic>? file) {
    return file?['expected_size'] as int? ?? file?['size'] as int? ?? 0;
  }

  int? _primaryFileIdFromMessage(Map<String, dynamic>? message) {
    final entry = _directEntryFromMessage(message);
    return entry?.fileId;
  }

  bool _isInternalChunkMessage(Map<String, dynamic> message) {
    final content = message['content'] as Map<String, dynamic>?;
    if ((content?['@type'] as String?) != 'messageDocument') {
      return false;
    }
    final document = content?['document'] as Map<String, dynamic>?;
    final fileName = document?['file_name'] as String? ?? '';
    return fileName.startsWith(_chunkFilePrefix);
  }

  VaultEntryKind _kindForPath(String path) {
    final extension = p.extension(path).toLowerCase();
    if (const {
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.bmp',
      '.heic',
      '.heif',
    }.contains(extension)) {
      return VaultEntryKind.image;
    }
    if (const {
      '.mp4',
      '.mov',
      '.m4v',
      '.mkv',
      '.webm',
      '.avi',
      '.3gp',
    }.contains(extension)) {
      return VaultEntryKind.video;
    }
    if (const {
      '.mp3',
      '.m4a',
      '.aac',
      '.ogg',
      '.opus',
      '.wav',
      '.flac',
    }.contains(extension)) {
      return VaultEntryKind.audio;
    }
    return VaultEntryKind.document;
  }

  Map<String, dynamic> _inputMessageContentForPath(String path) {
    final kind = _kindForPath(path);
    return switch (kind) {
      VaultEntryKind.image => {
          '@type': 'inputMessagePhoto',
          'photo': {'@type': 'inputFileLocal', 'path': path},
          'thumbnail': null,
          'added_sticker_file_ids': const [],
          'width': 0,
          'height': 0,
          'caption': null,
          'show_caption_above_media': false,
          'self_destruct_type': null,
          'has_spoiler': false,
        },
      VaultEntryKind.video => {
          '@type': 'inputMessageVideo',
          'video': {'@type': 'inputFileLocal', 'path': path},
          'thumbnail': null,
          'added_sticker_file_ids': const [],
          'duration': 0,
          'width': 0,
          'height': 0,
          'supports_streaming': true,
          'caption': null,
          'show_caption_above_media': false,
          'self_destruct_type': null,
          'has_spoiler': false,
        },
      VaultEntryKind.audio => {
          '@type': 'inputMessageAudio',
          'audio': {'@type': 'inputFileLocal', 'path': path},
          'album_cover_thumbnail': null,
          'duration': 0,
          'title': p.basenameWithoutExtension(path),
          'performer': '',
          'caption': null,
        },
      _ => _documentInputContent(path),
    };
  }

  Map<String, dynamic> _documentInputContent(String path) {
    return {
      '@type': 'inputMessageDocument',
      'document': {'@type': 'inputFileLocal', 'path': path},
      'thumbnail': null,
      'disable_content_type_detection': false,
      'caption': null,
    };
  }

  Map<String, dynamic> _textInputContent(String text) {
    return {
      '@type': 'inputMessageText',
      'text': {'@type': 'formattedText', 'text': text},
      'link_preview_options': null,
      'clear_draft': false,
    };
  }

  Future<String> _defaultExportDirectoryPath() async {
    final directory = await getApplicationSupportDirectory();
    final exportDirectory = Directory(p.join(directory.path, 'vault_exports'));
    await exportDirectory.create(recursive: true);
    return exportDirectory.path;
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }

  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(_handleRuntimeChanged);
    _refreshDebounce?.cancel();
    _updatesSubscription?.cancel();
    _entriesController.close();
    _transfersController.close();
  }
}

class UnsupportedStorageVaultRepository implements StorageVaultRepository {
  UnsupportedStorageVaultRepository._();

  static UnsupportedStorageVaultRepository? _instance;

  static UnsupportedStorageVaultRepository instance() {
    return _instance ??= UnsupportedStorageVaultRepository._();
  }

  @override
  List<VaultEntry> get currentEntries => const [];

  @override
  List<VaultTransfer> get currentTransfers => const [];

  @override
  bool get hasMoreHistory => false;

  @override
  Future<void> deleteEntries(List<VaultEntry> entries) async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<VaultEntry> ensureEntryAvailable(VaultEntry entry) async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<void> loadMore() async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<void> refresh() async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<String> restoreEntry(
    VaultEntry entry, {
    String? destinationDirectory,
  }) async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<void> uploadFiles(List<String> filePaths) async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Future<void> uploadFolder(String directoryPath) async {
    throw UnsupportedError('Storage vault is not available on this platform.');
  }

  @override
  Stream<List<VaultEntry>> watchEntries() => const Stream.empty();

  @override
  Stream<List<VaultTransfer>> watchTransfers() => const Stream.empty();
}

class _PendingMessageSend {
  const _PendingMessageSend({
    required this.completer,
    required this.transferId,
    required this.fileId,
    required this.completedBytesOnSuccess,
    required this.totalTransferBytes,
  });

  final Completer<Map<String, dynamic>> completer;
  final String? transferId;
  final int? fileId;
  final int completedBytesOnSuccess;
  final int totalTransferBytes;
}

class _TrackedFileTransfer {
  const _TrackedFileTransfer({
    required this.transferId,
    required this.kind,
    required this.baseBytes,
    required this.segmentBytes,
    required this.totalTransferBytes,
    this.downloadCompleter,
  });

  final String transferId;
  final VaultTransferKind kind;
  final int baseBytes;
  final int segmentBytes;
  final int totalTransferBytes;
  final Completer<String>? downloadCompleter;
}

class _FolderNode {
  _FolderNode({
    required this.name,
    required this.relativePath,
  });

  final String name;
  final String relativePath;
  final Map<String, _FolderNode> folders = {};
  final List<VaultEntry> files = [];

  List<VaultEntry> toVaultChildren() {
    final children = <VaultEntry>[
      ...folders.values.map(_folderEntry),
      ...files,
    ];
    children.sort((left, right) {
      if (left.isFolder != right.isFolder) {
        return left.isFolder ? -1 : 1;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return children;
  }

  VaultEntry _folderEntry(_FolderNode node) {
    final childEntries = node.toVaultChildren();
    final deleteIds = childEntries
        .expand((entry) => entry.deleteMessageIds)
        .toSet()
        .toList(growable: false);
    final sizeBytes = childEntries.fold<int>(
      0,
      (sum, entry) => sum + entry.sizeBytes,
    );
    final dateSeconds = childEntries.fold<int>(
      0,
      (latest, entry) => math.max(latest, entry.dateSeconds),
    );
    return VaultEntry(
      id: 'folder_${node.relativePath.replaceAll('\\', '/')}',
      title: node.name,
      kind: VaultEntryKind.folder,
      sizeBytes: sizeBytes,
      dateSeconds: dateSeconds,
      relativePath: node.relativePath.replaceAll('\\', '/'),
      deleteMessageIds: deleteIds,
      children: childEntries,
    );
  }
}
