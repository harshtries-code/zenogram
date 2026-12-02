import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/search/application/global_search_controller.dart';
import 'package:zenogram/features/search/domain/global_search_result.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _textController = TextEditingController();
  late final GlobalSearchController _controller;

  @override
  void initState() {
    super.initState();
    _controller = GlobalSearchController.instance();
    _controller.initialize();
    _textController.addListener(
      () => _controller.updateQuery(_textController.text),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPad = MediaQuery.of(context).padding.bottom + 90;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: _SearchField(
                    controller: _textController,
                    ext: ext,
                    onClear: () {
                      _textController.clear();
                      _controller.clear();
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: GlobalSearchFilter.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final filter = GlobalSearchFilter.values[index];
                        final active = filter == _controller.filter;
                        return GestureDetector(
                          onTap: () => _controller.setFilter(filter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: active ? ext.accentPrimary : ext.sectionBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: active
                                    ? ext.accentPrimary
                                    : ext.dividerColor,
                              ),
                            ),
                            child: Text(
                              filter.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: active
                                    ? Colors.white
                                    : ext.textSecondary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Expanded(child: _buildBody(ext, bottomPad)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(ZThemeExtension ext, double bottomPad) {
    if (_controller.query.trim().isEmpty) {
      final recentChats = _controller.recentChats;
      if (recentChats.isEmpty) {
        return Center(
          child: Text(
            'Search chats and messages',
            style: TextStyle(color: ext.textSecondary),
          ),
        );
      }

      return ListView.builder(
        padding: EdgeInsets.only(bottom: bottomPad),
        itemCount: recentChats.length,
        itemBuilder: (context, index) {
          final chat = recentChats[index];
          return _ChatTile(
            chat: chat,
            ext: ext,
            subtitle: chat.preview,
            onTap: () => _openChat(chat),
          );
        },
      );
    }

    switch (_controller.status) {
      case GlobalSearchStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case GlobalSearchStatus.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _controller.errorMessage == null
                  ? 'Search failed.'
                  : presentableError(_controller.errorMessage!),
              textAlign: TextAlign.center,
              style: TextStyle(color: ext.accentDanger),
            ),
          ),
        );
      case GlobalSearchStatus.empty:
        return Center(
          child: Text(
            'No results found',
            style: TextStyle(color: ext.textSecondary),
          ),
        );
      case GlobalSearchStatus.ready:
        final result = _controller.result;
        return ListView(
          padding: EdgeInsets.only(bottom: bottomPad),
          children: [
            if (result.chatResults.isNotEmpty)
              _SectionHeader(label: 'Chats', ext: ext),
            ...result.chatResults.map(
              (chat) => _ChatTile(
                chat: chat,
                ext: ext,
                subtitle: chat.preview,
                onTap: () => _openChat(chat),
              ),
            ),
            if (result.messageResults.isNotEmpty)
              _SectionHeader(label: 'Messages', ext: ext),
            ...result.messageResults.map(
              (hit) => _MessageHitTile(
                hit: hit,
                ext: ext,
                onTap: () => _openChatAtMessage(hit),
              ),
            ),
          ],
        );
      case GlobalSearchStatus.idle:
        return const SizedBox.shrink();
    }
  }

  Future<void> _openChat(ChatSummary chat) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatThreadScreen(chat: chat)),
    );
  }

  Future<void> _openChatAtMessage(GlobalMessageSearchHit hit) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatThreadScreen(chat: hit.chat, jumpToMessageId: hit.message.id),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.ext,
    required this.onClear,
  });

  final TextEditingController controller;
  final ZThemeExtension ext;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(23),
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
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(fontSize: 16, color: ext.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search chats and messages',
                hintStyle: TextStyle(fontSize: 16, color: ext.textSecondary),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              onPressed: onClear,
              icon: Icon(Icons.close_rounded, color: ext.textSecondary),
            )
          else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.ext});

  final String label;
  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: ext.textSecondary,
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    required this.chat,
    required this.ext,
    required this.subtitle,
    required this.onTap,
  });

  final ChatSummary chat;
  final ZThemeExtension ext;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: chat.avatarColor,
        child: Text(
          chat.avatarLabel,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        chat.title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ext.textPrimary,
        ),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: ext.textSecondary),
            ),
      trailing: Text(
        chat.timestampLabel,
        style: TextStyle(fontSize: 12, color: ext.textSecondary),
      ),
    );
  }
}

class _MessageHitTile extends StatelessWidget {
  const _MessageHitTile({
    required this.hit,
    required this.ext,
    required this.onTap,
  });

  final GlobalMessageSearchHit hit;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = hit.message.text.isEmpty
        ? (hit.message.mediaFileName ?? 'Media message')
        : hit.message.text;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: hit.chat.avatarColor,
        child: Text(
          hit.chat.avatarLabel,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        hit.chat.title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: ext.textPrimary,
        ),
      ),
      subtitle: Text(
        preview,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 13, color: ext.textSecondary),
      ),
    );
  }
}
