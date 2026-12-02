import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/features/calls/application/calls_controller.dart';
import 'package:zenogram/features/calls/domain/call_models.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

class CallsScreen extends StatefulWidget {
  const CallsScreen({super.key});

  @override
  State<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends State<CallsScreen> {
  final CallsController _controller = CallsController.instance();

  @override
  void initState() {
    super.initState();
    _controller.initialize();
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: FrostedAppBar(
            title: const Text('Calls & Streams'),
            actions: [
              IconButton(
                onPressed: _controller.isBusy
                    ? null
                    : _openCreateVideoChatDialog,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _controller.refresh,
            child: switch (_controller.status) {
              CallsStatus.loading || CallsStatus.bootstrapping => const Center(
                child: CircularProgressIndicator(),
              ),
              CallsStatus.signedOut => _CallsStateView(
                ext: ext,
                title: 'Sign in to manage calls',
                message:
                    'Calls and live streams use the active Telegram account state.',
              ),
              CallsStatus.unsupported => _CallsStateView(
                ext: ext,
                title: 'Calls unavailable',
                message:
                    'The current platform build is not wired to Telegram calling surfaces.',
              ),
              CallsStatus.error => _CallsStateView(
                ext: ext,
                title: 'Calls failed to load',
                message: _controller.errorMessage == null
                    ? 'An unknown error occurred.'
                    : presentableError(_controller.errorMessage!),
              ),
              CallsStatus.ready => ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _SectionCard(
                    ext: ext,
                    title: 'Direct Calls',
                    child: _controller.directCalls.isEmpty
                        ? Text(
                            'Zenogram is tracking TDLib call state, but peer voice and video media are still blocked until the native tgcalls bridge is attached. Incoming or ongoing calls appear here and can be ended from this screen.',
                            style: TextStyle(
                              color: ext.textSecondary,
                              height: 1.35,
                            ),
                          )
                        : Column(
                            children: _controller.directCalls
                                .map(
                                  (call) => _DirectCallTile(
                                    ext: ext,
                                    call: call,
                                    busy: _controller.isBusy,
                                    onEnd: () => _controller.discardCall(call),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    ext: ext,
                    title: 'Video Chats & Live Streams',
                    actionLabel: 'Create',
                    onAction: _controller.isBusy
                        ? null
                        : _openCreateVideoChatDialog,
                    child: _controller.videoChats.isEmpty
                        ? Text(
                            'No active video chats or RTMP live streams were found in the current chats.',
                            style: TextStyle(color: ext.textSecondary),
                          )
                        : Column(
                            children: _controller.videoChats
                                .map(
                                  (videoChat) => _VideoChatTile(
                                    ext: ext,
                                    summary: videoChat,
                                    onTap: () => _openVideoChatSheet(videoChat),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                  ),
                  if (_controller.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      presentableError(_controller.errorMessage!),
                      style: TextStyle(color: ext.accentDanger),
                    ),
                  ],
                ],
              ),
            },
          ),
        );
      },
    );
  }

  Future<void> _openCreateVideoChatDialog() async {
    final titleController = TextEditingController();
    try {
      await _runCreateVideoChatDialog(titleController);
    } finally {
      titleController.dispose();
    }
  }

  Future<void> _runCreateVideoChatDialog(
    TextEditingController titleController,
  ) async {
    ChatSummary? selectedChat = _controller.eligibleChats.isEmpty
        ? null
        : _controller.eligibleChats.first;
    var isRtmp = false;

    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Create video chat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<ChatSummary>(
                initialValue: selectedChat,
                items: _controller.eligibleChats
                    .map(
                      (chat) => DropdownMenuItem(
                        value: chat,
                        child: Text(chat.title),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) => setState(() => selectedChat = value),
                decoration: const InputDecoration(labelText: 'Chat'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Create as RTMP live stream'),
                value: isRtmp,
                onChanged: (value) => setState(() => isRtmp = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selectedChat == null
                  ? null
                  : () => Navigator.of(context).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && selectedChat != null) {
      await _controller.createVideoChat(
        chatId: selectedChat!.chatId,
        title: titleController.text,
        isRtmpStream: isRtmp,
      );
    }
  }

  Future<void> _openVideoChatSheet(VideoChatSummary summary) async {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    await showGlassSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary.title,
                style: TextStyle(
                  color: ext.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${summary.chatTitle} - ${summary.participantCount} participants',
                style: TextStyle(color: ext.textSecondary),
              ),
              const SizedBox(height: 6),
              Text(
                summary.statusLabel,
                style: TextStyle(color: ext.textSecondary),
              ),
              const SizedBox(height: 14),
              if (summary.isRtmpStream && summary.canBeManaged)
                FilledButton.icon(
                  onPressed: () => _showRtmpCredentials(summary.chatId),
                  icon: const Icon(Icons.key_rounded),
                  label: const Text('Fetch RTMP credentials'),
                ),
              if (summary.canBeManaged) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _showInviteLinkSheet(summary),
                  icon: const Icon(Icons.link_rounded),
                  label: const Text('Get invite link'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _controller.isBusy
                      ? null
                      : () => _confirmEndVideoChat(summary),
                  icon: const Icon(Icons.call_end_rounded),
                  label: const Text('End video chat'),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Joining peer audio and video is deferred until the native tgcalls bridge is integrated. Live-stream creation, invite links, and RTMP management are already connected to TDLib.',
                style: TextStyle(color: ext.textSecondary, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRtmpCredentials(int chatId) async {
    final credentials = await _controller.loadRtmpCredentials(chatId);
    if (!mounted) {
      return;
    }
    await showGlassDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('RTMP credentials'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(credentials.url),
            const SizedBox(height: 12),
            SelectableText(credentials.streamKey),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: '${credentials.url}\n${credentials.streamKey}',
                ),
              );
              if (!context.mounted) {
                return;
              }
              Navigator.of(context).pop();
            },
            child: const Text('Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInviteLinkSheet(VideoChatSummary summary) async {
    bool canSelfUnmute = false;
    String? inviteLink;
    String? errorMessage;

    await showGlassSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final ext = Theme.of(context).extension<ZThemeExtension>()!;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Invite Link',
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Allow invited users to self-unmute'),
                    value: canSelfUnmute,
                    onChanged: (value) => setState(() => canSelfUnmute = value),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        final loadedLink = await _controller.loadInviteLink(
                          groupCallId: summary.groupCallId,
                          canSelfUnmute: canSelfUnmute,
                        );
                        if (!context.mounted) {
                          return;
                        }
                        setState(() {
                          inviteLink = loadedLink;
                          errorMessage = null;
                        });
                      } catch (error) {
                        setState(() {
                          errorMessage = presentableError(error);
                        });
                      }
                    },
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Load invite link'),
                  ),
                  if (inviteLink != null) ...[
                    const SizedBox(height: 12),
                    SelectableText(inviteLink!),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: inviteLink!),
                        );
                        if (!context.mounted) {
                          return;
                        }
                        Navigator.of(context).pop();
                      },
                      child: const Text('Copy'),
                    ),
                  ],
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorMessage!,
                      style: TextStyle(color: ext.accentDanger),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmEndVideoChat(VideoChatSummary summary) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End video chat'),
        content: Text(
          'End "${summary.title}" for everyone in ${summary.chatTitle}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('End'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.endVideoChat(summary);
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.ext,
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final ZThemeExtension ext;
  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: ext.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (actionLabel != null)
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _DirectCallTile extends StatelessWidget {
  const _DirectCallTile({
    required this.ext,
    required this.call,
    required this.busy,
    required this.onEnd,
  });

  final ZThemeExtension ext;
  final DirectCallSession call;
  final bool busy;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ext.windowBgGrey,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    call.title,
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!call.isEnded)
                  TextButton(
                    onPressed: busy ? null : onEnd,
                    child: const Text('End'),
                  ),
              ],
            ),
            Text(
              '${call.isVideo ? 'Video call' : 'Voice call'} - ${call.stateLabel}',
              style: TextStyle(color: ext.textSecondary, fontSize: 13),
            ),
            if (call.debugInfo != null) ...[
              const SizedBox(height: 8),
              Text(
                call.debugInfo!,
                style: TextStyle(color: ext.textSecondary, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VideoChatTile extends StatelessWidget {
  const _VideoChatTile({
    required this.ext,
    required this.summary,
    required this.onTap,
  });

  final ZThemeExtension ext;
  final VideoChatSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ext.windowBgGrey,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ext.accentPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  summary.isRtmpStream
                      ? Icons.live_tv_rounded
                      : Icons.video_call_rounded,
                  color: ext.accentPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.title,
                      style: TextStyle(
                        color: ext.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${summary.chatTitle} - ${summary.participantCount} participants',
                      style: TextStyle(color: ext.textSecondary, fontSize: 13),
                    ),
                    Text(
                      summary.statusLabel,
                      style: TextStyle(color: ext.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallsStateView extends StatelessWidget {
  const _CallsStateView({
    required this.ext,
    required this.title,
    required this.message,
  });

  final ZThemeExtension ext;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ext.sectionBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Icon(Icons.call_rounded, color: ext.accentPrimary, size: 36),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ext.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ext.textSecondary, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
