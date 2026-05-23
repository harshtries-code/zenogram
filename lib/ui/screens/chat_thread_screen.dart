import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/messages/application/chat_thread_controller.dart';
import 'package:zenogram/features/messages/data/message_repository.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/ui/screens/media_viewer_screen.dart';

class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({super.key, required this.chat});

  final ChatSummary chat;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  late final ChatThreadController _controller;
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = ChatThreadController.forChat(widget.chat);
    unawaited(_initializeThread());
    _scrollController.addListener(_handleScroll);
    _composerController.addListener(() {
      _controller.updateDraft(_composerController.text);
    });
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
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _composerController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      _controller.loadOlderMessages();
    }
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

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: _ChatThreadAppBar(
            chat: widget.chat,
            onSearch: _openInChatSearch,
          ),
          body: Column(
            children: [
              if (_controller.pinnedMessage != null)
                _PinnedMessageBar(
                  ext: ext,
                  message: _controller.pinnedMessage!,
                ),
              Expanded(
                child: _buildMessageList(ext),
              ),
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
                      _controller.lastError!,
                      style: TextStyle(
                        color: ext.accentDanger,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              _ComposerBar(
                controller: _controller,
                composerController: _composerController,
                onSubmit: _submit,
                onAttach: _pickAttachment,
              ),
            ],
          ),
        );
      },
    );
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

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
      itemCount: _controller.messages.length + (_controller.isLoadingMore ? 1 : 0),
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
        final showDate = previous == null || !_sameDay(message.date, previous.date);

        return Column(
          children: [
            if (showDate)
              _DatePill(label: _formatDate(message.date)),
            GestureDetector(
              onTap: () => _onMessageTap(message),
              onLongPress: () => _openMessageActions(message),
              child: _MessageBubble(message: message),
            ),
          ],
        );
      },
    );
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

    if (!message.hasPhoto && !message.hasVideo) {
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
    final choice = await showModalBottomSheet<_MessageAction>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final ext = Theme.of(context).extension<ZThemeExtension>()!;
        return SafeArea(
          child: Wrap(
            children: [
              if (!message.isService)
                _ActionTile(
                  icon: Icons.reply_rounded,
                  label: 'Reply',
                  color: ext.textPrimary,
                  onTap: () => Navigator.of(context).pop(_MessageAction.reply),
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

  Future<void> _openForwardSheet(ChatMessage message) async {
    final chats = TelegramChatRepository.instance()
        .currentChats
        .where((chat) => chat.chatId != widget.chat.chatId)
        .toList(growable: false);
    final targetChat = await showModalBottomSheet<ChatSummary>(
      context: context,
      showDragHandle: true,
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

  Future<void> _confirmDelete(ChatMessage message) async {
    final choice = await showDialog<bool>(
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

  Future<void> _openInChatSearch() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _InChatSearchSheet(
        controller: _controller,
        chat: widget.chat,
      ),
    );
  }

  Future<void> _pickAttachment() async {
    final kind = await showModalBottomSheet<AttachmentSendKind>(
      context: context,
      showDragHandle: true,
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
          ],
        ),
      ),
    );

    if (kind == null) {
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: switch (kind) {
        AttachmentSendKind.image => FileType.image,
        AttachmentSendKind.video => FileType.video,
        AttachmentSendKind.document => FileType.any,
      },
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty) {
      return;
    }

    final caption =
        _composerController.text.trim().isEmpty ? null : _composerController.text.trim();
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
    required this.onSearch,
  });

  final ChatSummary chat;
  final VoidCallback onSearch;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AppBar(
      backgroundColor: ext.appBarBg,
      titleSpacing: 0,
      title: Row(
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
                Text(
                  _subtitleForChat(chat.type),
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
      actions: [
        IconButton(
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded),
        ),
      ],
    );
  }

  String _subtitleForChat(TelegramConversationType type) {
    switch (type) {
      case TelegramConversationType.group:
        return 'group';
      case TelegramConversationType.channel:
        return 'channel';
      case TelegramConversationType.bot:
        return 'bot';
      case TelegramConversationType.privateChat:
        return 'last seen recently';
    }
  }
}

class _PinnedMessageBar extends StatelessWidget {
  const _PinnedMessageBar({
    required this.ext,
    required this.message,
  });

  final ZThemeExtension ext;
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final preview =
        message.text.isEmpty ? (message.mediaFileName ?? 'Media message') : message.text;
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
    );
  }
}

class _ComposerBar extends StatelessWidget {
  const _ComposerBar({
    required this.controller,
    required this.composerController,
    required this.onSubmit,
    required this.onAttach,
  });

  final ChatThreadController controller;
  final TextEditingController composerController;
  final VoidCallback onSubmit;
  final Future<void> Function() onAttach;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: ext.sectionBg,
        border: Border(top: BorderSide(color: ext.dividerColor)),
      ),
      padding: EdgeInsets.fromLTRB(10, 8, 10, bottomPadding + 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (controller.replyTarget != null || controller.editingMessage != null)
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
              CircleAvatar(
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
                    style: TextStyle(
                      fontSize: 13,
                      color: ext.textSecondary,
                    ),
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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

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

    final bubbleColor = message.isOutgoing ? ext.bubbleOutgoing : ext.bubbleIncoming;
    final textColor = message.isOutgoing ? Colors.white : ext.textPrimary;
    final time = _formatTime(message.date);

    return Align(
      alignment: message.isOutgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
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
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox(height: 160, child: ColoredBox(color: Colors.black12)),
                ),
              if (message.hasPhoto && message.mediaLocalPath == null)
                _MediaPlaceholder(
                  icon: Icons.photo_rounded,
                  label: 'Photo',
                  textColor: textColor,
                ),
              if (message.hasVideo)
                _MediaPlaceholder(
                  icon: Icons.play_circle_fill_rounded,
                  label: message.mediaFileName ?? 'Video',
                  textColor: textColor,
                ),
              if (message.kind == ChatMessageKind.document)
                _MediaPlaceholder(
                  icon: Icons.insert_drive_file_rounded,
                  label: message.mediaFileName ?? 'Document',
                  textColor: textColor,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        message.text.isEmpty ? _fallbackBodyText(message) : message.text,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 15,
                          height: 1.35,
                        ),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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

  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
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

class _InChatSearchSheet extends StatefulWidget {
  const _InChatSearchSheet({
    required this.controller,
    required this.chat,
  });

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
        _error = error.toString();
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
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                color: ext.dividerColor,
                              ),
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
                                  onTap: () => Navigator.of(context).pop(),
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

enum _MessageAction { reply, edit, forward, delete }
