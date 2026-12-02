import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/data/stories_repository.dart';
import 'package:zenogram/features/stories/domain/story_interactions.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/ui/screens/story_viewer_screen.dart';

class StoryArchiveScreen extends StatefulWidget {
  const StoryArchiveScreen({super.key});

  @override
  State<StoryArchiveScreen> createState() => _StoryArchiveScreenState();
}

class _StoryArchiveScreenState extends State<StoryArchiveScreen> {
  final StoriesController _controller = StoriesController.instance();

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refreshArchive());
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(
        title: Text(
          'My archive',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ext.textPrimary,
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final archive = _controller.archive;
          if (_controller.isArchiveLoading && archive.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.archiveError != null && archive.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.archive_outlined,
                      size: 48,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      presentableError(_controller.archiveError!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _controller.refreshArchive,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (archive.isEmpty) {
            return Center(
              child: Text(
                'No archived stories yet.',
                style: TextStyle(color: ext.textSecondary, fontSize: 15),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: archive.length + (_controller.archiveHasMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index >= archive.length) {
                return Center(
                  child: _controller.isArchiveLoading
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        )
                      : TextButton(
                          onPressed: _controller.loadMoreArchive,
                          child: const Text('Load more'),
                        ),
                );
              }
              final story = archive[index];
              return _ArchiveTile(
                ext: ext,
                story: story,
                busy: _controller.isArchiveLoading,
                onOpen: () => _open(story),
                onDelete: () => _delete(story),
                onPrivacy: () => _editPrivacy(story),
                onViewers: () => _openViewers(story),
                onEditCaption: () => _editCaption(story),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _open(StoryDetail story) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(
          preview: StoryPreview(
            senderChatId: story.senderChatId,
            senderTitle: 'My archive',
            senderAvatarLabel: 'A',
            latestStoryId: story.storyId,
            unreadCount: 0,
            storyCount: 1,
            storyIds: [story.storyId],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(StoryDetail story) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete story?'),
        content: const Text(
          'This removes the story from your archive permanently.',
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
    final deleted = await _controller.deleteArchivedStory(story);
    if (mounted && !deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            presentableError(_controller.archiveError ?? 'Delete failed.'),
          ),
        ),
      );
    }
  }

  Future<void> _openViewers(StoryDetail story) async {
    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ViewersSheet(story: story),
    );
  }

  Future<void> _editCaption(StoryDetail story) async {
    final caption = await showGlassSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CaptionSheet(story: story),
    );
    if (caption == null || !mounted) {
      return;
    }
    final updated = await _controller.editArchivedStoryCaption(story, caption);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated
              ? 'Caption updated.'
              : presentableError(
                  _controller.archiveError ?? 'Could not update caption.',
                ),
        ),
      ),
    );
  }

  Future<void> _editPrivacy(StoryDetail story) async {
    final result =
        await showGlassSheet<({StoryPrivacy privacy, bool postedToChatPage})>(
          context: context,
          builder: (_) => _PrivacySheet(story: story),
        );
    if (result == null || !mounted) {
      return;
    }
    final privacyOk = await _controller.updateArchivedStoryPrivacy(
      story,
      result.privacy,
    );
    final pageOk =
        !mounted ||
        result.postedToChatPage == story.isPostedToChatPage ||
        await _controller.setArchivedStoryPostedToChatPage(
          story,
          result.postedToChatPage,
        );
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          privacyOk && pageOk
              ? 'Story is now visible to ${result.privacy.label.toLowerCase()}.'
              : presentableError(
                  _controller.archiveError ?? 'Could not update privacy.',
                ),
        ),
      ),
    );
  }
}

class _ViewersSheet extends StatefulWidget {
  const _ViewersSheet({required this.story});

  final StoryDetail story;

  @override
  State<_ViewersSheet> createState() => _ViewersSheetState();
}

