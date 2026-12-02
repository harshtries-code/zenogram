import 'dart:io';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/contacts/domain/new_chat_form.dart';
import 'package:zenogram/features/messages/data/telegram_message_repository.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/features/chats/application/chat_list_controller.dart';
import 'package:zenogram/features/chats/data/chat_notification_repository.dart';
import 'package:zenogram/features/chats/data/chat_read_repository.dart';
import 'package:zenogram/features/chats/domain/chat_history.dart';
import 'package:zenogram/features/chats/domain/chat_mute.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';
import 'package:zenogram/ui/screens/contacts_screen.dart';
import 'package:zenogram/ui/screens/folder_editor_screen.dart';
import 'package:zenogram/ui/screens/stories_screen.dart';
import 'package:zenogram/ui/screens/story_viewer_screen.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key, this.onOpenSearch, this.onOpenStorage});

  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenStorage;

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final ChatListController _controller = ChatListController.instance();
  final StoriesController _storiesController = StoriesController.instance();

  @override
  void initState() {
    super.initState();
    _storiesController.initialize();
  }

  Future<void> _openChatActions(
    BuildContext context,
    ChatSummary chat,
    ZThemeExtension ext,
  ) async {
    final choice = await showGlassSheet<_ChatListAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            if (chat.unreadCount > 0)
              _ChatListActionTile(
                icon: Icons.done_all_rounded,
                label: 'Mark as read',
                onTap: () =>
                    Navigator.of(context).pop(_ChatListAction.markRead),
              ),
            _ChatListActionTile(
              icon: chat.isPinned
                  ? Icons.push_pin_outlined
                  : Icons.push_pin_rounded,
              label: chat.isPinned ? 'Unpin' : 'Pin',
              onTap: () => Navigator.of(context).pop(_ChatListAction.pin),
            ),
            _ChatListActionTile(
              icon: chat.isMuted
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              label: chat.isMuted ? 'Unmute' : 'Mute',
              onTap: () => Navigator.of(context).pop(_ChatListAction.mute),
            ),
            _ChatListActionTile(
              icon: chat.isArchived
                  ? Icons.unarchive_rounded
                  : Icons.archive_rounded,
              label: chat.isArchived ? 'Unarchive' : 'Archive',
              onTap: () => Navigator.of(context).pop(_ChatListAction.archive),
            ),
            _ChatListActionTile(
              icon: Icons.delete_sweep_outlined,
              label: 'Clear history',
              onTap: () =>
                  Navigator.of(context).pop(_ChatListAction.clearHistory),
            ),
            _ChatListActionTile(
              icon: shouldLeaveOnDelete(chat.type)
                  ? Icons.logout_rounded
                  : Icons.delete_outline_rounded,
              label: switch (chat.type) {
                TelegramConversationType.group => 'Leave group',
                TelegramConversationType.channel => 'Leave channel',
                _ => 'Delete chat',
              },
              destructive: true,
              onTap: () =>
                  Navigator.of(context).pop(_ChatListAction.deleteChat),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) {
      return;
    }
    try {
      switch (choice) {
        case _ChatListAction.markRead:
          await TelegramChatReadRepository.instance().markChatRead(chat.chatId);
        case _ChatListAction.pin:
          await _controller.togglePin(chat);
        case _ChatListAction.mute:
          if (chat.isMuted) {
            await _controller.toggleMute(chat);
          } else {
            await _muteForDuration(context, chat);
          }
        case _ChatListAction.archive:
          await _controller.toggleArchive(chat);
        case _ChatListAction.clearHistory:
          await _confirmHistoryAction(context, chat, removeFromChatList: false);
        case _ChatListAction.deleteChat:
          await _confirmHistoryAction(context, chat, removeFromChatList: true);
      }
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(presentableError(error))));
    }
  }

  Future<void> _muteForDuration(BuildContext context, ChatSummary chat) async {
    final seconds = await showGlassSheet<int>(
      context: context,
      builder: (sheetContext) {
        final ext = Theme.of(sheetContext).extension<ZThemeExtension>()!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mute "${chat.title}"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ext.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                for (final option in muteDurationOptions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Mute for ${formatMuteDuration(option)}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(sheetContext).pop(option),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (seconds == null || !context.mounted) {
      return;
    }
    try {
      await TelegramChatNotificationRepository.instance().setMuteFor(
        chatId: chat.chatId,
        seconds: seconds,
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(presentableError(error))));
    }
  }

  Future<void> _confirmHistoryAction(
    BuildContext context,
    ChatSummary chat, {
    required bool removeFromChatList,
  }) async {
    final leaving = removeFromChatList && shouldLeaveOnDelete(chat.type);
    final canRevoke = !leaving && supportsHistoryRevoke(chat.type);
    var revoke = false;
    final repo = TelegramMessageRepository.instance();
    final actionLabel = leaving
        ? 'Leave'
        : removeFromChatList
        ? 'Delete'
        : 'Clear';
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text(
            leaving
                ? 'Leave "${chat.title}"?'
                : removeFromChatList
                ? 'Delete "${chat.title}"?'
                : 'Clear history with "${chat.title}"?',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leaving
                    ? 'You will leave this chat and it will disappear from your chat list.'
                    : removeFromChatList
                    ? 'This chat will be removed from your chat list.'
                    : 'All messages in this chat will be deleted.',
              ),
              if (canRevoke)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('Also delete for ${chat.title}'),
                  value: revoke,
                  onChanged: (value) => setState(() => revoke = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    try {
      if (leaving) {
        await repo.leaveChat(chat.chatId);
      } else if (removeFromChatList) {
        await repo.deleteChat(chat.chatId, revoke: revoke);
      } else {
        await repo.clearChatHistory(chat.chatId, revoke: revoke);
      }
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(presentableError(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPad = MediaQuery.of(context).padding.bottom + 90;

    return AnimatedBuilder(
      animation: Listenable.merge([_controller, _storiesController]),
      builder: (context, _) {
        final chats = _controller.visibleChats;
        final storyPreviews = _storiesController.previews;
        final topPad = MediaQuery.of(context).padding.top + 56;

        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          extendBodyBehindAppBar: true,
          appBar: ZenogramAppBar(onTransferTap: widget.onOpenStorage),
          body: NotificationListener<ScrollEndNotification>(
            onNotification: (notification) {
              if (notification.metrics.pixels >=
                  notification.metrics.maxScrollExtent - 80) {
                _controller.loadMore();
              }
              return false;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 0),
                    child: GestureDetector(
                      onTap: widget.onOpenSearch,
                      child: _SearchPill(ext: ext, label: 'Search'),
                    ),
                  ),
                ),
                if (storyPreviews.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: _StoryStrip(
                        previews: storyPreviews,
                        onOpenPreview: _openStoryPreview,
                        onOpenStoriesHub: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StoriesScreen(),
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      storyPreviews.isNotEmpty ? 16 : 12,
                      16,
                      0,
                    ),
                    child: _FolderStrip(
                      controller: _controller,
                      onCreateFolder: () => _openFolderEditor(null, null),
                      onEditFolder: (folder) =>
                          _openFolderEditor(folder.folderId, folder.title),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: _TypeFilterStrip(controller: _controller),
                  ),
                ),
                switch (_controller.status) {
                  ChatListStatus.ready => SliverPadding(
                    padding: EdgeInsets.only(bottom: bottomPad),
                    sliver: SliverList.builder(
                      itemCount:
                          chats.length + (_controller.isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == chats.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                ),
                              ),
                            ),
                          );
                        }

                        final chat = chats[index];
                        return _ChatTile(
                          chat: chat,
                          ext: ext,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatThreadScreen(chat: chat),
                            ),
                          ),
                          onLongPress: () =>
                              _openChatActions(context, chat, ext),
                        );
                      },
                    ),
                  ),
                  ChatListStatus.empty => SliverToBoxAdapter(
                    child: _StateCard(
                      ext: ext,
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No chats loaded yet',
                      message:
                          'No Telegram chats are available for this account yet.',
                    ),
                  ),
                  ChatListStatus.configurationMissing => SliverToBoxAdapter(
                    child: _StateCard(
                      ext: ext,
                      icon: Icons.key_off_rounded,
                      title: 'Telegram keys are missing',
                      message:
                          'Add TELEGRAM_API_ID and TELEGRAM_API_HASH before the real chat list can load.',
                    ),
                  ),
                  ChatListStatus.unsupportedPlatform => SliverToBoxAdapter(
                    child: _StateCard(
                      ext: ext,
                      icon: Icons.devices_other_rounded,
                      title: 'Platform not wired',
                      message:
                          'This build currently exposes the live Telegram chat slice only on Android.',
                    ),
                  ),
                  ChatListStatus.signedOut => SliverToBoxAdapter(
                    child: _StateCard(
                      ext: ext,
                      icon: Icons.lock_outline_rounded,
                      title: 'Sign in to load chats',
                      message:
                          'The chat list is connected to the real auth state and will populate after Telegram login.',
                    ),
                  ),
                  ChatListStatus.error => SliverToBoxAdapter(
                    child: _StateCard(
                      ext: ext,
                      icon: Icons.error_outline_rounded,
                      title: 'Chat list unavailable',
                      message: _controller.errorMessage == null
                          ? 'An unknown error blocked chat loading.'
                          : presentableError(_controller.errorMessage!),
                    ),
                  ),
                  ChatListStatus.bootstrapping || ChatListStatus.loading =>
                    SliverToBoxAdapter(child: _LoadingState(ext: ext)),
                },
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _openNewChatSheet,
            tooltip: 'New chat',
            child: const Icon(Icons.chat_rounded),
          ),
        );
      },
    );
  }

  Future<void> _openFolderEditor(int? folderId, String? title) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            FolderEditorScreen(folderId: folderId, folderTitle: title),
      ),
    );
    if (changed != true || !mounted) {
      return;
    }
    final selected = _controller.selectedFolderId;
    if (selected != null &&
        !_controller.availableFolders.any(
          (folder) => folder.folderId == selected,
        )) {
      _controller.selectFolder(null);
    }
  }

  Future<void> _openNewChatSheet() async {
    final chat = await showGlassSheet<ChatSummary>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _NewChatSheet(),
    );
    if (chat == null || !mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatThreadScreen(chat: chat)),
    );
  }

  Future<void> _openStoryPreview(StoryPreview preview) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(preview: preview),
      ),
    );
  }
}

