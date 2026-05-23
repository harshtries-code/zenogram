import 'package:flutter/foundation.dart';

enum VaultEntryKind {
  image,
  video,
  document,
  audio,
  folder,
}

@immutable
class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.title,
    required this.kind,
    required this.sizeBytes,
    required this.dateSeconds,
    required this.deleteMessageIds,
    this.relativePath,
    this.messageId,
    this.fileId,
    this.localPath,
    this.chunkMessageIds = const [],
    this.children = const [],
    this.manifestMessageId,
  });

  final String id;
  final String title;
  final VaultEntryKind kind;
  final int sizeBytes;
  final int dateSeconds;
  final String? relativePath;
  final int? messageId;
  final int? fileId;
  final String? localPath;
  final List<int> chunkMessageIds;
  final List<VaultEntry> children;
  final List<int> deleteMessageIds;
  final int? manifestMessageId;

  bool get isFolder => kind == VaultEntryKind.folder;
  bool get isMedia =>
      kind == VaultEntryKind.image || kind == VaultEntryKind.video;
  bool get isChunked => chunkMessageIds.isNotEmpty;
  int get childCount => children.length;

  VaultEntry copyWith({
    String? id,
    String? title,
    VaultEntryKind? kind,
    int? sizeBytes,
    int? dateSeconds,
    String? relativePath,
    bool clearRelativePath = false,
    int? messageId,
    bool clearMessageId = false,
    int? fileId,
    bool clearFileId = false,
    String? localPath,
    bool clearLocalPath = false,
    List<int>? chunkMessageIds,
    List<VaultEntry>? children,
    List<int>? deleteMessageIds,
    int? manifestMessageId,
    bool clearManifestMessageId = false,
  }) {
    return VaultEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      dateSeconds: dateSeconds ?? this.dateSeconds,
      relativePath:
          clearRelativePath ? null : relativePath ?? this.relativePath,
      messageId: clearMessageId ? null : messageId ?? this.messageId,
      fileId: clearFileId ? null : fileId ?? this.fileId,
      localPath: clearLocalPath ? null : localPath ?? this.localPath,
      chunkMessageIds: chunkMessageIds ?? this.chunkMessageIds,
      children: children ?? this.children,
      deleteMessageIds: deleteMessageIds ?? this.deleteMessageIds,
      manifestMessageId: clearManifestMessageId
          ? null
          : manifestMessageId ?? this.manifestMessageId,
    );
  }
}
