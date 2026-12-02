import 'dart:convert';

import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';

class DecodedVaultManifest {
  const DecodedVaultManifest({
    required this.entry,
    required this.referencedMessageIds,
  });

  final VaultEntry entry;
  final Set<int> referencedMessageIds;
}

class VaultManifestCodec {
  VaultManifestCodec._();

  static const String prefix = 'ZGVAULT1:';

  static bool isManifestText(String text) => text.startsWith(prefix);

  static String encodeFileManifest({
    required String manifestId,
    required String title,
    required VaultEntryKind kind,
    required int sizeBytes,
    required int dateSeconds,
    required List<int> chunkMessageIds,
    List<String>? chunkSha256,
    String? fileSha256,
  }) {
    return '$prefix${jsonEncode(<String, Object?>{'kind': 'file', 'manifestId': manifestId, 'title': title, 'entryKind': kind.name, 'sizeBytes': sizeBytes, 'dateSeconds': dateSeconds, 'chunkMessageIds': chunkMessageIds, 'chunkSha256': ?chunkSha256, 'fileSha256': ?fileSha256})}';
  }

  static String encodeFolderManifest({
    required String manifestId,
    required String title,
    required int dateSeconds,
    required List<VaultEntry> children,
  }) {
    return '$prefix${jsonEncode(<String, Object?>{'kind': 'folder', 'manifestId': manifestId, 'title': title, 'dateSeconds': dateSeconds, 'children': children.map(_encodeEntry).toList(growable: false)})}';
  }

  /// Re-encodes a top-level entry's manifest, used for renames.
  static String encodeManifest(VaultEntry root) {
    if (root.kind == VaultEntryKind.folder) {
      return encodeFolderManifest(
        manifestId: root.id,
        title: root.title,
        dateSeconds: root.dateSeconds,
        children: root.children,
      );
    }
    return encodeFileManifest(
      manifestId: root.id,
      title: root.title,
      kind: root.kind,
      sizeBytes: root.sizeBytes,
      dateSeconds: root.dateSeconds,
      chunkMessageIds: root.chunkMessageIds,
      chunkSha256: root.chunkSha256,
      fileSha256: root.fileSha256,
    );
  }

  /// Returns a copy of [root] with [entryId] retitled, at any depth.
  ///
  /// Throws a [StateError] when the id is not in the tree.
  static VaultEntry renameInTree(
    VaultEntry root,
    String entryId,
    String newTitle,
  ) {
    if (root.id == entryId) {
      return root.copyWith(title: newTitle);
    }
    var found = false;
    final children = [
      for (final child in root.children)
        _containsId(child, entryId)
            ? (() {
                found = true;
                return renameInTree(child, entryId, newTitle);
              })()
            : child,
    ];
    if (!found) {
      throw StateError('Entry not found in the vault tree.');
    }
    return root.copyWith(children: children);
  }

  static bool _containsId(VaultEntry entry, String entryId) {
    if (entry.id == entryId) {
      return true;
    }
    return entry.children.any((child) => _containsId(child, entryId));
  }

  static DecodedVaultManifest? decode({
    required int manifestMessageId,
    required String text,
  }) {
    if (!isManifestText(text)) {
      return null;
    }

    try {
      return _decodeUnsafe(manifestMessageId: manifestMessageId, text: text);
    } catch (_) {
      return null;
    }
  }

