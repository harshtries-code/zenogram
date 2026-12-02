import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/navigation/telegram_link.dart';
import 'package:zenogram/features/messages/domain/auto_delete_timer.dart';
import 'package:zenogram/features/messages/domain/poll_composer.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/ui/screens/group_info_screen.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/messages/domain/message_entity.dart';
import 'package:zenogram/features/playback/application/voice_playback_controller.dart';
import 'package:zenogram/features/playback/data/audio_player_port.dart';
import 'package:zenogram/features/messages/domain/message_poll.dart';
import 'package:zenogram/features/messages/domain/message_reaction.dart';
import 'package:zenogram/features/messages/domain/message_scheduling.dart';
import 'package:zenogram/features/messages/domain/reaction_choice.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/features/stickers/application/sticker_picker_controller.dart';
import 'package:zenogram/features/stickers/data/telegram_sticker_repository.dart';
import 'package:zenogram/features/stickers/domain/sticker_models.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/ui/common/glass_surface.dart';
import 'package:zenogram/ui/common/measured_size.dart';
import 'package:zenogram/ui/common/external_links.dart';
import 'package:zenogram/features/messages/domain/link_preview.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/data/chat_invite_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_history.dart';
import 'package:zenogram/features/chats/domain/chat_invite.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/application/chat_thread_controller.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/ui/screens/media_viewer_screen.dart';
import 'package:zenogram/ui/screens/story_viewer_screen.dart';