class _ViewersSheetState extends State<_ViewersSheet> {
  final StoriesRepository _repository = TelegramStoriesRepository.instance();
  List<StoryViewerEntry> _viewers = const [];
  int _totalCount = 0;
  String _nextOffset = '';
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loadingMore) {
      return;
    }
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = await _repository.storyViewers(
        storyId: widget.story.storyId,
        offset: _nextOffset,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _viewers = [..._viewers, ...page.viewers];
        _totalCount = page.totalCount;
        _nextOffset = page.nextOffset;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  String _timeLabel(int timestamp) {
    if (timestamp <= 0) {
      return '';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final time =
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return time;
    }
    return '${date.day}/${date.month} $time';
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _totalCount == 1 ? '1 view' : '$_totalCount views',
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
              else if (_error != null && _viewers.isEmpty)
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
                          onPressed: _loadMore,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_viewers.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      'No views yet.',
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: _viewers.length + (_nextOffset.isEmpty ? 0 : 1),
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      if (index >= _viewers.length) {
                        if (!_loadingMore) {
                          _loadMore();
                        }
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final viewer = _viewers[index];
                      final initial = viewer.displayName.trim().isEmpty
                          ? '?'
                          : viewer.displayName.trim()[0].toUpperCase();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: ext.accentPrimary.withValues(
                            alpha: 0.15,
                          ),
                          child: Text(
                            initial,
                            style: TextStyle(
                              color: ext.accentPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          viewer.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(viewer.actionLabel),
                        trailing: Text(
                          _timeLabel(viewer.dateSeconds),
                          style: TextStyle(
                            fontSize: 12,
                            color: ext.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptionSheet extends StatefulWidget {
  const _CaptionSheet({required this.story});

  final StoryDetail story;

  @override
  State<_CaptionSheet> createState() => _CaptionSheetState();
}

class _CaptionSheetState extends State<_CaptionSheet> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.story.caption,
  );

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            const Text(
              'Edit caption',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _textController,
              minLines: 1,
              maxLines: 5,
              maxLength: 1024,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Caption',
                hintText: 'Say something about this story',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(_textController.text.trim()),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacySheet extends StatefulWidget {
  const _PrivacySheet({required this.story});

  final StoryDetail story;

  @override
  State<_PrivacySheet> createState() => _PrivacySheetState();
}

class _PrivacySheetState extends State<_PrivacySheet> {
  StoryPrivacy _privacy = StoryPrivacy.contacts;
  late bool _postedToChatPage = widget.story.isPostedToChatPage;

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
            const Text(
              'Who can see this story',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            SegmentedButton<StoryPrivacy>(
              segments: [
                for (final option in StoryPrivacy.values)
                  ButtonSegment(value: option, label: Text(option.label)),
              ],
              selected: {_privacy},
              onSelectionChanged: (selected) =>
                  setState(() => _privacy = selected.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _postedToChatPage,
              activeThumbColor: ext.accentPrimary,
              contentPadding: EdgeInsets.zero,
              title: const Text('Show on my chat page'),
              subtitle: const Text('Keep this story visible after it expires.'),
              onChanged: (value) => setState(() => _postedToChatPage = value),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(
                  context,
                ).pop((privacy: _privacy, postedToChatPage: _postedToChatPage)),
                child: const Text('Apply'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchiveTile extends StatelessWidget {
  const _ArchiveTile({
    required this.ext,
    required this.story,
    required this.busy,
    required this.onOpen,
    required this.onDelete,
    required this.onPrivacy,
    required this.onViewers,
    required this.onEditCaption,
  });

  final ZThemeExtension ext;
  final StoryDetail story;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback onPrivacy;
  final VoidCallback onViewers;
  final VoidCallback onEditCaption;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(story.date * 1000);
    final label =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
    return Container(
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(
          story.kind == StoryContentKind.video
              ? Icons.videocam_rounded
              : Icons.photo_rounded,
          color: ext.accentPrimary,
        ),
        title: Text(
          story.caption.isEmpty ? 'Story' : story.caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(label),
        onLongPress: busy ? null : onEditCaption,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: busy ? null : onViewers,
              icon: Icon(Icons.visibility_outlined, color: ext.textSecondary),
              tooltip: 'Who viewed this story',
            ),
            IconButton(
              onPressed: busy ? null : onPrivacy,
              icon: Icon(Icons.lock_outline_rounded, color: ext.textSecondary),
              tooltip: 'Who can see this story',
            ),
            IconButton(
              onPressed: busy ? null : onDelete,
              icon: Icon(Icons.delete_outline_rounded, color: ext.accentDanger),
              tooltip: 'Delete story',
            ),
          ],
        ),
        onTap: onOpen,
      ),
    );
  }
}