  static DecodedVaultManifest? _decodeUnsafe({
    required int manifestMessageId,
    required String text,
  }) {
    final rawPayload = text.substring(prefix.length);
    final decoded = jsonDecode(rawPayload);
    if (decoded is! Map) {
      return null;
    }

    final payload = decoded.cast<String, dynamic>();
    final manifestKind = payload['kind'] as String?;
    final manifestId =
        payload['manifestId'] as String? ?? 'manifest_$manifestMessageId';
    final title = payload['title'] as String? ?? 'Vault Entry';
    final dateSeconds = payload['dateSeconds'] as int? ?? 0;

    switch (manifestKind) {
      case 'file':
        final chunkIds =
            (payload['chunkMessageIds'] as List<dynamic>? ?? const [])
                .whereType<int>()
                .toList(growable: false);
        final kind =
            _kindFromName(payload['entryKind'] as String?) ??
            VaultEntryKind.document;
        final entry = VaultEntry(
          id: manifestId,
          title: title,
          kind: kind,
          sizeBytes: payload['sizeBytes'] as int? ?? 0,
          dateSeconds: dateSeconds,
          deleteMessageIds: [manifestMessageId, ...chunkIds],
          chunkMessageIds: chunkIds,
          manifestMessageId: manifestMessageId,
          chunkSha256: (payload['chunkSha256'] as List<dynamic>? ?? const [])
              .whereType<String>()
              .toList(growable: false),
          fileSha256: payload['fileSha256'] as String?,
        );
        return DecodedVaultManifest(
          entry: entry,
          referencedMessageIds: chunkIds.toSet(),
        );
      case 'folder':
        final children = (payload['children'] as List<dynamic>? ?? const [])
            .map(_tryDecodeEntry)
            .whereType<VaultEntry>()
            .toList(growable: false);
        final referenced = <int>{};
        for (final child in children) {
          referenced.addAll(_rawMessageIds(child));
        }
        final entry = VaultEntry(
          id: manifestId,
          title: title,
          kind: VaultEntryKind.folder,
          sizeBytes: children.fold<int>(
            0,
            (sum, child) => sum + child.sizeBytes,
          ),
          dateSeconds: dateSeconds,
          deleteMessageIds: [manifestMessageId, ...referenced],
          children: children,
          manifestMessageId: manifestMessageId,
        );
        return DecodedVaultManifest(
          entry: entry,
          referencedMessageIds: referenced,
        );
      default:
        return null;
    }
  }

  static Map<String, Object?> _encodeEntry(VaultEntry entry) {
    return <String, Object?>{
      'id': entry.id,
      'title': entry.title,
      'kind': entry.kind.name,
      'sizeBytes': entry.sizeBytes,
      'dateSeconds': entry.dateSeconds,
      'relativePath': entry.relativePath,
      'messageId': entry.messageId,
      'chunkMessageIds': entry.chunkMessageIds,
      'manifestMessageId': entry.manifestMessageId,
      'chunkSha256': entry.chunkSha256,
      'fileSha256': entry.fileSha256,
      'children': entry.children.map(_encodeEntry).toList(growable: false),
    };
  }

  static VaultEntry? _tryDecodeEntry(dynamic rawEntry) {
    try {
      return _decodeEntry(rawEntry);
    } catch (_) {
      return null;
    }
  }

  static VaultEntry? _decodeEntry(dynamic rawEntry) {
    if (rawEntry is! Map) {
      return null;
    }

    final entry = rawEntry.cast<String, dynamic>();
    final kind = _kindFromName(entry['kind'] as String?);
    if (kind == null) {
      return null;
    }

    final children = (entry['children'] as List<dynamic>? ?? const [])
        .map(_tryDecodeEntry)
        .whereType<VaultEntry>()
        .toList(growable: false);
    final messageId = entry['messageId'] as int?;
    final chunkIds = (entry['chunkMessageIds'] as List<dynamic>? ?? const [])
        .whereType<int>()
        .toList(growable: false);
    final childManifestId = entry['manifestMessageId'] as int?;

    final deleteMessageIds = {
      if (messageId case final int directMessageId) directMessageId,
      if (childManifestId case final int ownedManifestId) ownedManifestId,
      ...chunkIds,
      for (final child in children) ...child.deleteMessageIds,
    }.toList(growable: false);

    return VaultEntry(
      id:
          entry['id'] as String? ??
          '${kind.name}_${entry['messageId'] ?? entry['title'] ?? 'entry'}',
      title: entry['title'] as String? ?? 'Vault Entry',
      kind: kind,
      sizeBytes: entry['sizeBytes'] as int? ?? 0,
      dateSeconds: entry['dateSeconds'] as int? ?? 0,
      relativePath: entry['relativePath'] as String?,
      messageId: messageId,
      chunkMessageIds: chunkIds,
      manifestMessageId: childManifestId,
      chunkSha256: (entry['chunkSha256'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      fileSha256: entry['fileSha256'] as String?,
      deleteMessageIds: deleteMessageIds,
      children: children,
    );
  }

  static VaultEntryKind? _kindFromName(String? name) {
    for (final value in VaultEntryKind.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }

  static Set<int> _rawMessageIds(VaultEntry entry) {
    return {
      if (entry.messageId != null) entry.messageId!,
      if (entry.manifestMessageId != null) entry.manifestMessageId!,
      ...entry.chunkMessageIds,
      for (final child in entry.children) ..._rawMessageIds(child),
    };
  }
}