class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({super.key, required this.chat, this.jumpToMessageId});

  final ChatSummary chat;
  final int? jumpToMessageId;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  late final ChatThreadController _controller;
  late final VoicePlaybackController _playback;
  final TextEditingController _composerController = TextEditingController();
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();

  @override
  void initState() {
    super.initState();
    _controller = ChatThreadController.forChat(widget.chat);
    _playback = VoicePlaybackController(port: JustAudioPort());
    unawaited(_initializeThread());
    _itemPositionsListener.itemPositions.addListener(_handlePositions);
    TelegramServiceLocator.instance.runtime.addListener(_handleRuntimeChanged);
    _composerController.addListener(() {
      _controller.updateDraft(_composerController.text);
    });
  }

  void _handleRuntimeChanged() {
    unawaited(_playback.stop());
  }

  Future<void> _initializeThread() async {
    await _controller.initialize();
    if (!mounted) {
      return;
    }
    if (_controller.draftText.isNotEmpty && _composerController.text.isEmpty) {
      _composerController.text = _controller.draftText;
      _composerController.selection = TextSelection.fromPosition(
        TextPosition(offset: _composerController.text.length),
      );
    }
    final jumpToMessageId = widget.jumpToMessageId;
    if (jumpToMessageId != null) {
      await _jumpToMessage(jumpToMessageId);
    }
  }

  @override
  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(
      _handleRuntimeChanged,
    );
    _composerController.dispose();
    _playback.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handlePositions() {
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty || _controller.messages.isEmpty) {
      return;
    }
    var maxIndex = 0;
    for (final position in positions) {
      if (position.index > maxIndex) {
        maxIndex = position.index;
      }
    }
    if (maxIndex >= _controller.messages.length - 5) {
      _controller.loadOlderMessages();
    }
  }

  Future<void> _jumpToStart() async {
    await _controller.loadAllOlderMessages();
    if (!mounted || _controller.messages.isEmpty) {
      return;
    }
    try {
      _itemScrollController.jumpTo(index: _controller.messages.length - 1);
    } catch (_) {}
  }

  String get _deleteLabel {
    return switch (widget.chat.type) {
      TelegramConversationType.group => 'Leave group',
      TelegramConversationType.channel => 'Leave channel',
      _ => 'Delete chat',
    };
  }

  Future<void> _clearHistory() async {
    var revoke = false;
    final canRevoke = supportsHistoryRevoke(widget.chat.type);
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Clear history?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This deletes all messages in "${widget.chat.title}" for you. '
                'This cannot be undone.',
              ),
              if (canRevoke)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('Also delete for ${widget.chat.title}'),
                  value: revoke,
                  onChanged: (value) => setState(() => revoke = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Clear'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await _controller.clearHistory(revoke: revoke);
    }
  }

  Future<void> _deleteOrLeave() async {
    var revoke = false;
    final canRevoke =
        !shouldLeaveOnDelete(widget.chat.type) &&
        supportsHistoryRevoke(widget.chat.type);
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('$_deleteLabel?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This removes "${widget.chat.title}" from your chats. '
                'This cannot be undone.',
              ),
              if (canRevoke)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text('Also delete for ${widget.chat.title}'),
                  value: revoke,
                  onChanged: (value) => setState(() => revoke = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(_deleteLabel),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final done = await _controller.deleteOrLeave(revoke: revoke);
    if (done && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _toggleBlock() async {
    await _controller.toggleBlock();
  }

  Future<void> _jumpToMessage(int messageId) async {
    final index = await _controller.jumpToMessage(messageId);
    if (!mounted || index < 0 || index >= _controller.messages.length) {
      return;
    }
    try {
      await _itemScrollController.scrollTo(
        index: index,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.4,
      );
    } catch (_) {}
  }

  Future<void> _submit() async {
    final text = _composerController.text;
    if (text.trim().isEmpty) {
      return;
    }
    await _controller.submit(text);
    if (_controller.lastError == null) {
      _composerController.clear();
    }
  }

  Future<void> _scheduleMessage() async {
    final text = _composerController.text;
    if (text.trim().isEmpty || _controller.isBusy) {
      return;
    }
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (date == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) {
      return;
    }
    final sendAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final validationError = validateScheduledDate(sendAt, now: now);
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    await _controller.submitScheduled(text, sendAt);
    if (!mounted) {
      return;
    }
    if (_controller.lastError == null) {
      _composerController.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message scheduled.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return AnimatedBuilder(
      animation: Listenable.merge([
        _controller,
        AppSettingsController.instance,
        _playback,
      ]),
      builder: (context, _) {
        return PopScope(
          canPop: !_controller.selection.isActive,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _controller.clearSelection();
            }
          },
          child: Scaffold(
            backgroundColor: ext.windowBgGrey,
            extendBodyBehindAppBar: true,
            appBar: _ChatThreadAppBar(
              chat: widget.chat,
              subtitle: _controller.subtitle,
              onSearch: _openInChatSearch,
              onJumpToStart: _jumpToStart,
              isLoadingHistory: _controller.isLoadingHistory,
              onClearHistory: _clearHistory,
              onDeleteOrLeave: _deleteOrLeave,
              deleteLabel: _deleteLabel,
              onToggleBlock: _toggleBlock,
              blockLabel: widget.chat.peerUserId == null
                  ? null
                  : (_controller.isBlocked == true
                        ? 'Unblock user'
                        : 'Block user'),
              onScheduledMessages: _openScheduledSheet,
              onAutoDelete: _openAutoDeleteSheet,
              autoDeleteLabelText: _controller.autoDeleteDescription,
              onDiscussion: widget.chat.type == TelegramConversationType.channel
                  ? _openDiscussion
                  : null,
              onTitleTap:
                  widget.chat.type == TelegramConversationType.group ||
                      widget.chat.type == TelegramConversationType.channel
                  ? _openGroupInfo
                  : null,
            ),
            // Messages scroll under the frosted bottom chrome; the list
            // bottom padding tracks the chrome height (see _onChromeSize)
            // so the newest message never hides behind the composer.
            body: Stack(
              children: [
                if (AppSettingsController.instance.settings.chatWallpaperPath !=
                    null)
                  Positioned.fill(
                    child: Image.file(
                      File(
                        AppSettingsController
                            .instance
                            .settings
                            .chatWallpaperPath!,
                      ),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.shrink(),
                    ),
                  ),
                Column(
                  children: [
                    if (_controller.pinnedMessage != null)
                      Padding(
                        // Docked chrome stays below the frosted bar.
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top + 58,
                        ),
                        child: _PinnedMessageBar(
                          ext: ext,
                          message: _controller.pinnedMessage!,
                        ),
                      ),
                    Expanded(child: _buildMessageList(ext)),
                    if (_controller.lastError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ext.accentDanger.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            presentableError(_controller.lastError!),
                            style: TextStyle(
                              color: ext.accentDanger,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MeasuredSize(
                    onChange: _onChromeSize,
                    child: GlassSurface(
                      blurEnabled: !_reduceGlass(context),
                      sigma: 20,
                      borderRadius: BorderRadius.zero,
                      child: _controller.selection.isActive
                          ? _SelectionBar(
                              ext: ext,
                              count: _controller.selection.count,
                              canForward: _selectedCanForward,
                              canDelete: _selectedCanDelete,
                              busy: _controller.isBusy,
                              onForward: _forwardSelected,
                              onDelete: _confirmDeleteSelected,
                              onClose: _controller.clearSelection,
                            )
                          : _ComposerBar(
                              controller: _controller,
                              composerController: _composerController,
                              onSubmit: _submit,
                              onSchedule: _scheduleMessage,
                              onAttach: _pickAttachment,
                              onStickers: _openStickerSheet,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  double _bottomChromeHeight = 0;

  bool _reduceGlass(BuildContext context) {
    return ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;
  }

  void _onChromeSize(Size size) {
    if ((_bottomChromeHeight - size.height).abs() < 0.5) {
      return;
    }
    setState(() => _bottomChromeHeight = size.height);
  }

  Widget _buildMessageList(ZThemeExtension ext) {
    if (_controller.isLoading && _controller.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_controller.messages.isEmpty) {
      return Center(
        child: Text(
          'No messages yet',
          style: TextStyle(color: ext.textSecondary),
        ),
      );
    }

    // Messages scroll under the frosted bar; the end padding keeps the
    // oldest message clear of it.
    final topPad = MediaQuery.of(context).padding.top + 58;
    return ScrollablePositionedList.builder(
      itemScrollController: _itemScrollController,
      itemPositionsListener: _itemPositionsListener,
      reverse: true,
      padding: EdgeInsets.fromLTRB(
        12,
        topPad + 12,
        12,
        18 + _bottomChromeHeight,
      ),
      itemCount:
          _controller.messages.length + (_controller.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _controller.messages.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          );
        }

        final message = _controller.messages[index];
        final previous = index + 1 < _controller.messages.length
            ? _controller.messages[index + 1]
            : null;
        final showDate =
            previous == null || !_sameDay(message.date, previous.date);

        final selecting = _controller.selection.isActive;
        final selected = _controller.selection.contains(message.id);
        final customIds = [
          for (final reaction in message.reactions)
            if (reaction.customEmojiId != null) reaction.customEmojiId!,
        ];
        if (customIds.isNotEmpty) {
          unawaited(_controller.ensureCustomEmojiPaths(customIds));
        }
        final bubble = GestureDetector(
          onTap: selecting
              ? () => _controller.toggleSelection(message.id)
              : () => _onMessageTap(message),
          onLongPress: selecting
              ? () => _controller.toggleSelection(message.id)
              : () => _openMessageActions(message),
          child: _SelectableBubble(
            ext: ext,
            selecting: selecting,
            selected: selected,
            child: _MessageBubble(
              message: message,
              highlighted: message.id == _controller.highlightedMessageId,
              isRead: _controller.isMessageRead(message),
              onPollVote: (msg, index) => _controller.voteInPoll(msg, index),
              onPollStop: (msg) => _stopPoll(msg),
              onPollVoters: (msg) => _openPollVoters(msg),
              onReact: (msg, reaction, chosen) =>
                  _controller.toggleReaction(msg, reaction, chosen),
              playback: _playback,
              onVoiceTap: _onVoiceTap,
              senderName:
                  widget.chat.type == TelegramConversationType.group &&
                      !message.isOutgoing
                  ? _controller.senderNameFor(message)
                  : null,
              showViews: widget.chat.type == TelegramConversationType.channel,
              customEmojiPaths: _controller.cachedCustomEmojiPaths,
              onLinkTap: _openLink,
            ),
          ),
        );

        return Column(
          children: [
            if (showDate) _DatePill(label: _formatDate(message.date)),
            if (message.isService || message.isCall)
              bubble
            else
              Dismissible(
                key: ValueKey('thread_${widget.chat.chatId}_${message.id}'),
                direction: selecting
                    ? DismissDirection.none
                    : DismissDirection.startToEnd,
                confirmDismiss: (_) async {
                  HapticFeedback.mediumImpact();
                  _controller.beginReply(message);
                  return false;
                },
                background: _SwipeReplyBackground(ext: ext),
                child: bubble,
              ),
          ],
        );
      },
    );
  }

  Future<void> _openDiscussion() async {
    final discussion = await _controller.loadDiscussionChat();
    if (!mounted) {
      return;
    }
    if (discussion == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This channel has no discussion group.')),
      );
      return;
    }
    await _openThread(discussion);
  }

  Future<void> _openPollVoters(ChatMessage message) async {
    final poll = message.poll;
    if (poll == null) {
      return;
    }
    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _PollVotersSheet(controller: _controller, message: message),
    );
  }

  Future<void> _stopPoll(ChatMessage message) async {
    await _controller.stopPoll(message);
    if (!mounted) {
      return;
    }
    if (_controller.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(_controller.lastError!))),
      );
    }
  }

  Future<void> _onVoiceTap(ChatMessage message) async {
    try {
      final path = await _controller.ensureMediaPath(message);
      if (!mounted) {
        return;
      }
      await _playback.toggle(
        messageId: message.id,
        filePath: path,
        duration: Duration(seconds: message.mediaDurationSeconds ?? 0),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(presentableError(error))));
    }
  }

  Future<void> _onMessageTap(ChatMessage message) async {
    if (!message.hasMedia) {
      return;
    }

    if (message.mediaLocalPath == null) {
      await _controller.ensureMediaDownloaded(message);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Downloading media. Open it again in a moment.'),
        ),
      );
      return;
    }

    if (!message.hasPhoto && !message.hasVideo && !message.hasVideoNote) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message.mediaFileName ?? 'File downloaded')),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MediaViewerScreen(message: message),
      ),
    );
  }

  Future<void> _openMessageActions(ChatMessage message) async {
    final choice = await showGlassSheet<_MessageAction>(
      context: context,
      builder: (context) {
        final ext = Theme.of(context).extension<ZThemeExtension>()!;
        return SafeArea(
          child: Wrap(
            children: [
              if (!message.isService && !message.isCall)
                _ActionTile(
                  icon: Icons.reply_rounded,
                  label: 'Reply',
                  color: ext.textPrimary,
                  onTap: () => Navigator.of(context).pop(_MessageAction.reply),
                ),
              _ActionTile(
                icon: Icons.checklist_rounded,
                label: 'Select',
                color: ext.textPrimary,
                onTap: () => Navigator.of(context).pop(_MessageAction.select),
              ),
              if (!message.isService && !message.isCall)
                _ActionTile(
                  icon: Icons.add_reaction_rounded,
                  label: 'React',
                  color: ext.textPrimary,
                  onTap: () => Navigator.of(context).pop(_MessageAction.react),
                ),
              if (message.canEdit)
                _ActionTile(
                  icon: Icons.edit_rounded,
                  label: 'Edit',
                  color: ext.textPrimary,
                  onTap: () => Navigator.of(context).pop(_MessageAction.edit),
                ),
              if (message.canForward)
                _ActionTile(
                  icon: Icons.forward_rounded,
                  label: 'Forward',
                  color: ext.textPrimary,
                  onTap: () =>
                      Navigator.of(context).pop(_MessageAction.forward),
                ),
              _ActionTile(
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                color: ext.accentDanger,
                onTap: () => Navigator.of(context).pop(_MessageAction.delete),
              ),
            ],
          ),
        );
      },
    );

    switch (choice) {
      case _MessageAction.reply:
        _controller.beginReply(message);
        break;
      case _MessageAction.select:
        _controller.toggleSelection(message.id);
        break;
      case _MessageAction.react:
        await _openReactionPicker(message);
        break;
      case _MessageAction.edit:
        _composerController.text = _controller.beginEdit(message);
        _composerController.selection = TextSelection.fromPosition(
          TextPosition(offset: _composerController.text.length),
        );
        break;
      case _MessageAction.forward:
        await _openForwardSheet(message);
        break;
      case _MessageAction.delete:
        await _confirmDelete(message);
        break;
      case null:
        break;
    }
  }

  Future<void> _openLink(String url) async {
    final link = parseTelegramLink(url);
    if (link == null) {
      return openExternalLink(context, url);
    }
    if (link.isInvite) {
      return _openInviteSheet(link.inviteLink!);
    }
    if (link.isStory) {
      return _openStoryLink(url, link);
    }
    if (!link.isPublic) {
      // Private links only open for chats already on the device.
      ChatSummary? match;
      for (final chat in TelegramChatRepository.instance().currentChats) {
        if (chat.chatId == link.chatId) {
          match = chat;
          break;
        }
      }
      if (match == null || !mounted) {
        return openExternalLink(context, url);
      }
      return _openThread(match, jumpToMessageId: link.messageId);
    }
    ChatSummary? chat;
    try {
      chat = await TelegramChatRepository.instance().resolvePublicChat(
        link.username!,
      );
    } catch (_) {
      chat = null;
    }
    if (!mounted) {
      return;
    }
    if (chat == null) {
      return openExternalLink(context, url);
    }
    return _openThread(chat, jumpToMessageId: link.messageId);
  }

  Future<void> _openStoryLink(String url, TelegramLink link) async {
    ChatSummary? chat;
    try {
      chat = await TelegramChatRepository.instance().resolvePublicChat(
        link.username!,
      );
    } catch (_) {
      chat = null;
    }
    if (!mounted) {
      return;
    }
    if (chat == null) {
      return openExternalLink(context, url);
    }
    final storyId = link.storyId!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(
          preview: StoryPreview(
            senderChatId: chat!.chatId,
            senderTitle: chat.title,
            senderAvatarLabel: chat.avatarLabel,
            latestStoryId: storyId,
            unreadCount: 0,
            storyCount: 1,
            storyIds: [storyId],
          ),
        ),
      ),
    );
  }

  Future<void> _openInviteSheet(String inviteLink) async {
    final result = await showGlassSheet<Object>(
      context: context,
      builder: (_) => _InviteSheet(inviteLink: inviteLink),
    );
    if (!mounted) {
      return;
    }
    if (result is ChatSummary) {
      await _openThread(result);
    } else if (result is String) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result)));
    }
  }

  Future<void> _openThread(ChatSummary chat, {int? jumpToMessageId}) async {
    if (chat.chatId == widget.chat.chatId) {
      if (jumpToMessageId != null) {
        await _jumpToMessage(jumpToMessageId);
      }
      return;
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatThreadScreen(chat: chat, jumpToMessageId: jumpToMessageId),
      ),
    );
  }

  Future<void> _openReactionPicker(ChatMessage message) async {
    final choice = await showGlassSheet<ReactionChoice>(
      context: context,
      builder: (context) =>
          _ReactionPickerSheet(controller: _controller, message: message),
    );
    if (choice == null) {
      return;
    }
    final customId = choice.customEmojiId;
    final chosen = message.reactions.any(
      (reaction) =>
          reaction.isChosen &&
          (customId == null
              ? reaction.customEmojiId == null && reaction.emoji == choice.emoji
              : reaction.customEmojiId == customId),
    );
    await _controller.toggleReaction(message, choice, chosen);
  }

  Future<void> _openForwardSheet(ChatMessage message) async {
    final targetChat = await _pickForwardTarget();
    if (targetChat == null) {
      return;
    }

    await _controller.forwardMessage(message, targetChat.chatId);
    if (mounted && _controller.lastError == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Forwarded to ${targetChat.title}')),
      );
    }
  }

  Future<void> _forwardSelected() async {
    final targetChat = await _pickForwardTarget();
    if (targetChat == null) {
      return;
    }

    final count = _controller.selection.count;
    await _controller.forwardSelected(targetChat.chatId);
    if (mounted && _controller.lastError == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Forwarded $count to ${targetChat.title}')),
      );
    }
  }

  Future<void> _confirmDeleteSelected() async {
    final selected = _selectedMessages;
    if (selected.isEmpty) {
      return;
    }
    final canDeleteForAll = selected.every(
      (message) => message.canDeleteForAll,
    );
    final choice = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${selected.length} messages'),
        content: Text(
          canDeleteForAll
              ? 'Delete these messages for everyone?'
              : 'Delete these messages from this chat?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          if (canDeleteForAll)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('For me'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(canDeleteForAll ? 'For everyone' : 'Delete'),
          ),
        ],
      ),
    );

    if (choice == null) {
      return;
    }
    await _controller.deleteSelected(revoke: canDeleteForAll ? choice : false);
  }

  List<ChatMessage> get _selectedMessages {
    final ids = _controller.selection.ids;
    return _controller.messages
        .where((message) => ids.contains(message.id))
        .toList(growable: false);
  }

  bool get _selectedCanForward {
    final selected = _selectedMessages;
    return selected.isNotEmpty &&
        selected.every((message) => message.canForward);
  }

  bool get _selectedCanDelete {
    final selected = _selectedMessages;
    return selected.isNotEmpty &&
        selected.every((message) => message.canDeleteForSelf);
  }

  Future<ChatSummary?> _pickForwardTarget() async {
    final chats = TelegramChatRepository.instance().currentChats
        .where((chat) => chat.chatId != widget.chat.chatId)
        .toList(growable: false);
    final targetChat = await showGlassSheet<ChatSummary>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          itemBuilder: (context, index) {
            final chat = chats[index];
            return ListTile(
              title: Text(chat.title),
              subtitle: Text(
                chat.preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(context).pop(chat),
            );
          },
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemCount: chats.length,
        ),
      ),
    );

    return targetChat;
  }

  Future<void> _confirmDelete(ChatMessage message) async {
    final choice = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete message'),
        content: Text(
          message.canDeleteForAll
              ? 'Delete this message for everyone?'
              : 'Delete this message from this chat?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          if (message.canDeleteForAll)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('For me'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(message.canDeleteForAll ? 'For everyone' : 'Delete'),
          ),
        ],
      ),
    );

    if (choice == null) {
      return;
    }

    await _controller.deleteMessage(
      message,
      revoke: message.canDeleteForAll ? choice : false,
    );
  }

  Future<void> _openPollComposer() async {
    final draft = await showGlassSheet<PollDraft>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _PollComposerSheet(),
    );
    if (draft == null || !mounted) {
      return;
    }
    await _controller.submitPoll(draft);
    if (mounted && _controller.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(_controller.lastError!))),
      );
    }
  }

  Future<void> _openContactComposer() async {
    final contact =
        await showGlassSheet<({String phone, String first, String last})>(
          context: context,
          isScrollControlled: true,
          builder: (context) => const _ContactComposerSheet(),
        );
    if (contact == null || !mounted) {
      return;
    }
    await _controller.sendContact(
      phoneNumber: contact.phone,
      firstName: contact.first,
      lastName: contact.last,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _controller.lastError == null
                ? 'Contact sent.'
                : presentableError(_controller.lastError!),
          ),
        ),
      );
    }
  }

  Future<void> _openStickerSheet() async {
    final sticker = await showGlassSheet<StickerItem>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _StickerSheet(),
    );
    if (sticker == null || !mounted) {
      return;
    }
    final sent = await _controller.sendSticker(sticker);
    if (sent) {
      await TelegramStickerRepository.instance().trackRecentSticker(
        sticker.fileId,
      );
    }
    if (mounted && _controller.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(_controller.lastError!))),
      );
    }
  }

  void _openGroupInfo() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupInfoScreen(chat: widget.chat),
      ),
    );
  }

  Future<void> _openAutoDeleteSheet() async {
    final choice = await showGlassSheet<int>(
      context: context,
      builder: (sheetContext) =>
          _AutoDeleteSheet(currentSeconds: _controller.autoDeleteSeconds),
    );
    if (choice == null || !mounted) {
      return;
    }
    await _controller.setAutoDeleteSeconds(choice);
    if (mounted && _controller.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(_controller.lastError!))),
      );
    }
  }

  Future<void> _openScheduledSheet() async {
    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ScheduledSheet(controller: _controller),
    );
  }

  Future<void> _openInChatSearch() async {
    final target = await showGlassSheet<ChatMessage>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          _InChatSearchSheet(controller: _controller, chat: widget.chat),
    );
    if (target != null && mounted) {
      await _jumpToMessage(target.id);
    }
  }

  Future<void> _pickAttachment() async {
    final kind = await showGlassSheet<AttachmentSendKind>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.image_rounded),
              title: const Text('Photo'),
              onTap: () => Navigator.of(context).pop(AttachmentSendKind.image),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_rounded),
              title: const Text('Video'),
              onTap: () => Navigator.of(context).pop(AttachmentSendKind.video),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_rounded),
              title: const Text('File'),
              onTap: () =>
                  Navigator.of(context).pop(AttachmentSendKind.document),
            ),
            ListTile(
              leading: const Icon(Icons.music_note_rounded),
              title: const Text('Music'),
              onTap: () => Navigator.of(context).pop(AttachmentSendKind.music),
            ),
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: const Text('Contact'),
              onTap: () =>
                  Navigator.of(context).pop(AttachmentSendKind.contact),
            ),
            ListTile(
              leading: const Icon(Icons.bar_chart_rounded),
              title: const Text('Poll'),
              onTap: () => Navigator.of(context).pop(AttachmentSendKind.poll),
            ),
          ],
        ),
      ),
    );

    if (kind == null) {
      return;
    }
    if (kind == AttachmentSendKind.poll) {
      await _openPollComposer();
      return;
    }
    if (kind == AttachmentSendKind.contact) {
      await _openContactComposer();
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: switch (kind) {
        AttachmentSendKind.image => FileType.image,
        AttachmentSendKind.video => FileType.video,
        AttachmentSendKind.document => FileType.any,
        AttachmentSendKind.music => FileType.audio,
        AttachmentSendKind.poll => FileType.any,
        AttachmentSendKind.contact => FileType.any,
      },
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty) {
      return;
    }

    final caption = _composerController.text.trim().isEmpty
        ? null
        : _composerController.text.trim();
    await _controller.sendAttachment(
      filePath: path,
      kind: kind,
      caption: caption,
    );
    if (_controller.lastError == null) {
      _composerController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Attached ${File(path).uri.pathSegments.last}'),
          ),
        );
      }
    }
  }

  bool _sameDay(int left, int right) {
    final leftDate = DateTime.fromMillisecondsSinceEpoch(left * 1000);
    final rightDate = DateTime.fromMillisecondsSinceEpoch(right * 1000);
    return leftDate.year == rightDate.year &&
        leftDate.month == rightDate.month &&
        leftDate.day == rightDate.day;
  }

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    if (_sameDay(timestamp, now.millisecondsSinceEpoch ~/ 1000)) {
      return 'Today';
    }
    if (_sameDay(
      timestamp,
      now.subtract(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000,
    )) {
      return 'Yesterday';
    }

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
    return '${months[date.month - 1]} ${date.day}';
  }
}

