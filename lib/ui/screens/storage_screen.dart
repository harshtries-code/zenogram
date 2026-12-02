import 'dart:async';
import 'dart:io';

import 'package:app_settings/app_settings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/ui/common/glass_surface.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/features/storage_vault/application/storage_vault_controller.dart';
import 'package:zenogram/features/storage_vault/domain/vault_entry.dart';
import 'package:zenogram/features/storage_vault/domain/vault_transfer.dart';
import 'package:zenogram/ui/screens/media_viewer_screen.dart';
import 'package:zenogram/ui/screens/vault_folder_screen.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  final StorageVaultController _controller = StorageVaultController.instance();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_controller.initialize());
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    _controller.setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _controller,
        AppSettingsController.instance,
      ]),
      builder: (context, _) {
        final sections = _buildSections(_controller.visibleEntries);
        final showBatteryCard =
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            AppSettingsController
                .instance
                .settings
                .batteryOptimizationHelperEnabled &&
            _controller.hasLargeActiveTransfer;

        final topPad = MediaQuery.of(context).padding.top + 56;
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          extendBodyBehindAppBar: true,
          appBar: const ZenogramAppBar(showTransferPill: false),
          body: Stack(
            children: [
              RefreshIndicator(
                onRefresh: _controller.refresh,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(top: topPad + 24),
                        child: Center(
                          child: GestureDetector(
                            onTapDown: (_) => HapticFeedback.lightImpact(),
                            onTap: _showUploadSheet,
                            child: Container(
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ext.accentPrimary,
                                boxShadow: [
                                  BoxShadow(
                                    color: ext.accentPrimary.withValues(
                                      alpha: 0.28,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_upward_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Upload',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_controller.transfers.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                          child: _TransfersCard(
                            transfers: _controller.transfers,
                          ),
                        ),
                      ),
                    if (showBatteryCard)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                          child: _BatteryCard(ext: ext),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                        child: TextField(
                          controller: _searchController,
                          onChanged: _controller.setQuery,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Search vault',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _controller.query.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: _clearSearch,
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
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 36,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: StorageVaultFilter.values.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    final filter =
                                        StorageVaultFilter.values[index];
                                    final active = _controller.filter == filter;
                                    return GestureDetector(
                                      onTap: () =>
                                          _controller.setFilter(filter),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 160,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: active
                                              ? ext.accentPrimary
                                              : ext.sectionBg,
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: active
                                                ? ext.accentPrimary
                                                : ext.dividerColor,
                                          ),
                                        ),
                                        child: Text(
                                          filter.label,
                                          style: TextStyle(
                                            color: active
                                                ? Colors.white
                                                : ext.textSecondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            GestureDetector(
                              onTap: _controller.selectionMode
                                  ? _controller.clearSelection
                                  : null,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _controller.selectionMode
                                      ? ext.accentPrimary
                                      : ext.sectionBg,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: _controller.selectionMode
                                        ? ext.accentPrimary
                                        : ext.dividerColor,
                                  ),
                                ),
                                child: Text(
                                  _controller.selectionMode ? 'Done' : 'Select',
                                  style: TextStyle(
                                    color: _controller.selectionMode
                                        ? Colors.white
                                        : ext.textSecondary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_controller.lastError != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: _ErrorCard(message: _controller.lastError!),
                        ),
                      ),
                    if (_controller.isLoading && _controller.entries.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (sections.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyVaultState(ext: ext),
                      )
                    else
                      ...sections.expand((section) sync* {
                        yield SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  section.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: ext.textSecondary,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _controller.selectAll(section.allEntries),
                                  child: const Text('Select All'),
                                ),
                              ],
                            ),
                          ),
                        );
                        if (section.media.isNotEmpty) {
                          yield SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 4,
                                    mainAxisSpacing: 4,
                                  ),
                              delegate: SliverChildBuilderDelegate((
                                context,
                                index,
                              ) {
                                final entry = section.media[index];
                                return _MediaTile(
                                  entry: entry,
                                  ext: ext,
                                  isSelected: _controller.isSelected(entry),
                                  selectionMode: _controller.selectionMode,
                                  onTap: () => _onEntryTap(entry),
                                  onLongPress: () => _onEntryLongPress(entry),
                                );
                              }, childCount: section.media.length),
                            ),
                          );
                        }
                        if (section.files.isNotEmpty) {
                          yield SliverToBoxAdapter(
                            child: Container(
                              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              decoration: BoxDecoration(
                                color: ext.sectionBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: section.files
                                    .map((entry) {
                                      return Column(
                                        children: [
                                          _FileTile(
                                            entry: entry,
                                            ext: ext,
                                            selected: _controller.isSelected(
                                              entry,
                                            ),
                                            selectionMode:
                                                _controller.selectionMode,
                                            onTap: () => _onEntryTap(entry),
                                            onLongPress: () =>
                                                _onEntryLongPress(entry),
                                          ),
                                          if (entry != section.files.last)
                                            Divider(
                                              height: 1,
                                              indent: 60,
                                              color: ext.dividerColor,
                                            ),
                                        ],
                                      );
                                    })
                                    .toList(growable: false),
                              ),
                            ),
                          );
                        }
                      }),
                    if (_controller.isLoadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 110)),
                  ],
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: 16,
                right: 16,
                bottom: _controller.selectionMode ? 8 : -88,
                child: _SelectionPill(
                  count: _controller.selectedEntries.length,
                  ext: ext,
                  onDismiss: _controller.clearSelection,
                  onDownload: _downloadSelected,
                  onDelete: _deleteSelected,
                  onRename: _renameSelected,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showUploadSheet() async {
    final choice = await showGlassSheet<_UploadChoice>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: const Text('Upload Files'),
              onTap: () => Navigator.of(context).pop(_UploadChoice.files),
            ),
            ListTile(
              leading: const Icon(Icons.drive_folder_upload_rounded),
              title: const Text('Upload Folder'),
              onTap: () => Navigator.of(context).pop(_UploadChoice.folder),
            ),
          ],
        ),
      ),
    );

    if (choice == null) {
      return;
    }

    try {
      if (choice == _UploadChoice.files) {
        final result = await FilePicker.platform.pickFiles(allowMultiple: true);
        final paths =
            result?.files
                .map((file) => file.path)
                .whereType<String>()
                .toList(growable: false) ??
            const [];
        if (paths.isEmpty) {
          return;
        }
        await _controller.uploadFiles(paths);
      } else {
        final folderPath = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'Select folder to upload',
        );
        if (folderPath == null || folderPath.isEmpty) {
          return;
        }
        await _controller.uploadFolder(folderPath);
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _onEntryTap(VaultEntry entry) async {
    if (_controller.selectionMode) {
      _controller.toggleSelection(entry);
      return;
    }

    try {
      if (entry.isFolder) {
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
            builder: (_) =>
                MediaViewerScreen(message: _entryToMessage(updated)),
          ),
        );
        return;
      }

      final savedPath = await _controller.restoreEntry(entry);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Saved to $savedPath')));
    } catch (error) {
      _showError(error);
    }
  }

  void _onEntryLongPress(VaultEntry entry) {
    HapticFeedback.mediumImpact();
    _controller.toggleSelection(entry);
  }

  Future<void> _downloadSelected() async {
    try {
      final directory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select download location',
      );
      if (directory == null || directory.isEmpty) {
        return;
      }
      await _controller.downloadSelected(destinationDirectory: directory);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteSelected() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete selected items'),
        content: const Text(
          'This removes the selected files from Saved Messages and from the Zenogram vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await _controller.deleteSelected();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _renameSelected() async {
    final selected = _controller.selectedEntries;
    if (selected.length != 1) {
      return;
    }
    final nameController = TextEditingController(text: selected.single.title);
    try {
      final saved = await showGlassDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Rename'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            maxLength: 128,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Enter a name.')),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (saved != true) {
        return;
      }
      try {
        await _controller.renameSelected(nameController.text);
      } catch (error) {
        _showError(error);
      }
    } finally {
      nameController.dispose();
    }
  }

  void _handleScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      unawaited(_controller.loadMore());
    }
  }

  void _showError(Object error) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(presentableError(error))));
  }

  List<_StorageSection> _buildSections(List<VaultEntry> entries) {
    final groups = <String, List<VaultEntry>>{};
    for (final entry in entries) {
      final key = _sectionLabel(entry.dateSeconds);
      groups.putIfAbsent(key, () => <VaultEntry>[]).add(entry);
    }

    return groups.entries
        .map((entry) {
          final media = entry.value
              .where((item) => item.isMedia || item.isFolder)
              .toList(growable: false);
          final files = entry.value
              .where((item) => !item.isMedia && !item.isFolder)
              .toList(growable: false);
          return _StorageSection(label: entry.key, media: media, files: files);
        })
        .toList(growable: false);
  }

  String _sectionLabel(int timestamp) {
    if (timestamp <= 0) {
      return 'Unknown Date';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    if (_sameDay(date, now)) {
      return 'Today';
    }
    if (_sameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return '${_monthName(date.month)} ${date.day}, ${date.year}';
  }

  bool _sameDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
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

class _StorageSection {
  const _StorageSection({
    required this.label,
    required this.media,
    required this.files,
  });

  final String label;
  final List<VaultEntry> media;
  final List<VaultEntry> files;

  List<VaultEntry> get allEntries => [...media, ...files];
}

class _EmptyVaultState extends StatelessWidget {
  const _EmptyVaultState({required this.ext});

  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: ext.sectionBg,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: ext.dividerColor),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: 38,
                color: ext.accentPrimary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Nothing here yet',
              style: TextStyle(
                color: ext.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Upload files or folders to start your vault.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ext.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransfersCard extends StatelessWidget {
  const _TransfersCard({required this.transfers});

  final List<VaultTransfer> transfers;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Container(
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: transfers
            .take(4)
            .map((transfer) {
              final color = switch (transfer.status) {
                VaultTransferStatus.failed => ext.accentDanger,
                VaultTransferStatus.completed => ext.accentSuccess,
                _ => ext.accentPrimary,
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          transfer.kind == VaultTransferKind.upload
                              ? Icons.upload_rounded
                              : Icons.download_rounded,
                          size: 18,
                          color: color,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            transfer.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ext.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${(transfer.progress * 100).round()}%',
                          style: TextStyle(
                            color: ext.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: transfer.status == VaultTransferStatus.failed
                          ? 1
                          : transfer.progress,
                      color: color,
                      backgroundColor: ext.surfaceRaised,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    if (transfer.detail != null ||
                        transfer.errorMessage != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        transfer.errorMessage ?? transfer.detail!,
                        style: TextStyle(
                          color: transfer.errorMessage == null
                              ? ext.textSecondary
                              : ext.accentDanger,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ext.accentDanger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: ext.accentDanger,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.entry,
    required this.ext,
    required this.isSelected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
  });

  final VaultEntry entry;
  final ZThemeExtension ext;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final previewPath = entry.localPath;
    final showImage =
        entry.kind == VaultEntryKind.image &&
        previewPath != null &&
        File(previewPath).existsSync();

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (showImage)
              Image.file(File(previewPath), fit: BoxFit.cover)
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ext.accentSecondary, ext.accentPrimary],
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
                    Colors.black.withValues(alpha: 0.48),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(switch (entry.kind) {
                        VaultEntryKind.folder => Icons.folder_rounded,
                        VaultEntryKind.video => Icons.play_circle_fill_rounded,
                        _ => Icons.image_rounded,
                      }, color: Colors.white),
                      if (selectionMode)
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? ext.accentPrimary
                                : Colors.transparent,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                    ],
                  ),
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

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.entry,
    required this.ext,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
  });

  final VaultEntry entry;
  final ZThemeExtension ext;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? ext.accentPrimary : ext.surfaceRaised,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                selected
                    ? Icons.check_rounded
                    : switch (entry.kind) {
                        VaultEntryKind.audio => Icons.audiotrack_rounded,
                        VaultEntryKind.document => Icons.description_rounded,
                        _ => Icons.insert_drive_file_rounded,
                      },
                color: selected ? Colors.white : ext.textPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _formatSize(entry.sizeBytes),
                    style: TextStyle(color: ext.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
}

class _SelectionPill extends StatelessWidget {
  const _SelectionPill({
    required this.count,
    required this.ext,
    required this.onDismiss,
    required this.onDownload,
    required this.onDelete,
    required this.onRename,
  });

  final int count;
  final ZThemeExtension ext;
  final VoidCallback onDismiss;
  final Future<void> Function() onDownload;
  final Future<void> Function() onDelete;
  final Future<void> Function() onRename;

  @override
  Widget build(BuildContext context) {
    final reduceGlass = ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;
    return GlassSurface(
      blurEnabled: !reduceGlass,
      sigma: 20,
      borderRadius: BorderRadius.circular(32),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: reduceGlass
              ? ext.sectionBg
              : ext.isDark
              ? Colors.black.withValues(alpha: 0.52)
              : Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: ext.isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.72),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                size: 20,
                color: ext.textSecondary,
              ),
            ),
            Expanded(
              child: Text(
                '$count selected',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: ext.textPrimary,
                ),
              ),
            ),
            if (count == 1)
              IconButton(
                onPressed: onRename,
                icon: Icon(Icons.edit_rounded, color: ext.textSecondary),
                tooltip: 'Rename',
              ),
            IconButton(
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline_rounded, color: ext.accentDanger),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.download_rounded, size: 16),
                label: const Text('Download'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatteryCard extends StatelessWidget {
  const _BatteryCard({required this.ext});

  final ZThemeExtension ext;

  Future<void> _openBatterySettings() async {
    try {
      await AppSettings.openAppSettings(
        type: AppSettingsType.batteryOptimization,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ext.accentWarning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.battery_saver_rounded, color: ext.accentWarning),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Large transfer running. Disable battery optimization so '
              'uploads keep going in the background.',
              style: TextStyle(
                color: ext.textSecondary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
          TextButton(
            onPressed: _openBatterySettings,
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
  }
}

enum _UploadChoice { files, folder }