class _NewChatSheet extends StatefulWidget {
  const _NewChatSheet();

  @override
  State<_NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends State<_NewChatSheet> {
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();

  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _phoneController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  Future<void> _lookupUsername() async {
    final error = validateUsername(_usernameController.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    ChatSummary? chat;
    try {
      chat = await TelegramChatRepository.instance().resolvePublicChat(
        normalizeUsername(_usernameController.text),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = presentableError(error);
          _busy = false;
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (chat == null) {
      setState(() {
        _error = 'No Telegram user has that username.';
        _busy = false;
      });
      return;
    }
    Navigator.of(context).pop(chat);
  }

  Future<void> _addContact() async {
    final error = validateNewContact(
      phoneNumber: _phoneController.text,
      firstName: _firstNameController.text,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    ChatSummary? chat;
    try {
      chat = await TelegramChatRepository.instance().importContact(
        phoneNumber: normalizePhoneNumber(_phoneController.text),
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = presentableError(error);
          _busy = false;
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (chat == null) {
      setState(() {
        _error = 'That number is not on Telegram yet.';
        _busy = false;
      });
      return;
    }
    Navigator.of(context).pop(chat);
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'New chat',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ext.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ContactsScreen(),
                            ),
                          );
                        },
                  icon: const Icon(Icons.contacts_rounded, size: 18),
                  label: const Text('Contacts'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _usernameController,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Username',
                hintText: '@username',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _lookupUsername(),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: _busy ? null : _lookupUsername,
                child: const Text('Find by username'),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Or add a contact',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ext.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phoneController,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '+1 555 123 4567',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _firstNameController,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'First name',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lastNameController,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Last name',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _addContact,
                child: Text(_busy ? 'Working…' : 'Add and open chat'),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FolderStrip extends StatelessWidget {
  const _FolderStrip({
    required this.controller,
    required this.onCreateFolder,
    required this.onEditFolder,
  });

  final ChatListController controller;
  final VoidCallback onCreateFolder;
  final void Function(ChatFolderSummary folder) onEditFolder;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final folders = controller.availableFolders;

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _Chip(
              active: controller.selectedFolderId == null,
              label: 'All Chats',
              ext: ext,
              onTap: () => controller.selectFolder(null),
            );
          }
          if (index == folders.length + 1) {
            return _Chip(
              active: false,
              label: '+ New',
              ext: ext,
              onTap: onCreateFolder,
            );
          }
          final folder = folders[index - 1];
          return _Chip(
            active: controller.selectedFolderId == folder.folderId,
            label: folder.title,
            ext: ext,
            onTap: () => controller.selectFolder(folder.folderId),
            onLongPress: folder.isArchived ? null : () => onEditFolder(folder),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemCount: folders.length + 2,
      ),
    );
  }
}

class _TypeFilterStrip extends StatelessWidget {
  const _TypeFilterStrip({required this.controller});

  final ChatListController controller;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final filters = ChatListFilter.values;

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final filter = filters[index];
          return _Chip(
            active: controller.filter == filter,
            label: filter.label,
            ext: ext,
            onTap: () => controller.setFilter(filter),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemCount: filters.length,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.active,
    required this.label,
    required this.ext,
    required this.onTap,
    this.onLongPress,
  });

  final bool active;
  final String label;
  final ZThemeExtension ext;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? ext.accentPrimary : ext.sectionBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? ext.accentPrimary : ext.dividerColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : ext.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.ext, required this.label});

  final ZThemeExtension ext;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: ext.shadowColor.withValues(alpha: ext.isDark ? 0.24 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(Icons.search_rounded, size: 20, color: ext.textSecondary),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 16, color: ext.textSecondary)),
        ],
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.ext});

  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
      child: Column(
        children: [
          const CircularProgressIndicator(strokeWidth: 2.6),
          const SizedBox(height: 16),
          Text(
            'Loading chats',
            style: TextStyle(
              color: ext.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Preparing your Telegram conversations.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ext.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.ext,
    required this.icon,
    required this.title,
    required this.message,
  });

  final ZThemeExtension ext;
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: ext.sectionBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: ext.shadowColor.withValues(
                alpha: ext.isDark ? 0.22 : 0.06,
              ),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ext.accentPrimary.withValues(alpha: 0.14),
              ),
              child: Icon(icon, color: ext.accentPrimary, size: 26),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: ext.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    required this.chat,
    required this.ext,
    required this.onTap,
    this.onLongPress,
  });

  final ChatSummary chat;
  final ZThemeExtension ext;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final chatTypeIcon = switch (chat.type) {
      TelegramConversationType.group => Icons.group_rounded,
      TelegramConversationType.channel => Icons.campaign_rounded,
      TelegramConversationType.bot => Icons.smart_toy_rounded,
      TelegramConversationType.privateChat => null,
    };

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            _ChatAvatar(chat: chat),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (chatTypeIcon != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            chatTypeIcon,
                            size: 16,
                            color: ext.textSecondary,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: chat.unreadCount > 0
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: ext.textPrimary,
                          ),
                        ),
                      ),
                      if (chat.isMuted)
                        Padding(
                          padding: const EdgeInsets.only(left: 4, right: 4),
                          child: Icon(
                            Icons.volume_off_rounded,
                            size: 14,
                            color: ext.textSecondary,
                          ),
                        ),
                      Text(
                        chat.timestampLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: chat.unreadCount > 0
                              ? ext.accentPrimary
                              : ext.textSecondary,
                          fontWeight: chat.unreadCount > 0
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: chat.hasDraft
                            ? Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Draft: ',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: ext.accentPrimary,
                                      ),
                                    ),
                                    TextSpan(
                                      text: chat.preview,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: ext.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : Text(
                                chat.preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: ext.textSecondary,
                                ),
                              ),
                      ),
                      if (chat.isPinned && chat.unreadCount == 0)
                        Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: ext.textSecondary,
                        ),
                      if (chat.unreadCount > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: chat.isMuted
                                ? ext.textSecondary.withValues(alpha: 0.5)
                                : ext.accentPrimary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            chat.unreadCount > 99
                                ? '99+'
                                : '${chat.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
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

class _StoryStrip extends StatelessWidget {
  const _StoryStrip({
    required this.previews,
    required this.onOpenPreview,
    required this.onOpenStoriesHub,
  });

  final List<StoryPreview> previews;
  final Future<void> Function(StoryPreview preview) onOpenPreview;
  final VoidCallback onOpenStoriesHub;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return SizedBox(
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: previews.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return InkWell(
              onTap: onOpenStoriesHub,
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: 80,
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ext.sectionBg,
                        border: Border.all(color: ext.dividerColor),
                      ),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: ext.accentPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Stories',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ext.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final preview = previews[index - 1];
          return InkWell(
            onTap: () => onOpenPreview(preview),
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              width: 80,
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: preview.unreadCount > 0
                            ? [ext.accentPrimary, ext.accentSecondary]
                            : [
                                ext.textSecondary.withValues(alpha: 0.4),
                                ext.textSecondary.withValues(alpha: 0.25),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ext.sectionBg,
                      ),
                      child: Center(
                        child: Text(
                          preview.senderAvatarLabel,
                          style: TextStyle(
                            color: ext.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    preview.senderTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ext.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.chat});

  final ChatSummary chat;

  @override
  Widget build(BuildContext context) {
    final photoPath = chat.photoPath;
    if (photoPath == null || photoPath.isEmpty) {
      return Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: chat.avatarColor,
        ),
        child: Center(
          child: Text(
            chat.avatarLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: chat.avatarColor,
        image: DecorationImage(
          image: FileImage(File(photoPath)),
          fit: BoxFit.cover,
          onError: (_, _) {},
        ),
      ),
    );
  }
}

enum _ChatListAction { markRead, pin, mute, archive, clearHistory, deleteChat }

class _ChatListActionTile extends StatelessWidget {
  const _ChatListActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final color = destructive ? ext.accentDanger : ext.textPrimary;
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      onTap: onTap,
    );
  }
}
