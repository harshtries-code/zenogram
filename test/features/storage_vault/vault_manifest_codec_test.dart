import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/storage_vault/data/vault_manifest_codec.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';

void main() {
  group('VaultManifestCodec file manifests', () {
    test('round-trips a chunked file manifest', () {
      const manifestId = 'manifest_1';
      const title = 'movie.mkv';
      const chunkIds = [101, 102, 103];

      final text = VaultManifestCodec.encodeFileManifest(
        manifestId: manifestId,
        title: title,
        kind: VaultEntryKind.video,
        sizeBytes: 900,
        dateSeconds: 1700000000,
        chunkMessageIds: chunkIds,
      );

      expect(VaultManifestCodec.isManifestText(text), isTrue);

      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 99,
        text: text,
      );
      expect(decoded, isNotNull);
      expect(decoded!.entry.id, manifestId);
      expect(decoded.entry.title, title);
      expect(decoded.entry.kind, VaultEntryKind.video);
      expect(decoded.entry.sizeBytes, 900);
      expect(decoded.entry.chunkMessageIds, chunkIds);
      expect(decoded.entry.isChunked, isTrue);
      expect(decoded.entry.manifestMessageId, 99);
      expect(decoded.entry.deleteMessageIds, [99, 101, 102, 103]);
      expect(decoded.referencedMessageIds, {101, 102, 103});
    });

    test('round-trips integrity hashes', () {
      const chunkSha256 = ['aaa', 'bbb'];
      const fileSha256 = 'ccc';

      final text = VaultManifestCodec.encodeFileManifest(
        manifestId: 'manifest_hash',
        title: 'big.bin',
        kind: VaultEntryKind.document,
        sizeBytes: 10,
        dateSeconds: 1,
        chunkMessageIds: const [1, 2],
        chunkSha256: chunkSha256,
        fileSha256: fileSha256,
      );

      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 9,
        text: text,
      );
      expect(decoded, isNotNull);
      expect(decoded!.entry.chunkSha256, chunkSha256);
      expect(decoded.entry.fileSha256, fileSha256);
    });

    test('treats hashes as optional for older manifests', () {
      final text = VaultManifestCodec.encodeFileManifest(
        manifestId: 'manifest_legacy',
        title: 'old.bin',
        kind: VaultEntryKind.document,
        sizeBytes: 10,
        dateSeconds: 1,
        chunkMessageIds: const [1],
      );

      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 9,
        text: text,
      );
      expect(decoded, isNotNull);
      expect(decoded!.entry.chunkSha256, isEmpty);
      expect(decoded.entry.fileSha256, isNull);
    });

    test('rejects plain text without the manifest prefix', () {
      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 7,
        text: 'just a saved message',
      );

      expect(decoded, isNull);
    });

    test('returns null instead of throwing on corrupt JSON', () {
      for (final text in [
        '${VaultManifestCodec.prefix}{not json',
        '${VaultManifestCodec.prefix}[1,2,3]',
        '${VaultManifestCodec.prefix}""',
        VaultManifestCodec.prefix,
      ]) {
        expect(
          VaultManifestCodec.decode(manifestMessageId: 7, text: text),
          isNull,
          reason: 'should not throw for $text',
        );
      }
    });

    test('returns null for unknown manifest kinds', () {
      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 7,
        text: '${VaultManifestCodec.prefix}{"kind":"wormhole"}',
      );

      expect(decoded, isNull);
    });
  });

  group('VaultManifestCodec folder manifests', () {
    test('round-trips nested folders and collects message ids', () {
      final children = [
        const VaultEntry(
          id: 'folder_child_docs/resume.pdf',
          title: 'resume.pdf',
          kind: VaultEntryKind.document,
          sizeBytes: 120,
          dateSeconds: 1700000001,
          relativePath: 'docs/resume.pdf',
          messageId: 201,
          deleteMessageIds: [201],
        ),
        const VaultEntry(
          id: 'folder_child_big.iso',
          title: 'big.iso',
          kind: VaultEntryKind.document,
          sizeBytes: 500,
          dateSeconds: 1700000002,
          chunkMessageIds: [301, 302],
          manifestMessageId: 300,
          deleteMessageIds: [300, 301, 302],
        ),
      ];

      final text = VaultManifestCodec.encodeFolderManifest(
        manifestId: 'manifest_folder_1',
        title: 'Backup',
        dateSeconds: 1700000003,
        children: children,
      );

      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 199,
        text: text,
      );
      expect(decoded, isNotNull);
      expect(decoded!.entry.kind, VaultEntryKind.folder);
      expect(decoded.entry.title, 'Backup');
      expect(decoded.entry.sizeBytes, 620);
      expect(decoded.entry.children.length, 2);
      expect(
        decoded.entry.deleteMessageIds,
        containsAll([199, 201, 300, 301, 302]),
      );
      expect(decoded.referencedMessageIds, containsAll([201, 301, 302]));
    });

    test('drops corrupt child entries without failing the folder', () {
      final text =
          '${VaultManifestCodec.prefix}{"kind":"folder","manifestId":"m",'
          '"title":"Mixed","dateSeconds":1,"children":'
          '[{"id":"good","title":"a.txt","kind":"document","sizeBytes":5,'
          '"dateSeconds":1,"messageId":11},'
          '{"id":"bad","title":1,"kind":"nope"},'
          '"not-an-object"]}';

      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 9,
        text: text,
      );
      expect(decoded, isNotNull);
      expect(decoded!.entry.children.length, 1);
      expect(decoded.entry.children.single.title, 'a.txt');
    });
  });

  group('VaultManifestCodec.renameInTree', () {
    VaultEntry file(String id, String title) {
      return VaultEntry(
        id: id,
        title: title,
        kind: VaultEntryKind.document,
        sizeBytes: 10,
        dateSeconds: 1,
        deleteMessageIds: const [1],
      );
    }

    test('renames the root itself', () {
      final root = file('f1', 'old.txt');
      final renamed = VaultManifestCodec.renameInTree(root, 'f1', 'new.txt');
      expect(renamed.title, 'new.txt');
      expect(renamed.id, 'f1');
      // Original untouched.
      expect(root.title, 'old.txt');
    });

    test('renames nested children and leaves siblings alone', () {
      final root = VaultEntry(
        id: 'folder',
        title: 'Folder',
        kind: VaultEntryKind.folder,
        sizeBytes: 20,
        dateSeconds: 1,
        deleteMessageIds: const [1],
        children: [
          file('a', 'a.txt'),
          VaultEntry(
            id: 'sub',
            title: 'Sub',
            kind: VaultEntryKind.folder,
            sizeBytes: 10,
            dateSeconds: 1,
            deleteMessageIds: const [1],
            children: [file('deep', 'deep.txt')],
          ),
        ],
      );

      final renamed = VaultManifestCodec.renameInTree(root, 'deep', 'd2.txt');
      final sub = renamed.children.singleWhere((child) => child.id == 'sub');
      expect(sub.children.single.title, 'd2.txt');
      expect(
        renamed.children.singleWhere((child) => child.id == 'a').title,
        'a.txt',
      );
    });

    test('throws for missing ids', () {
      expect(
        () => VaultManifestCodec.renameInTree(
          file('f1', 'old.txt'),
          'nope',
          'new.txt',
        ),
        throwsStateError,
      );
    });

    test('encodeManifest round-trips a renamed folder', () {
      final root = VaultEntry(
        id: 'folder',
        title: 'Old',
        kind: VaultEntryKind.folder,
        sizeBytes: 10,
        dateSeconds: 1,
        deleteMessageIds: const [9],
        children: [file('a', 'a.txt')],
      );
      final renamed = VaultManifestCodec.renameInTree(root, 'folder', 'New');
      final decoded = VaultManifestCodec.decode(
        manifestMessageId: 9,
        text: VaultManifestCodec.encodeManifest(renamed),
      );
      expect(decoded!.entry.title, 'New');
      expect(decoded.entry.children.single.title, 'a.txt');
    });
  });
}