class _ChatThreadAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ChatThreadAppBar({
    required this.chat,
    required this.subtitle,
    required this.onSearch,
    required this.onJumpToStart,
    required this.isLoadingHistory,
    required this.onClearHistory,
    required this.onDeleteOrLeave,
    required this.deleteLabel,
    required this.onToggleBlock,
    required this.blockLabel,
    required this.onScheduledMessages,
    required this.onAutoDelete,
    required this.autoDeleteLabelText,
    this.onDiscussion,
    this.onTitleTap,
  });

  final ChatSummary chat;
  final String subtitle;
  final VoidCallback onSearch;
  final VoidCallback onJumpToStart;
  final bool isLoadingHistory;
  final VoidCallback onClearHistory;
  final VoidCallback onDeleteOrLeave;
  final String deleteLabel;
  final VoidCallback onToggleBlock;
  final String? blockLabel;
  final VoidCallback onScheduledMessages;
  final VoidCallback onAutoDelete;
  final String autoDeleteLabelText;
  final VoidCallback? onDiscussion;
  final VoidCallback? onTitleTap;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final reduceGlass = ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;
    return GlassSurface(
      blurEnabled: !reduceGlass,
      sigma: 20,
      borderRadius: BorderRadius.zero,
      child: AppBar(
        backgroundColor: reduceGlass
            ? ext.appBarBg
            : ext.appBarBg.withValues(alpha: 0.72),
        titleSpacing: 0,
        title: GestureDetector(
          onTap: onTitleTap,
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: chat.avatarColor,
                child: Text(
                  chat.avatarLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: ext.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: ext.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (isLoadingHistory)
            Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ext.accentPrimary,
                ),
              ),
            )
          else
            IconButton(
              onPressed: onJumpToStart,
              icon: const Icon(Icons.skip_previous_rounded),
              tooltip: 'Jump to oldest messages',
            ),
          IconButton(
            onPressed: onSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          PopupMenuButton<_ThreadMenuAction>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (action) {
              switch (action) {
                case _ThreadMenuAction.clearHistory:
                  onClearHistory();
                case _ThreadMenuAction.deleteOrLeave:
                  onDeleteOrLeave();
                case _ThreadMenuAction.toggleBlock:
                  onToggleBlock();
                case _ThreadMenuAction.scheduledMessages:
                  onScheduledMessages();
                case _ThreadMenuAction.autoDelete:
                  onAutoDelete();
                case _ThreadMenuAction.discussion:
                  onDiscussion?.call();
              }
            },
            itemBuilder: (context) => [
              if (onDiscussion != null)
                const PopupMenuItem(
                  value: _ThreadMenuAction.discussion,
                  child: Text('Discussion group'),
                ),
              const PopupMenuItem(
                value: _ThreadMenuAction.clearHistory,
                child: Text('Clear history'),
              ),
              const PopupMenuItem(
                value: _ThreadMenuAction.scheduledMessages,
                child: Text('Scheduled messages'),
              ),
              PopupMenuItem(
                value: _ThreadMenuAction.autoDelete,
                child: Text('Auto-delete: ${autoDeleteLabelText}'),
              ),
              if (blockLabel != null)
                PopupMenuItem(
                  value: _ThreadMenuAction.toggleBlock,
                  child: Text(blockLabel!),
                ),
              PopupMenuItem(
                value: _ThreadMenuAction.deleteOrLeave,
                child: Text(
                  deleteLabel,
                  style: TextStyle(color: ext.accentDanger),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _ThreadMenuAction {
  clearHistory,
  deleteOrLeave,
  toggleBlock,
  scheduledMessages,
  autoDelete,
  discussion,
}

class _PinnedMessageBar extends StatelessWidget {
  const _PinnedMessageBar({required this.ext, required this.message});

  final ZThemeExtension ext;
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final preview = message.text.isEmpty
        ? (message.mediaFileName ?? 'Media message')
        : message.text;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        border: Border(bottom: BorderSide(color: ext.dividerColor)),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 34,
            decoration: BoxDecoration(
              color: ext.accentPrimary,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pinned message',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ext.accentPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: ext.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposerBar extends StatelessWidget {
  const _ComposerBar({
    required this.controller,
    required this.composerController,
    required this.onSubmit,
    required this.onSchedule,
    required this.onAttach,
    required this.onStickers,
  });

  final ChatThreadController controller;
  final TextEditingController composerController;
  final VoidCallback onSubmit;
  final VoidCallback onSchedule;
  final Future<void> Function() onAttach;
  final VoidCallback onStickers;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final reduceGlass = ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;

    return Container(
      decoration: BoxDecoration(
        // Translucent over the overlay blur; solid when glass is reduced.
        color: reduceGlass
            ? ext.sectionBg
            : ext.sectionBg.withValues(alpha: 0.82),
        border: Border(top: BorderSide(color: ext.dividerColor)),
      ),
      padding: EdgeInsets.fromLTRB(10, 8, 10, bottomPadding + 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (controller.replyTarget != null ||
              controller.editingMessage != null)
            _ComposerModeBar(
              controller: controller,
              composerController: composerController,
            ),
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: ext.windowBgGrey,
                child: IconButton(
                  onPressed: controller.isBusy ? null : onAttach,
                  icon: Icon(
                    Icons.attach_file_rounded,
                    color: ext.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 20,
                backgroundColor: ext.windowBgGrey,
                child: IconButton(
                  onPressed: controller.isBusy ? null : onStickers,
                  icon: Icon(
                    Icons.emoji_emotions_outlined,
                    color: ext.textSecondary,
                  ),
                  tooltip: 'Stickers',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: composerController,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: controller.editingMessage != null
                        ? 'Edit message'
                        : 'Message',
                    filled: true,
                    fillColor: ext.windowBgGrey,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => onSubmit(),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onLongPress: controller.isBusy ? null : onSchedule,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: ext.accentPrimary,
                  child: IconButton(
                    onPressed: controller.isBusy ? null : onSubmit,
                    icon: controller.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComposerModeBar extends StatelessWidget {
  const _ComposerModeBar({
    required this.controller,
    required this.composerController,
  });

  final ChatThreadController controller;
  final TextEditingController composerController;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final target = controller.editingMessage ?? controller.replyTarget;
    final isEdit = controller.editingMessage != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          color: ext.windowBgGrey,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isEdit ? 'Editing message' : 'Replying',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ext.accentPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    target?.text.isNotEmpty == true
                        ? target!.text
                        : (target?.mediaFileName ?? 'Media message'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: ext.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                controller.clearComposerMode();
                if (isEdit) {
                  composerController.clear();
                }
              },
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeReplyBackground extends StatelessWidget {
  const _SwipeReplyBackground({required this.ext});

  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ext.accentPrimary.withValues(alpha: 0.15),
          ),
          child: Icon(Icons.reply_rounded, color: ext.accentPrimary, size: 22),
        ),
      ),
    );
  }
}

class _DatePill extends StatelessWidget {
  const _DatePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: ext.surfaceRaised,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: ext.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CallPill extends StatelessWidget {
  const _CallPill({required this.ext, required this.message});

  final ZThemeExtension ext;
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final call = message.call;
    final missed = call?.missed ?? false;
    final color = missed ? ext.accentDanger : ext.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: ext.surfaceRaised,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                (call?.isVideo ?? false)
                    ? Icons.videocam_rounded
                    : Icons.call_rounded,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                message.text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkPreviewCard extends StatelessWidget {
  const _LinkPreviewCard({
    required this.preview,
    required this.textColor,
    required this.accentColor,
    this.onOpen,
  });

  final LinkPreviewData preview;
  final Color textColor;
  final Color accentColor;
  final Future<void> Function(String url)? onOpen;

  Future<void> _open(BuildContext context) {
    final handler = onOpen;
    if (handler != null) {
      return handler(preview.url);
    }
    return openExternalLink(context, preview.url);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border(left: BorderSide(color: accentColor, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (preview.siteName.isNotEmpty)
                Text(
                  preview.siteName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (preview.title.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  preview.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (preview.description.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  preview.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RichMessageText extends StatefulWidget {
  const _RichMessageText({
    required this.text,
    required this.entities,
    required this.baseStyle,
    required this.linkColor,
    this.onLinkTap,
  });

  final String text;
  final List<MessageEntity> entities;
  final TextStyle baseStyle;
  final Color linkColor;
  final Future<void> Function(String url)? onLinkTap;

  @override
  State<_RichMessageText> createState() => _RichMessageTextState();
}

class _RichMessageTextState extends State<_RichMessageText> {
  final List<GestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    return Text.rich(
      TextSpan(style: widget.baseStyle, children: _buildSpans()),
    );
  }

  List<InlineSpan> _buildSpans() {
    final text = widget.text;
    if (text.isEmpty) {
      return const [];
    }
    final boundaries = <int>{0, text.length};
    for (final entity in widget.entities) {
      final start = entity.offset.clamp(0, text.length);
      final end = (entity.offset + entity.length).clamp(0, text.length);
      if (start < end) {
        boundaries.addAll([start, end]);
      }
    }
    final points = boundaries.toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i + 1 < points.length; i++) {
      final start = points[i];
      final end = points[i + 1];
      if (start >= end) {
        continue;
      }
      final active = widget.entities.where(
        (entity) =>
            entity.offset <= start && start < entity.offset + entity.length,
      );
      final spanText = text.substring(start, end);
      spans.add(
        TextSpan(
          text: spanText,
          style: _styleFor(active),
          recognizer: _recognizerFor(active, spanText),
        ),
      );
    }
    return spans;
  }

  TextStyle _styleFor(Iterable<MessageEntity> active) {
    var style = const TextStyle();
    var link = false;
    var mention = false;
    for (final entity in active) {
      switch (entity.kind) {
        case MessageEntityKind.bold:
          style = style.copyWith(fontWeight: FontWeight.w700);
        case MessageEntityKind.italic:
          style = style.copyWith(fontStyle: FontStyle.italic);
        case MessageEntityKind.underline:
          style = style.copyWith(decoration: TextDecoration.underline);
        case MessageEntityKind.strikethrough:
          style = style.copyWith(decoration: TextDecoration.lineThrough);
        case MessageEntityKind.code:
        case MessageEntityKind.pre:
          style = style.copyWith(
            backgroundColor: Colors.black.withValues(alpha: 0.12),
          );
        case MessageEntityKind.textUrl:
          link = true;
        case MessageEntityKind.mention:
        case MessageEntityKind.hashtag:
          mention = true;
      }
    }
    if (link || mention) {
      style = style.copyWith(
        color: widget.linkColor,
        fontWeight: FontWeight.w600,
      );
    }
    return style;
  }

  GestureRecognizer? _recognizerFor(
    Iterable<MessageEntity> active,
    String spanText,
  ) {
    Future<void> open(String url) {
      final handler = widget.onLinkTap;
      if (handler != null) {
        return handler(url);
      }
      return openExternalLink(context, url);
    }

    for (final entity in active) {
      final url = entity.url;
      if (entity.kind == MessageEntityKind.textUrl &&
          url != null &&
          url.isNotEmpty) {
        final recognizer = TapGestureRecognizer()..onTap = () => open(url);
        _recognizers.add(recognizer);
        return recognizer;
      }
    }
    if (active.any((entity) => entity.kind == MessageEntityKind.mention)) {
      final name = RegExp(r'@([A-Za-z0-9_]+)').firstMatch(spanText)?.group(1);
      if (name != null) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => open('https://t.me/$name');
        _recognizers.add(recognizer);
        return recognizer;
      }
    }
    return null;
  }
}

class _MessageTicks extends StatelessWidget {
  const _MessageTicks({
    required this.message,
    required this.isRead,
    required this.textColor,
    required this.ext,
  });

  final ChatMessage message;
  final bool isRead;
  final Color textColor;
  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    if (!message.isOutgoing) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: 4),
        Icon(
          message.isPending
              ? Icons.schedule_rounded
              : isRead
              ? Icons.done_all_rounded
              : Icons.done_rounded,
          size: 13,
          color: isRead && !message.isPending
              ? ext.accentTertiary
              : textColor.withValues(alpha: 0.72),
        ),
      ],
    );
  }
}

class _PollVotersSheet extends StatefulWidget {
  const _PollVotersSheet({required this.controller, required this.message});

  final ChatThreadController controller;
  final ChatMessage message;

  @override
  State<_PollVotersSheet> createState() => _PollVotersSheetState();
}

class _PollVotersSheetState extends State<_PollVotersSheet> {
  Map<int, ResolvedPollVoters> _byOption = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final poll = widget.message.poll;
      if (poll == null) {
        throw StateError('Poll is no longer available.');
      }
      final results = await Future.wait([
        for (var index = 0; index < poll.options.length; index++)
          widget.controller.pollVoters(widget.message, index),
      ]);
      if (!mounted) {
        return;
      }
      setState(() {
        _byOption = {
          for (var index = 0; index < results.length; index++)
            index: results[index],
        };
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final poll = widget.message.poll;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Who voted',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ext.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          presentableError(_error!),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ext.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (poll == null)
                Expanded(
                  child: Center(
                    child: Text(
                      'Poll is no longer available.',
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    children: [
                      for (
                        var index = 0;
                        index < poll.options.length;
                        index++
                      ) ...[
                        Padding(
                          padding: EdgeInsets.only(
                            top: index == 0 ? 0 : 12,
                            bottom: 4,
                          ),
                          child: Text(
                            poll.options[index].text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: ext.textPrimary,
                            ),
                          ),
                        ),
                        ...?_byOption[index]?.voters.map(
                          (voter) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: ext.accentPrimary.withValues(
                                alpha: 0.15,
                              ),
                              child: Text(
                                voter.displayName.trim().isEmpty
                                    ? '?'
                                    : voter.displayName.trim()[0].toUpperCase(),
                                style: TextStyle(
                                  color: ext.accentPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            title: Text(
                              voter.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                        ),
                        if ((_byOption[index]?.totalCount ?? 0) >
                            (_byOption[index]?.voters.length ?? 0))
                          Padding(
                            padding: const EdgeInsets.only(left: 48, bottom: 4),
                            child: Text(
                              'and ${(_byOption[index]?.totalCount ?? 0) - (_byOption[index]?.voters.length ?? 0)} more',
                              style: TextStyle(
                                fontSize: 12,
                                color: ext.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PollCard extends StatelessWidget {
  const _PollCard({
    required this.message,
    required this.poll,
    required this.textColor,
    required this.time,
    required this.isRead,
    required this.ext,
    required this.onVote,
    this.onStop,
    this.onVoters,
  });

  final ChatMessage message;
  final PollData poll;
  final Color textColor;
  final String time;
  final bool isRead;
  final ZThemeExtension ext;
  final Future<void> Function(int index)? onVote;
  final Future<void> Function()? onStop;
  final Future<void> Function()? onVoters;

  @override
  Widget build(BuildContext context) {
    final options = poll.options
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key;
          final option = entry.value;
          final votable =
              onVote != null &&
              !poll.isClosed &&
              !(poll.isQuiz && poll.hasVoted);
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: votable ? () => unawaited(onVote!(index)) : null,
              borderRadius: BorderRadius.circular(8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: option.votePercentage.clamp(0, 100) / 100,
                      child: Container(
                        height: 40,
                        color: ext.accentPrimary.withValues(
                          alpha: option.isChosen ? 0.35 : 0.18,
                        ),
                      ),
                    ),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          if (option.isChosen) ...[
                            Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: ext.accentPrimary,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              option.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${option.votePercentage}%',
                            style: TextStyle(
                              color: textColor.withValues(alpha: 0.72),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        })
        .toList(growable: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            poll.question,
            style: TextStyle(
              color: textColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          ...options,
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onVoters != null && canSeePollVoters(poll)
                      ? onVoters
                      : null,
                  child: Text(
                    poll.isClosed
                        ? 'Final results · ${_voterLabel(poll.totalVoterCount)}'
                        : _voterLabel(poll.totalVoterCount),
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.72),
                      fontSize: 11,
                      decoration: onVoters != null && canSeePollVoters(poll)
                          ? TextDecoration.underline
                          : null,
                    ),
                  ),
                ),
              ),
              if (onStop != null &&
                  canStopPoll(isOutgoing: message.isOutgoing, poll: poll))
                GestureDetector(
                  onTap: onStop,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      'Stop poll',
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.9),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              Text(
                time,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
              _MessageTicks(
                message: message,
                isRead: isRead,
                textColor: textColor,
                ext: ext,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _voterLabel(int count) {
    if (count <= 0) {
      return 'No votes yet';
    }
    return count == 1 ? '1 vote' : '$count votes';
  }
}

class _ReactionRow extends StatelessWidget {
  const _ReactionRow({
    required this.reactions,
    required this.textColor,
    required this.accentColor,
    required this.customEmojiPaths,
    required this.onTap,
  });

  final List<MessageReactionData> reactions;
  final Color textColor;
  final Color accentColor;
  final Map<int, String> customEmojiPaths;
  final void Function(MessageReactionData reaction)? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final reaction in reactions)
            InkWell(
              onTap: onTap == null ? null : () => onTap!(reaction),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: reaction.isChosen
                      ? accentColor.withValues(alpha: 0.3)
                      : Colors.black.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: reaction.isChosen
                      ? Border.all(color: accentColor)
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ReactionGlyph(
                      reaction: reaction,
                      customEmojiPaths: customEmojiPaths,
                      textColor: textColor,
                    ),
                    if (reaction.count > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        '${reaction.count}',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReactionGlyph extends StatelessWidget {
  const _ReactionGlyph({
    required this.reaction,
    required this.customEmojiPaths,
    required this.textColor,
  });

  final MessageReactionData reaction;
  final Map<int, String> customEmojiPaths;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final customId = reaction.customEmojiId;
    if (customId == null) {
      return Text(reaction.emoji, style: const TextStyle(fontSize: 16));
    }
    final path = customEmojiPaths[customId];
    if (path == null) {
      return Icon(Icons.auto_awesome_rounded, size: 16, color: textColor);
    }
    return Image.file(
      File(path),
      width: 16,
      height: 16,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          Icon(Icons.auto_awesome_rounded, size: 16, color: textColor),
    );
  }
}

class _ReactionPickerSheet extends StatefulWidget {
  const _ReactionPickerSheet({required this.controller, required this.message});

  final ChatThreadController controller;
  final ChatMessage message;

  @override
  State<_ReactionPickerSheet> createState() => _ReactionPickerSheetState();
}

class _ReactionPickerSheetState extends State<_ReactionPickerSheet> {
  List<ReactionChoice>? _choices;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final choices = await widget.controller.availableReactions(
        widget.message,
      );
      final customIds = [
        for (final choice in choices)
          if (choice.customEmojiId != null) choice.customEmojiId!,
      ];
      if (customIds.isNotEmpty) {
        await widget.controller.ensureCustomEmojiPaths(customIds);
      }
      if (mounted) {
        setState(() => _choices = choices);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = presentableError(error));
      }
    }
  }

  bool _isChosen(ReactionChoice choice) {
    final customId = choice.customEmojiId;
    return widget.message.reactions.any(
      (reaction) =>
          reaction.isChosen &&
          (customId == null
              ? reaction.customEmojiId == null && reaction.emoji == choice.emoji
              : reaction.customEmojiId == customId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final error = _error;
    final choices = _choices;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'React',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (error != null)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ext.textSecondary, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                ],
              )
            else if (choices == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: CircularProgressIndicator(color: ext.accentPrimary),
              )
            else if (choices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No reactions available for this message.',
                  style: TextStyle(color: ext.textSecondary, fontSize: 14),
                ),
              )
            else
              Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (final choice in choices)
                    _PickerCell(
                      choice: choice,
                      chosen: _isChosen(choice),
                      customEmojiPaths:
                          widget.controller.cachedCustomEmojiPaths,
                      ext: ext,
                      onTap: () => Navigator.of(context).pop(choice),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _PickerCell extends StatelessWidget {
  const _PickerCell({
    required this.choice,
    required this.chosen,
    required this.customEmojiPaths,
    required this.ext,
    required this.onTap,
  });

  final ReactionChoice choice;
  final bool chosen;
  final Map<int, String> customEmojiPaths;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final customId = choice.customEmojiId;
    final path = customId == null ? null : customEmojiPaths[customId];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: chosen
              ? ext.accentPrimary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: chosen ? Border.all(color: ext.accentPrimary) : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (customId == null)
              Text(choice.emoji ?? '', style: const TextStyle(fontSize: 26))
            else if (path != null)
              Image.file(
                File(path),
                width: 30,
                height: 30,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.auto_awesome_rounded,
                  size: 24,
                  color: ext.textSecondary,
                ),
              )
            else
              Icon(
                Icons.auto_awesome_rounded,
                size: 24,
                color: ext.textSecondary,
              ),
            if (choice.needsPremium)
              Positioned(
                right: 4,
                top: 4,
                child: Icon(
                  Icons.star_rounded,
                  size: 12,
                  color: ext.accentPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VoiceTile extends StatelessWidget {
  const _VoiceTile({
    required this.message,
    required this.playback,
    required this.textColor,
    required this.time,
    required this.isRead,
    required this.ext,
    required this.onTap,
  });

  final ChatMessage message;
  final VoicePlaybackController? playback;
  final Color textColor;
  final String time;
  final bool isRead;
  final ZThemeExtension ext;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final controller = playback;
    final playing =
        controller != null && controller.isPlayingMessage(message.id);
    final progress = controller?.progressFor(message.id) ?? 0;
    final position = controller?.position ?? Duration.zero;
    final total = Duration(seconds: message.mediaDurationSeconds ?? 0);
    final durationLabel = playing
        ? '${_formatDuration(position)} / ${_formatDuration(total)}'
        : _formatDuration(total);
    final buttonColor = message.isOutgoing ? Colors.white : ext.accentPrimary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: buttonColor.withValues(alpha: 0.2),
              ),
              child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: buttonColor,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: textColor.withValues(alpha: 0.2),
                    color: buttonColor,
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  durationLabel,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.72),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            time,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
          _MessageTicks(
            message: message,
            isRead: isRead,
            textColor: textColor,
            ext: ext,
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.message,
    required this.textColor,
    required this.time,
    required this.isRead,
    required this.ext,
  });

  final ChatMessage message;
  final Color textColor;
  final String time;
  final bool isRead;
  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    final name = (message.contactName ?? '').trim();
    final phone = (message.contactPhone ?? '').trim();
    final initials = name.isEmpty
        ? '?'
        : name
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .take(2)
              .map((part) => part[0].toUpperCase())
              .join();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: ext.accentPrimary.withValues(alpha: 0.2),
                child: Text(
                  initials,
                  style: TextStyle(
                    color: ext.accentPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name.isEmpty ? 'Contact' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.72),
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (phone.isNotEmpty)
                IconButton(
                  onPressed: () => openExternalLink(context, 'tel:$phone'),
                  icon: Icon(Icons.call_rounded, color: ext.accentPrimary),
                  tooltip: 'Call',
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
              _MessageTicks(
                message: message,
                isRead: isRead,
                textColor: textColor,
                ext: ext,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.message,
    required this.textColor,
    required this.time,
    required this.isRead,
    required this.ext,
  });

  final ChatMessage message;
  final Color textColor;
  final String time;
  final bool isRead;
  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    final latitude = message.latitude;
    final longitude = message.longitude;
    final coords = latitude != null && longitude != null
        ? '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: coords == null
                ? null
                : () => openExternalLink(
                    context,
                    'https://www.google.com/maps/search/?api=1&query=$coords',
                  ),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 110,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    size: 34,
                    color: ext.accentPrimary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    coords ?? message.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Open in Maps',
                    style: TextStyle(
                      color: ext.accentPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
              _MessageTicks(
                message: message,
                isRead: isRead,
                textColor: textColor,
                ext: ext,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    this.highlighted = false,
    this.isRead = false,
    this.onPollVote,
    this.onPollStop,
    this.onPollVoters,
    this.onReact,
    this.playback,
    this.onVoiceTap,
    this.senderName,
    this.showViews = false,
    this.customEmojiPaths = const {},
    this.onLinkTap,
  });

  final ChatMessage message;
  final bool highlighted;
  final bool isRead;
  final String? senderName;
  final Map<int, String> customEmojiPaths;
  final Future<void> Function(ChatMessage message, int optionIndex)? onPollVote;
  final Future<void> Function(ChatMessage message)? onPollStop;
  final Future<void> Function(ChatMessage message)? onPollVoters;
  final Future<void> Function(
    ChatMessage message,
    ReactionChoice reaction,
    bool activeNow,
  )?
  onReact;
  final VoicePlaybackController? playback;
  final Future<void> Function(ChatMessage message)? onVoiceTap;
  final bool showViews;
  final Future<void> Function(String url)? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    if (message.isCall) {
      return _CallPill(ext: ext, message: message);
    }
    if (message.isService) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: ext.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              message.text,
              style: TextStyle(fontSize: 12, color: ext.textSecondary),
            ),
          ),
        ),
      );
    }

    final bubbleColor = message.isOutgoing
        ? ext.bubbleOutgoing
        : ext.bubbleIncoming;
    final textColor = message.isOutgoing ? Colors.white : ext.textPrimary;
    final showSeconds =
        AppSettingsController.instance.settings.showSecondsInTimestamps;
    final time = _formatTime(message.date, showSeconds: showSeconds);

    return Align(
      alignment: message.isOutgoing
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(message.isOutgoing ? 18 : 6),
              bottomRight: Radius.circular(message.isOutgoing ? 6 : 18),
            ),
            border: highlighted
                ? Border.all(color: ext.accentPrimary, width: 2)
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (senderName != null && senderName!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    senderName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: message.isOutgoing
                          ? Colors.white
                          : ext.accentPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (message.forwardDate != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.forward_rounded,
                        size: 13,
                        color: textColor.withValues(alpha: 0.72),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Forwarded · ${_formatForwardDate(message.forwardDate!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (message.replyPreview != null)
                Container(
                  color: Colors.black.withValues(alpha: 0.08),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Text(
                    message.replyPreview!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (message.hasPhoto && message.mediaLocalPath != null)
                Image.file(
                  File(message.mediaLocalPath!),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const SizedBox(
                    height: 160,
                    child: ColoredBox(color: Colors.black12),
                  ),
                ),
              if (message.hasPhoto && message.mediaLocalPath == null)
                _MediaPlaceholder(
                  icon: Icons.photo_rounded,
                  label: 'Photo',
                  textColor: textColor,
                ),
              if (message.hasVideo)
                _VideoTile(message: message, textColor: textColor),
              if (message.hasVideoNote)
                _VideoNoteTile(message: message, textColor: textColor),
              if (message.kind == ChatMessageKind.document)
                _MediaPlaceholder(
                  icon: Icons.insert_drive_file_rounded,
                  label: message.mediaFileName ?? 'Document',
                  textColor: textColor,
                ),
              if (message.kind == ChatMessageKind.sticker &&
                  message.mediaLocalPath != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Image.file(
                      File(message.mediaLocalPath!),
                      width: 128,
                      height: 128,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          _MediaPlaceholder(
                            icon: Icons.emoji_emotions_rounded,
                            label: 'Sticker',
                            textColor: textColor,
                          ),
                    ),
                  ),
                ),
              if (message.kind == ChatMessageKind.sticker &&
                  message.mediaLocalPath == null)
                _MediaPlaceholder(
                  icon: Icons.emoji_emotions_rounded,
                  label: 'Sticker',
                  textColor: textColor,
                ),
              if (message.linkPreview != null)
                _LinkPreviewCard(
                  preview: message.linkPreview!,
                  textColor: textColor,
                  accentColor: message.isOutgoing
                      ? Colors.white
                      : ext.accentPrimary,
                  onOpen: onLinkTap,
                ),
              if (message.kind == ChatMessageKind.poll && message.poll != null)
                _PollCard(
                  message: message,
                  poll: message.poll!,
                  textColor: textColor,
                  time: time,
                  isRead: isRead,
                  ext: ext,
                  onVote: onPollVote == null
                      ? null
                      : (index) => onPollVote!(message, index),
                  onStop: onPollStop == null
                      ? null
                      : () => onPollStop!(message),
                  onVoters: onPollVoters == null
                      ? null
                      : () => onPollVoters!(message),
                )
              else if (message.kind == ChatMessageKind.voiceNote ||
                  message.kind == ChatMessageKind.audio)
                _VoiceTile(
                  message: message,
                  playback: playback,
                  textColor: textColor,
                  time: time,
                  isRead: isRead,
                  ext: ext,
                  onTap: onVoiceTap == null ? null : () => onVoiceTap!(message),
                )
              else if (message.kind == ChatMessageKind.contact)
                _ContactCard(
                  message: message,
                  textColor: textColor,
                  time: time,
                  isRead: isRead,
                  ext: ext,
                )
              else if (message.kind == ChatMessageKind.location)
                _LocationCard(
                  message: message,
                  textColor: textColor,
                  time: time,
                  isRead: isRead,
                  ext: ext,
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(child: _bubbleText(message, textColor, ext)),
                      if (showViews && message.viewCount > 0) ...[
                        Text(
                          '👁 ${_formatCompactCount(message.viewCount)}',
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.72),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      const SizedBox(width: 8),
                      Text(
                        time,
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.72),
                          fontSize: 11,
                        ),
                      ),
                      _MessageTicks(
                        message: message,
                        isRead: isRead,
                        textColor: textColor,
                        ext: ext,
                      ),
                    ],
                  ),
                ),
              if (message.reactions.isNotEmpty)
                _ReactionRow(
                  reactions: message.reactions,
                  textColor: textColor,
                  accentColor: message.isOutgoing
                      ? Colors.white
                      : ext.accentPrimary,
                  customEmojiPaths: customEmojiPaths,
                  onTap: onReact == null
                      ? null
                      : (reaction) {
                          final customId = reaction.customEmojiId;
                          onReact!(
                            message,
                            customId == null
                                ? ReactionChoice.emoji(reaction.emoji)
                                : ReactionChoice.custom(customId),
                            reaction.isChosen,
                          );
                        },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubbleText(
    ChatMessage message,
    Color textColor,
    ZThemeExtension ext,
  ) {
    final body = message.text.isEmpty
        ? _fallbackBodyText(message)
        : message.text;
    if (message.entities.isEmpty || message.text.isEmpty) {
      return Text(
        body,
        style: TextStyle(color: textColor, fontSize: 15, height: 1.35),
      );
    }
    return _RichMessageText(
      text: body,
      entities: message.entities,
      baseStyle: TextStyle(color: textColor, fontSize: 15, height: 1.35),
      linkColor: message.isOutgoing ? Colors.white : ext.accentPrimary,
      onLinkTap: onLinkTap,
    );
  }

  String _fallbackBodyText(ChatMessage message) {
    if (message.mediaFileName != null && message.mediaFileName!.isNotEmpty) {
      return message.mediaFileName!;
    }
    return switch (message.kind) {
      ChatMessageKind.photo => 'Photo',
      ChatMessageKind.video => 'Video',
      ChatMessageKind.document => 'Document',
      ChatMessageKind.animation => 'GIF',
      _ => 'Media message',
    };
  }

  String _formatTime(int timestamp, {required bool showSeconds}) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    if (!showSeconds) {
      return '$hour:$minute $period';
    }
    final second = date.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second $period';
  }

  String _formatCompactCount(int value) {
    if (value >= 1000000) {
      return '${_trimDecimal(value / 1000000)}M';
    }
    if (value >= 1000) {
      return '${_trimDecimal(value / 1000)}K';
    }
    return '$value';
  }

  String _trimDecimal(double value) {
    final text = value.toStringAsFixed(1);
    if (text.endsWith('.0')) {
      return text.substring(0, text.length - 2);
    }
    return text;
  }

  String _formatForwardDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return 'today';
    }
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
    if (date.year == now.year) {
      return '${months[date.month - 1]} ${date.day}';
    }
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class _VideoNoteTile extends StatelessWidget {
  const _VideoNoteTile({required this.message, required this.textColor});

  final ChatMessage message;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final downloaded = message.mediaLocalPath != null;
    final total = Duration(seconds: message.mediaDurationSeconds ?? 0);
    final minutes = total.inMinutes;
    final seconds = (total.inSeconds % 60).toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.45),
            ),
            child: Icon(
              downloaded ? Icons.play_arrow_rounded : Icons.download_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                downloaded ? 'Video message' : 'Tap to download',
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$minutes:$seconds',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.message, required this.textColor});

  final ChatMessage message;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final preview = message.minithumbnailBytes;
    return Container(
      height: 180,
      color: Colors.black.withValues(alpha: 0.14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (preview != null)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
              child: Image.memory(
                preview,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
          Container(
            alignment: Alignment.center,
            color: preview == null
                ? Colors.transparent
                : Colors.black.withValues(alpha: 0.25),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.play_circle_fill_rounded,
                  color: preview == null
                      ? textColor.withValues(alpha: 0.88)
                      : Colors.white,
                  size: 46,
                ),
                const SizedBox(height: 10),
                Text(
                  message.mediaFileName ?? 'Video',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: preview == null
                        ? textColor.withValues(alpha: 0.82)
                        : Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaPlaceholder extends StatelessWidget {
  const _MediaPlaceholder({
    required this.icon,
    required this.label,
    required this.textColor,
  });

  final IconData icon;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      color: Colors.black.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: textColor.withValues(alpha: 0.88), size: 46),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.82),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactComposerSheet extends StatefulWidget {
  const _ContactComposerSheet();

  @override
  State<_ContactComposerSheet> createState() => _ContactComposerSheetState();
}

class _ContactComposerSheetState extends State<_ContactComposerSheet> {
  final _firstController = TextEditingController();
  final _lastController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _firstController.dispose();
    _lastController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    final first = _firstController.text.trim();
    final phone = _phoneController.text.trim();
    if (first.isEmpty) {
      setState(() => _error = 'Enter a first name.');
      return;
    }
    if (phone.isEmpty) {
      setState(() => _error = 'Enter a phone number.');
      return;
    }
    Navigator.of(
      context,
    ).pop((phone: phone, first: first, last: _lastController.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share contact',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _firstController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'First name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lastController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Last name (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '+1 555 0100',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: ext.accentDanger, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: const Text('Send contact'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PollComposerSheet extends StatefulWidget {
  const _PollComposerSheet();

  @override
  State<_PollComposerSheet> createState() => _PollComposerSheetState();
}

class _PollComposerSheetState extends State<_PollComposerSheet> {
  final _questionController = TextEditingController();
  final _explanationController = TextEditingController();
  final _optionControllers = [TextEditingController(), TextEditingController()];

  bool _anonymous = true;
  bool _multiple = false;
  bool _quiz = false;
  int _correctOption = 0;
  String? _error;

  @override
  void dispose() {
    _questionController.dispose();
    _explanationController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (_optionControllers.length >= 10) {
      return;
    }
    setState(() => _optionControllers.add(TextEditingController()));
  }

  void _removeOption(int index) {
    if (_optionControllers.length <= 2) {
      return;
    }
    setState(() {
      _optionControllers.removeAt(index).dispose();
      if (_correctOption >= _optionControllers.length) {
        _correctOption = 0;
      }
    });
  }

  void _submit() {
    final draft = PollDraft(
      question: _questionController.text,
      options: [for (final c in _optionControllers) c.text],
      isAnonymous: _anonymous,
      allowMultipleAnswers: _multiple && !_quiz,
      isQuiz: _quiz,
      correctOptionId: _correctOption,
      explanation: _explanationController.text,
    );
    final error = validatePollDraft(draft);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(draft);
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'New poll',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ext.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _questionController,
                maxLength: 255,
                decoration: const InputDecoration(
                  labelText: 'Question',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              RadioGroup<int>(
                groupValue: _correctOption,
                onChanged: (value) =>
                    setState(() => _correctOption = value ?? 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var index = 0;
                      index < _optionControllers.length;
                      index++
                    )
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            if (_quiz) Radio<int>(value: index, enabled: true),
                            Expanded(
                              child: TextField(
                                controller: _optionControllers[index],
                                maxLength: 100,
                                decoration: InputDecoration(
                                  labelText: 'Option ${index + 1}',
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                            if (_optionControllers.length > 2)
                              IconButton(
                                onPressed: () => _removeOption(index),
                                icon: const Icon(
                                  Icons.remove_circle_outline_rounded,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (_optionControllers.length < 10)
                TextButton.icon(
                  onPressed: _addOption,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add option'),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Anonymous voters'),
                value: _anonymous,
                onChanged: (value) => setState(() => _anonymous = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Multiple answers'),
                value: _multiple && !_quiz,
                onChanged: _quiz
                    ? null
                    : (value) => setState(() => _multiple = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Quiz mode'),
                subtitle: const Text('Pick one correct answer'),
                value: _quiz,
                onChanged: (value) => setState(() => _quiz = value),
              ),
              if (_quiz)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(
                    controller: _explanationController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Explanation (optional)',
                      border: OutlineInputBorder(),
                    ),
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
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: const Text('Send poll'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AutoDeleteSheet extends StatelessWidget {
  const _AutoDeleteSheet({required this.currentSeconds});

  final int currentSeconds;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Auto-delete messages',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Text(
              'New messages disappear for everyone after the timer. '
              'Existing messages are not affected.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: ext.textSecondary),
            ),
          ),
          RadioGroup<int>(
            groupValue: currentSeconds,
            onChanged: (value) {
              if (value != null) {
                Navigator.of(context).pop(value);
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final option in autoDeleteOptions)
                  RadioListTile<int>(
                    value: option.seconds,
                    title: Text(option.label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.inviteLink});

  final String inviteLink;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final ChatInviteRepository _repository =
      TelegramChatInviteRepository.instance();
  ChatInvitePreview? _preview;
  String? _error;
  bool _loading = true;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.previewInviteLink(widget.inviteLink);
      if (!mounted) {
        return;
      }
      setState(() {
        _preview = result.preview;
        _error = result.error;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _join() async {
    if (_joining) {
      return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final summary = await _repository.joinChatByInviteLink(widget.inviteLink);
      if (!mounted) {
        return;
      }
      if ((_preview?.createsJoinRequest ?? false) || summary == null) {
        Navigator.of(context).pop('Join request sent.');
      } else {
        Navigator.of(context).pop(summary);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString();
        _joining = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Join chat',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_preview == null)
              _InviteError(
                ext: ext,
                message: _error ?? 'This invite link is invalid.',
                onRetry: _load,
              )
            else ...[
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: ext.accentPrimary.withValues(alpha: 0.15),
                    child: Text(
                      _preview!.title.trim().isEmpty
                          ? '?'
                          : _preview!.title.trim()[0].toUpperCase(),
                      style: TextStyle(
                        color: ext.accentPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _preview!.title.isEmpty
                              ? 'Unknown chat'
                              : _preview!.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ext.textPrimary,
                          ),
                        ),
                        Text(
                          [
                            if (_preview!.kindLabel.isNotEmpty)
                              _preview!.kindLabel,
                            if (_preview!.memberCount > 0)
                              '${_preview!.memberCount} members',
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 13,
                            color: ext.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_preview!.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  _preview!.description,
                  style: TextStyle(fontSize: 14, color: ext.textPrimary),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  presentableError(_error!),
                  style: TextStyle(color: ext.accentDanger, fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _joining ? null : _join,
                  child: _joining
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _preview!.createsJoinRequest
                              ? 'Request to join'
                              : 'Join',
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InviteError extends StatelessWidget {
  const _InviteError({
    required this.ext,
    required this.message,
    required this.onRetry,
  });

  final ZThemeExtension ext;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.link_off_outlined, size: 40, color: ext.textSecondary),
        const SizedBox(height: 12),
        Text(
          presentableError(message),
          textAlign: TextAlign.center,
          style: TextStyle(color: ext.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}

class _StickerSheet extends StatefulWidget {
  const _StickerSheet();

  @override
  State<_StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<_StickerSheet> {
  late final StickerPickerController _picker = StickerPickerController.create();
  bool _showingTrending = false;

  @override
  void initState() {
    super.initState();
    _picker.loadSets();
  }

  @override
  void dispose() {
    _picker.dispose();
    super.dispose();
  }

  void _toggleTrending() {
    setState(() => _showingTrending = !_showingTrending);
    if (_showingTrending && _picker.trending.isEmpty) {
      _picker.loadTrending();
    }
  }

  Future<void> _confirmRemoveSet(StickerSetSummary set) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove set?'),
        content: Text('“${set.title}” will be removed from your stickers.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _picker.removeInstalledSet(set.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: _picker,
      builder: (context, _) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _showingTrending ? 'Trending' : 'Stickers',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ext.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _toggleTrending,
                        icon: Icon(
                          _showingTrending
                              ? Icons.arrow_back_rounded
                              : Icons.trending_up_rounded,
                        ),
                        tooltip: _showingTrending
                            ? 'Back to my stickers'
                            : 'Trending sticker sets',
                      ),
                    ],
                  ),
                ),
                if (_showingTrending)
                  Expanded(
                    child: _TrendingList(picker: _picker, ext: ext),
                  )
                else if (_picker.isLoadingSets)
                  if (_picker.isLoadingSets)
                    Expanded(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: ext.accentPrimary,
                        ),
                      ),
                    )
                  else if (_picker.lastError != null && _picker.sets.isEmpty)
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                presentableError(_picker.lastError!),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: ext.textSecondary,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _picker.loadSets,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (_picker.sets.isEmpty && _picker.recents.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          'No sticker sets installed.',
                          style: TextStyle(
                            color: ext.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _picker.sets.length + 2,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return ChoiceChip(
                              avatar: const Icon(
                                Icons.history_rounded,
                                size: 18,
                              ),
                              label: const Text('Recent'),
                              selected: _picker.showingRecents,
                              onSelected: (_) => _picker.showRecents(),
                            );
                          }
                          if (index == 1) {
                            return ChoiceChip(
                              avatar: const Icon(Icons.star_rounded, size: 18),
                              label: const Text('Favorites'),
                              selected: _picker.showingFavorites,
                              onSelected: (_) => _picker.showFavorites(),
                            );
                          }
                          final set = _picker.sets[index - 2];
                          final selected = set.id == _picker.selectedSetId;
                          return GestureDetector(
                            onLongPress: () => _confirmRemoveSet(set),
                            child: ChoiceChip(
                              label: Text(set.title),
                              selected: selected,
                              onSelected: (_) => _picker.selectSet(set.id),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _picker.isLoadingStickers
                          ? Center(
                              child: CircularProgressIndicator(
                                color: ext.accentPrimary,
                              ),
                            )
                          : (_picker.showingRecents ||
                                    _picker.showingFavorites) &&
                                _picker.stickers.isEmpty
                          ? Center(
                              child: Text(
                                _picker.showingFavorites
                                    ? 'Long-press a sticker to favorite it.'
                                    : 'Stickers you send appear here.',
                                style: TextStyle(
                                  color: ext.textSecondary,
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 5,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                  ),
                              itemCount: _picker.stickers.length,
                              itemBuilder: (context, index) {
                                final sticker = _picker.stickers[index];
                                return _StickerCell(
                                  ext: ext,
                                  sticker: sticker,
                                  isFavorite: _picker.isFavorite(
                                    sticker.fileId,
                                  ),
                                  onTap: () =>
                                      Navigator.of(context).pop(sticker),
                                  onLongPress: () =>
                                      _picker.toggleFavorite(sticker),
                                );
                              },
                            ),
                    ),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrendingList extends StatelessWidget {
  const _TrendingList({required this.picker, required this.ext});

  final StickerPickerController picker;
  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    if (picker.isLoadingTrending && picker.trending.isEmpty) {
      return Center(child: CircularProgressIndicator(color: ext.accentPrimary));
    }
    if (picker.trendingError != null && picker.trending.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                presentableError(picker.trendingError!),
                textAlign: TextAlign.center,
                style: TextStyle(color: ext.textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: picker.loadTrending,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (picker.trending.isEmpty) {
      return Center(
        child: Text(
          'No trending sets right now.',
          style: TextStyle(color: ext.textSecondary, fontSize: 14),
        ),
      );
    }
    return Column(
      children: [
        if (picker.trendingError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              presentableError(picker.trendingError!),
              style: TextStyle(color: ext.accentDanger, fontSize: 13),
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: picker.trending.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final set = picker.trending[index];
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: ext.sectionBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            set.title.isEmpty ? set.name : set.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: ext.textPrimary,
                            ),
                          ),
                          Text(
                            '${set.stickerCount} stickers',
                            style: TextStyle(
                              fontSize: 13,
                              color: ext.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (picker.isChangingInstall)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ext.accentPrimary,
                        ),
                      )
                    else if (set.isInstalled)
                      TextButton(
                        onPressed: () => picker.toggleTrendingInstall(set),
                        child: const Text('Remove'),
                      )
                    else
                      FilledButton.tonal(
                        onPressed: () => picker.toggleTrendingInstall(set),
                        child: const Text('Add'),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StickerCell extends StatelessWidget {
  const _StickerCell({
    required this.ext,
    required this.sticker,
    required this.onTap,
    this.onLongPress,
    this.isFavorite = false,
  });

  final ZThemeExtension ext;
  final StickerItem sticker;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isFavorite;

  @override
  Widget build(BuildContext context) {
    final path = sticker.thumbnailPath;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: ext.windowBgGrey,
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: path != null && !sticker.isAnimated
                  ? Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          _fallbackGlyph(),
                    )
                  : _fallbackGlyph(),
            ),
            if (isFavorite)
              const Positioned(
                right: 2,
                top: 2,
                child: Icon(Icons.star_rounded, size: 14, color: Colors.amber),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackGlyph() {
    return Center(
      child: Text(
        sticker.emoji.isEmpty ? '✨' : sticker.emoji,
        style: const TextStyle(fontSize: 28),
      ),
    );
  }
}

class _ScheduledSheet extends StatefulWidget {
  const _ScheduledSheet({required this.controller});

  final ChatThreadController controller;

  @override
  State<_ScheduledSheet> createState() => _ScheduledSheetState();
}

class _ScheduledSheetState extends State<_ScheduledSheet> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await widget.controller.refreshScheduledMessages();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _delete(ChatMessage message) async {
    await widget.controller.deleteScheduledMessage(message);
    if (!mounted) {
      return;
    }
    if (widget.controller.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(widget.controller.lastError!))),
      );
    }
    setState(() {});
  }

  Future<void> _editScheduled(ChatMessage message) async {
    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ScheduledEditSheet(
        controller: widget.controller,
        message: message,
        sendLabel: _sendLabel(message.date),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  String _sendLabel(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return 'Today $time';
    }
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
    return '${months[date.month - 1]} ${date.day}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final scheduled = widget.controller.scheduledMessages;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).padding.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'Scheduled messages',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ext.textPrimary,
                    ),
                  ),
                ),
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(color: ext.accentPrimary),
                  )
                else if (scheduled.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: Text(
                      'Nothing scheduled. Long-press the send button to schedule this chat\u2019s next message.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: scheduled.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final message = scheduled[index];
                        return ListTile(
                          onTap: () => _editScheduled(message),
                          title: Text(
                            message.text.isEmpty
                                ? (message.mediaFileName ?? 'Media message')
                                : message.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('Sends ${_sendLabel(message.date)}'),
                          trailing: IconButton(
                            onPressed: () => _delete(message),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: ext.accentDanger,
                            ),
                            tooltip: 'Delete scheduled message',
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ScheduledEditSheet extends StatefulWidget {
  const _ScheduledEditSheet({
    required this.controller,
    required this.message,
    required this.sendLabel,
  });

  final ChatThreadController controller;
  final ChatMessage message;
  final String sendLabel;

  @override
  State<_ScheduledEditSheet> createState() => _ScheduledEditSheetState();
}

class _ScheduledEditSheetState extends State<_ScheduledEditSheet> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.message.text,
  );
  bool _working = false;
  String? _error;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_working) {
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    await action();
    if (!mounted) {
      return;
    }
    final error = widget.controller.lastError;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _working = false;
      _error = error;
    });
  }

  Future<void> _reschedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (date == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) {
      return;
    }
    final sendAt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final validationError = validateScheduledDate(sendAt, now: now);
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    await _run(
      () => widget.controller.rescheduleMessage(widget.message, sendAt),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final editable = widget.message.kind == ChatMessageKind.text;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Scheduled message',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sends ${widget.sendLabel}',
              style: TextStyle(fontSize: 13, color: ext.textSecondary),
            ),
            if (editable) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _textController,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Message text'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                presentableError(_error!),
                style: TextStyle(color: ext.accentDanger, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            if (editable)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _working
                      ? null
                      : () => _run(
                          () => widget.controller.editScheduledMessage(
                            widget.message,
                            _textController.text,
                          ),
                        ),
                  child: const Text('Save text'),
                ),
              ),
            if (editable) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: _working ? null : _reschedule,
                    child: const Text('Reschedule'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: _working
                        ? null
                        : () => _run(
                            () => widget.controller.rescheduleMessage(
                              widget.message,
                              null,
                            ),
                          ),
                    child: const Text('Send now'),
                  ),
                ),
              ],
            ),
            if (_working) ...[
              const SizedBox(height: 12),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}

class _InChatSearchSheet extends StatefulWidget {
  const _InChatSearchSheet({required this.controller, required this.chat});

  final ChatThreadController controller;
  final ChatSummary chat;

  @override
  State<_InChatSearchSheet> createState() => _InChatSearchSheetState();
}

class _InChatSearchSheetState extends State<_InChatSearchSheet> {
  final TextEditingController _queryController = TextEditingController();
  List<ChatMessage> _results = const [];
  bool _loading = false;
  String? _error;
  MessageSearchFilter _filter = MessageSearchFilter.any;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _results = const [];
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await widget.controller.searchMessages(
        query,
        filter: _filter,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _results = results;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = presentableError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPad),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                controller: _queryController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _runSearch(),
                decoration: InputDecoration(
                  hintText: 'Search in ${widget.chat.title}',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    onPressed: _runSearch,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                  filled: true,
                  fillColor: ext.windowBgGrey,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 34,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  _SearchFilterChip(
                    label: 'All',
                    active: _filter == MessageSearchFilter.any,
                    ext: ext,
                    onTap: () {
                      setState(() => _filter = MessageSearchFilter.any);
                      _runSearch();
                    },
                  ),
                  const SizedBox(width: 8),
                  _SearchFilterChip(
                    label: 'Media',
                    active: _filter == MessageSearchFilter.media,
                    ext: ext,
                    onTap: () {
                      setState(() => _filter = MessageSearchFilter.media);
                      _runSearch();
                    },
                  ),
                  const SizedBox(width: 8),
                  _SearchFilterChip(
                    label: 'Files',
                    active: _filter == MessageSearchFilter.files,
                    ext: ext,
                    onTap: () {
                      setState(() => _filter = MessageSearchFilter.files);
                      _runSearch();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: ext.accentDanger),
                        ),
                      ),
                    )
                  : _results.isEmpty
                  ? Center(
                      child: Text(
                        'Search messages in this chat',
                        style: TextStyle(color: ext.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _results.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: ext.dividerColor),
                      itemBuilder: (context, index) {
                        final message = _results[index];
                        final preview = message.text.isEmpty
                            ? (message.mediaFileName ?? 'Media message')
                            : message.text;
                        return ListTile(
                          title: Text(
                            preview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(_formatDate(message.date)),
                          onTap: () => Navigator.of(context).pop(message),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} ${date.hour}:$minute';
  }
}

class _SearchFilterChip extends StatelessWidget {
  const _SearchFilterChip({
    required this.label,
    required this.active,
    required this.ext,
    required this.onTap,
  });

  final String label;
  final bool active;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? ext.accentPrimary : ext.sectionBg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : ext.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color)),
      onTap: onTap,
    );
  }
}

enum _MessageAction { reply, edit, forward, delete, react, select }

class _SelectableBubble extends StatelessWidget {
  const _SelectableBubble({
    required this.ext,
    required this.selecting,
    required this.selected,
    required this.child,
  });

  final ZThemeExtension ext;
  final bool selecting;
  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!selecting) {
      return child;
    }
    return Container(
      decoration: selected
          ? BoxDecoration(
              color: ext.accentPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected ? ext.accentPrimary : ext.textSecondary,
              size: 24,
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.ext,
    required this.count,
    required this.canForward,
    required this.canDelete,
    required this.busy,
    required this.onForward,
    required this.onDelete,
    required this.onClose,
  });

  final ZThemeExtension ext;
  final int count;
  final bool canForward;
  final bool canDelete;
  final bool busy;
  final VoidCallback onForward;
  final VoidCallback onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final reduceGlass = ZenogramThemeController.instance
        .capabilityProfile(context)
        .reduceGlass;
    return Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + bottomPad),
      decoration: BoxDecoration(
        color: reduceGlass
            ? ext.windowBg
            : ext.windowBg.withValues(alpha: 0.82),
        border: Border(top: BorderSide(color: ext.dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: busy ? null : onClose,
            icon: const Icon(Icons.close_rounded),
            color: ext.textSecondary,
          ),
          Text(
            '$count selected',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ext.textPrimary,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: !busy && canForward ? onForward : null,
            icon: const Icon(Icons.forward_rounded),
            color: ext.accentPrimary,
            tooltip: 'Forward',
          ),
          IconButton(
            onPressed: !busy && canDelete ? onDelete : null,
            icon: const Icon(Icons.delete_outline_rounded),
            color: ext.accentDanger,
            tooltip: 'Delete',
          ),
        ],
      ),
    );
  }
}
