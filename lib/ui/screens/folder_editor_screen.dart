import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/folders/application/folder_editor_controller.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';

class FolderEditorScreen extends StatefulWidget {
  const FolderEditorScreen({super.key, this.folderId, this.folderTitle});

  final int? folderId;
  final String? folderTitle;

  @override
  State<FolderEditorScreen> createState() => _FolderEditorScreenState();
}

class _FolderEditorScreenState extends State<FolderEditorScreen> {
  late final FolderEditorController _controller;
  late final TextEditingController _titleController;
  final TextEditingController _filterController = TextEditingController();
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _controller = FolderEditorController.forFolder(widget.folderId);
    _titleController = TextEditingController(text: widget.folderTitle ?? '');
    _filterController.addListener(() {
      setState(() => _filter = _filterController.text.trim().toLowerCase());
    });
    _controller.load().then((_) {
      if (!mounted) {
        return;
      }
      if (_titleController.text.isEmpty) {
        _titleController.text = _controller.draft.title;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _filterController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final draft = _controller.draft;
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: FrostedAppBar(
            title: Text(
              widget.folderId == null ? 'New folder' : 'Edit folder',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: _controller.isBusy ? null : _save,
                child: Text(_controller.isBusy ? 'Saving…' : 'Save'),
              ),
            ],
          ),
          body: _controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    TextField(
                      controller: _titleController,
                      maxLength: 12,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Folder name',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) =>
                          _controller.updateDraft(draft.copyWith(title: value)),
                    ),
                    const SizedBox(height: 8),
                    _SectionLabel(ext: ext, label: 'Include chat types'),
                    _SwitchRow(
                      ext: ext,
                      label: 'Contacts',
                      value: draft.includeContacts,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(includeContacts: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Non-contacts',
                      value: draft.includeNonContacts,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(includeNonContacts: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Bots',
                      value: draft.includeBots,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(includeBots: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Groups',
                      value: draft.includeGroups,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(includeGroups: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Channels',
                      value: draft.includeChannels,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(includeChannels: value),
                      ),
                    ),
                    _SectionLabel(ext: ext, label: 'Always exclude'),
                    _SwitchRow(
                      ext: ext,
                      label: 'Muted chats',
                      value: draft.excludeMuted,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(excludeMuted: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Read chats',
                      value: draft.excludeRead,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(excludeRead: value),
                      ),
                    ),
                    _SwitchRow(
                      ext: ext,
                      label: 'Archived chats',
                      value: draft.excludeArchived,
                      onChanged: (value) => _controller.updateDraft(
                        draft.copyWith(excludeArchived: value),
                      ),
                    ),
                    _SectionLabel(ext: ext, label: 'Chats'),
                    TextField(
                      controller: _filterController,
                      decoration: const InputDecoration(
                        labelText: 'Filter chats',
                        prefixIcon: Icon(Icons.search_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ChatPickList(
                      ext: ext,
                      title: 'Always include',
                      chats: _filteredChats(),
                      picked: draft.includedChatIds.toSet(),
                      onToggle: (chatId, picked) {
                        final next = draft.includedChatIds.toSet();
                        if (picked) {
                          next.add(chatId);
                        } else {
                          next.remove(chatId);
                        }
                        _controller.updateDraft(
                          draft.copyWith(
                            includedChatIds: next.toList(growable: false),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _ChatPickList(
                      ext: ext,
                      title: 'Never include',
                      chats: _filteredChats(),
                      picked: draft.excludedChatIds.toSet(),
                      onToggle: (chatId, picked) {
                        final next = draft.excludedChatIds.toSet();
                        if (picked) {
                          next.add(chatId);
                        } else {
                          next.remove(chatId);
                        }
                        _controller.updateDraft(
                          draft.copyWith(
                            excludedChatIds: next.toList(growable: false),
                          ),
                        );
                      },
                    ),
                    if (widget.folderId != null) ...[
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _controller.isBusy ? null : _delete,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: ext.accentDanger,
                        ),
                        label: Text(
                          'Delete folder',
                          style: TextStyle(color: ext.accentDanger),
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }

  List<ChatSummary> _filteredChats() {
    final chats = TelegramChatRepository.instance().currentChats;
    if (_filter.isEmpty) {
      return chats;
    }
    return chats
        .where((chat) => chat.title.toLowerCase().contains(_filter))
        .toList(growable: false);
  }

  Future<void> _save() async {
    _controller.updateDraft(
      _controller.draft.copyWith(title: _titleController.text),
    );
    final saved = await _controller.save();
    if (!mounted) {
      return;
    }
    if (saved) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          presentableError(_controller.lastError ?? 'Something went wrong.'),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete folder?'),
        content: const Text(
          'Chats stay where they are; only the folder is removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final deleted = await _controller.delete();
    if (!mounted) {
      return;
    }
    if (deleted) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          presentableError(_controller.lastError ?? 'Something went wrong.'),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.ext, required this.label});

  final ZThemeExtension ext;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4, left: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ext.textSecondary,
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.ext,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final ZThemeExtension ext;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(label, style: TextStyle(color: ext.textPrimary)),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _ChatPickList extends StatelessWidget {
  const _ChatPickList({
    required this.ext,
    required this.title,
    required this.chats,
    required this.picked,
    required this.onToggle,
  });

  final ZThemeExtension ext;
  final String title;
  final List<ChatSummary> chats;
  final Set<int> picked;
  final void Function(int chatId, bool picked) onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              '$title (${picked.length})',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ext.textSecondary,
              ),
            ),
          ),
          if (chats.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'No chats match.',
                style: TextStyle(fontSize: 14, color: ext.textSecondary),
              ),
            )
          else
            for (final chat in chats)
              CheckboxListTile(
                value: picked.contains(chat.chatId),
                onChanged: (value) => onToggle(chat.chatId, value ?? false),
                title: Text(
                  chat.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
              ),
        ],
      ),
    );
  }
}
