import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/ui/screens/story_viewer_screen.dart';

class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  final StoriesController _controller = StoriesController.instance();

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
          appBar: AppBar(
            backgroundColor: ext.appBarBg,
            title: const Text('Stories'),
          ),
          body: RefreshIndicator(
            onRefresh: _controller.refresh,
            child: switch (_controller.status) {
              StoriesStatus.loading || StoriesStatus.bootstrapping =>
                const Center(child: CircularProgressIndicator()),
              StoriesStatus.signedOut => _StateView(
                  ext: ext,
                  title: 'Sign in to view stories',
                  message: 'Stories load from the live Telegram account state.',
                ),
              StoriesStatus.unsupported => _StateView(
                  ext: ext,
                  title: 'Stories unavailable',
                  message:
                      'This build is not connected to the Telegram stories transport on the current platform.',
                ),
              StoriesStatus.error => _StateView(
                  ext: ext,
                  title: 'Stories unavailable',
                  message: _controller.errorMessage ?? 'An unknown error occurred.',
                ),
              StoriesStatus.empty => _StateView(
                  ext: ext,
                  title: 'No active stories',
                  message:
                      'Zenogram did not find active stories in the current Telegram account.',
                ),
              StoriesStatus.ready => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  itemCount: _controller.previews.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final preview = _controller.previews[index];
                    return _StoryCard(
                      preview: preview,
                      ext: ext,
                      onTap: () => _openPreview(preview),
                    );
                  },
                ),
            },
          ),
        );
      },
    );
  }

  Future<void> _openPreview(StoryPreview preview) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(preview: preview),
      ),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({
    required this.preview,
    required this.ext,
    required this.onTap,
  });

  final StoryPreview preview;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ext.sectionBg,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: ext.shadowColor.withValues(alpha: ext.isDark ? 0.18 : 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    ext.accentPrimary,
                    ext.accentSecondary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Text(
                  preview.senderAvatarLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preview.senderTitle,
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${preview.storyCount} stories · ${preview.unreadCount} unread',
                    style: TextStyle(
                      color: ext.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: ext.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _StateView extends StatelessWidget {
  const _StateView({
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
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Icon(Icons.auto_stories_rounded, color: ext.accentPrimary, size: 34),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ext.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ext.textSecondary,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
