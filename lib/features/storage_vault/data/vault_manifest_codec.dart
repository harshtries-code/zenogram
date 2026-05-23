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
  }) {
    return '$prefix${jsonEncode(<String, Object?>{
      'kind': 'file',
      'manifestId': manifestId,
      'title': title,
      'entryKind': kind.name,
      'sizeBytes': sizeBytes,
      'dateSeconds': dateSeconds,
      'chunkMessageIds': chunkMessageIds,
    })}';
  }

  static String encodeFolderManifest({
    required String manifestId,
    required String title,
    required int dateSeconds,
    required List<VaultEntry> children,
  }) {
    return '$prefix${jsonEncode(<String, Object?>{
      'kind': 'folder',
      'manifestId': manifestId,
      'title': title,
      'dateSeconds': dateSeconds,
      'children': children.map(_encodeEntry).toList(growable: false),
    })}';
  }

  static DecodedVaultManifest? decode({
    required int manifestMessageId,
    required String text,
  }) {
    if (!isManifestText(text)) {
      return null;
    }

    final rawPayload = text.substring(prefix.length);
    final decoded = jsonDecode(rawPayload);
    if (decoded is! Map) {
      return null;
    }

    final payload = decoded.cast<String, dynamic>();
    final manifestKind = payload['kind'] as String?;
    final manifestId = payload['manifestId'] as String? ??
        'manifest_$manifestMessageId';
    final title = payload['title'] as String? ?? 'Vault Entry';
    final dateSeconds = payload['dateSeconds'] as int? ?? 0;

    switch (manifestKind) {
      case 'file':
        final chunkIds = (payload['chunkMessageIds'] as List<dynamic>? ?? const [])
            .whereType<int>()
            .toList(growable: false);
        final kind = _kindFromName(payload['entryKind'] as String?) ??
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
        );
        return DecodedVaultManifest(
          entry: entry,
          referencedMessageIds: chunkIds.toSet(),
        );
      case 'folder':
        final children = (payload['children'] as List<dynamic>? ?? const [])
            .map(_decodeEntry)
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
      'children': entry.children.map(_encodeEntry).toList(growable: false),
    };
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
        .map(_decodeEntry)
        .whereType<VaultEntry>()
        .toList(growable: false);
    final messageId = entry['messageId'] as int?;
    final chunkIds = (entry['chunkMessageIds'] as List<dynamic>? ?? const [])
        .whereType<int>()
        .toList(growable: false);

    final deleteMessageIds = {
      if (messageId case final int directMessageId) directMessageId,
      ...chunkIds,
      for (final child in children) ...child.deleteMessageIds,
    }.toList(growable: false);

    return VaultEntry(
      id: entry['id'] as String? ??
          '${kind.name}_${entry['messageId'] ?? entry['title'] ?? 'entry'}',
      title: entry['title'] as String? ?? 'Vault Entry',
      kind: kind,
      sizeBytes: entry['sizeBytes'] as int? ?? 0,
      dateSeconds: entry['dateSeconds'] as int? ?? 0,
      relativePath: entry['relativePath'] as String?,
      messageId: messageId,
      chunkMessageIds: chunkIds,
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
      ...entry.chunkMessageIds,
      for (final child in entry.children) ..._rawMessageIds(child),
    };
  }
}
