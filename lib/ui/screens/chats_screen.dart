import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/application/chat_list_controller.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';
import 'package:zenogram/ui/screens/stories_screen.dart';
import 'package:zenogram/ui/screens/story_viewer_screen.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPad = MediaQuery.of(context).padding.bottom + 90;

    return AnimatedBuilder(
      animation: Listenable.merge([_controller, _storiesController]),
      builder: (context, _) {
        final chats = _controller.visibleChats;
        final storyPreviews = _storiesController.previews;

        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: const ZenogramAppBar(),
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
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _SearchPill(ext: ext, label: 'Search'),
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
                    child: _FolderStrip(controller: _controller),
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

                        return _ChatTile(
                          chat: chats[index],
                          ext: ext,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ChatThreadScreen(chat: chats[index]),
                            ),
                          ),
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
                      message:
                          _controller.errorMessage ??
                          'An unknown error blocked chat loading.',
                    ),
                  ),
                  ChatListStatus.bootstrapping || ChatListStatus.loading =>
                    SliverToBoxAdapter(child: _LoadingState(ext: ext)),
                },
              ],
            ),
          ),
        );
      },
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

class _FolderStrip extends StatelessWidget {
  const _FolderStrip({required this.controller});

  final ChatListController controller;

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
          final folder = folders[index - 1];
          return _Chip(
            active: controller.selectedFolderId == folder.folderId,
            label: folder.title,
            ext: ext,
            onTap: () => controller.selectFolder(folder.folderId),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemCount: folders.length + 1,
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
  });

  final bool active;
  final String label;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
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
  const _ChatTile({required this.chat, required this.ext, required this.onTap});

  final ChatSummary chat;
  final ZThemeExtension ext;
  final VoidCallback onTap;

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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Container(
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
            ),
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
                        child: Text(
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
                            '${chat.unreadCount}',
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
