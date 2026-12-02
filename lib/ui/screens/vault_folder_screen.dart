import 'dart:io';

import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/storage_vault/application/storage_vault_controller.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/screens/media_viewer_screen.dart';

class VaultFolderScreen extends StatefulWidget {
  const VaultFolderScreen({super.key, required this.folder});

  final VaultEntry folder;

  @override
  State<VaultFolderScreen> createState() => _VaultFolderScreenState();
}

class _VaultFolderScreenState extends State<VaultFolderScreen> {
  final StorageVaultController _controller = StorageVaultController.instance();
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final visible = widget.folder.children
        .where((entry) => vaultEntryMatchesQuery(entry, _query))
        .toList(growable: false);
    final sections = _buildSections(visible);

    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(title: Text(widget.folder.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search this folder',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => setState(() {
                          _searchController.clear();
                          _query = '';
                        }),
                        icon: const Icon(Icons.clear_rounded),
                        tooltip: 'Clear search',
                      ),
                filled: true,
                fillColor: ext.sectionBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
          Expanded(
            child: sections.isEmpty
                ? Center(
                    child: Text(
                      _query.trim().isEmpty
                          ? 'This folder is empty.'
                          : 'No matches for "$_query".',
                      style: TextStyle(color: ext.textSecondary),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: sections.length,
                    itemBuilder: (context, index) {
                      final section = sections[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              section.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ext.textSecondary,
                              ),
                            ),
                            if (section.media.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 3,
                                      mainAxisSpacing: 4,
                                      crossAxisSpacing: 4,
                                    ),
                                itemCount: section.media.length,
                                itemBuilder: (context, mediaIndex) {
                                  final entry = section.media[mediaIndex];
                                  return _VaultTile(
                                    entry: entry,
                                    onTap: () => _openEntry(entry),
                                  );
                                },
                              ),
                            ],
                            if (section.files.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  color: ext.sectionBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  children: section.files
                                      .map((entry) {
                                        return ListTile(
                                          leading: _LeadingIcon(entry: entry),
                                          title: Text(
                                            entry.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          subtitle: Text(
                                            _formatSize(entry.sizeBytes),
                                          ),
                                          onTap: () => _openEntry(entry),
                                        );
                                      })
                                      .toList(growable: false),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEntry(VaultEntry entry) async {
    if (entry.isFolder) {
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VaultFolderScreen(folder: entry),
        ),
      );
      return;
    }

    if (entry.isMedia) {
      final updated = await _controller.ensureEntryAvailable(entry);
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MediaViewerScreen(message: _entryToMessage(updated)),
        ),
      );
      return;
    }

    final outputPath = await _controller.restoreEntry(entry);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Saved to $outputPath')));
  }

  List<_FolderSection> _buildSections(List<VaultEntry> entries) {
    final groups = <String, List<VaultEntry>>{};
    for (final entry in entries) {
      final key = _sectionLabel(entry.dateSeconds);
      groups.putIfAbsent(key, () => <VaultEntry>[]).add(entry);
    }

    return groups.entries
        .map((group) {
          final media = group.value
              .where((entry) => entry.isMedia || entry.isFolder)
              .toList(growable: false);
          final files = group.value
              .where((entry) => !entry.isMedia && !entry.isFolder)
              .toList(growable: false);
          return _FolderSection(label: group.key, media: media, files: files);
        })
        .toList(growable: false);
  }

  String _sectionLabel(int timestamp) {
    if (timestamp <= 0) {
      return 'Unknown Date';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    return '${_monthName(date.month)} ${date.day}, ${date.year}';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  String _formatSize(int bytes) {
    if (bytes <= 0) {
      return 'Unknown size';
    }
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value = bytes.toDouble();
    var unitIndex = 0;
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex += 1;
    }
    return '${value.toStringAsFixed(value >= 100 || unitIndex == 0 ? 0 : 1)} ${units[unitIndex]}';
  }

  ChatMessage _entryToMessage(VaultEntry entry) {
    return ChatMessage(
      id: entry.messageId ?? 0,
      chatId: 0,
      senderId: 0,
      text: entry.title,
      date: entry.dateSeconds,
      isOutgoing: false,
      kind: switch (entry.kind) {
        VaultEntryKind.image => ChatMessageKind.photo,
        VaultEntryKind.video => ChatMessageKind.video,
        _ => ChatMessageKind.document,
      },
      canDeleteForSelf: false,
      canDeleteForAll: false,
      canEdit: false,
      canForward: false,
      mediaFileId: entry.fileId,
      mediaLocalPath: entry.localPath,
      mediaFileName: entry.title,
    );
  }
}

class _FolderSection {
  const _FolderSection({
    required this.label,
    required this.media,
    required this.files,
  });

  final String label;
  final List<VaultEntry> media;
  final List<VaultEntry> files;
}

class _VaultTile extends StatelessWidget {
  const _VaultTile({required this.entry, required this.onTap});

  final VaultEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final previewPath = entry.localPath;
    final isImage = entry.kind == VaultEntryKind.image;

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isImage &&
                previewPath != null &&
                File(previewPath).existsSync())
              Image.file(File(previewPath), fit: BoxFit.cover)
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      ext.accentSecondary.withValues(alpha: 0.8),
                      ext.accentPrimary,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.5),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(switch (entry.kind) {
                    VaultEntryKind.folder => Icons.folder_rounded,
                    VaultEntryKind.video => Icons.play_circle_fill_rounded,
                    _ => Icons.image_rounded,
                  }, color: Colors.white),
                  const Spacer(),
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  const _LeadingIcon({required this.entry});

  final VaultEntry entry;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: ext.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Icon(switch (entry.kind) {
        VaultEntryKind.audio => Icons.audiotrack_rounded,
        VaultEntryKind.document => Icons.description_rounded,
        VaultEntryKind.folder => Icons.folder_rounded,
        VaultEntryKind.video => Icons.play_circle_fill_rounded,
        VaultEntryKind.image => Icons.image_rounded,
      }),
    );
  }
}
