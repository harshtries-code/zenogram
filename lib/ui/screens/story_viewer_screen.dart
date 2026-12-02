import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';

class StoryViewerScreen extends StatefulWidget {
  const StoryViewerScreen({super.key, required this.preview});

  final StoryPreview preview;

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  final StoriesController _controller = StoriesController.instance();
  late int _currentIndex;
  StoryDetail? _currentStory;
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.preview.storyIds.length - 1;
    _loadCurrentStory();
  }

  @override
  Widget build(BuildContext context) {
    final title = _currentStory?.senderTitle ?? widget.preview.senderTitle;

    final repostable =
        _currentStory != null &&
        _currentStory!.kind != StoryContentKind.unsupported;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: FrostedAppBar(
        tint: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title),
        actions: [
          if (repostable)
            IconButton(
              onPressed: _repostCurrent,
              icon: const Icon(Icons.repeat_rounded),
              tooltip: 'Repost',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: List.generate(widget.preview.storyIds.length, (
                  index,
                ) {
                  final active = index == _currentIndex;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 4,
                      margin: EdgeInsets.only(
                        right: index == widget.preview.storyIds.length - 1
                            ? 0
                            : 6,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(child: Center(child: _buildBody())),
            if (_currentStory != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _currentStory!.caption.isEmpty
                            ? 'Story ${_currentIndex + 1} of ${widget.preview.storyCount}'
                            : _currentStory!.caption,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _NavButton(
                      icon: Icons.chevron_left_rounded,
                      enabled: _currentIndex > 0,
                      onTap: _currentIndex > 0 ? _goPrevious : null,
                    ),
                    const SizedBox(width: 8),
                    _NavButton(
                      icon: Icons.chevron_right_rounded,
                      enabled:
                          _currentIndex < widget.preview.storyIds.length - 1,
                      onTap: _currentIndex < widget.preview.storyIds.length - 1
                          ? _goNext
                          : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const CircularProgressIndicator(color: Colors.white);
    }

    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _errorMessage!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
      );
    }

    final story = _currentStory;
    if (story == null) {
      return const Text(
        'Story unavailable',
        style: TextStyle(color: Colors.white),
      );
    }

    switch (story.kind) {
      case StoryContentKind.photo:
        if (story.mediaPath == null) {
          return _DownloadPrompt(
            label: 'Photo is available but not downloaded yet.',
            onDownload: () => _downloadAndReload(story),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Image.file(
            File(story.mediaPath!),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Text(
              'Unable to open photo',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      case StoryContentKind.video:
        if (story.mediaPath == null) {
          return _DownloadPrompt(
            label: 'Video is available but not downloaded yet.',
            onDownload: () => _downloadAndReload(story),
          );
        }
        return _StoryVideoPane(path: story.mediaPath!);
      case StoryContentKind.unsupported:
        return const Text(
          'This story type is not supported in the current TDLib build.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white),
        );
    }
  }

  Future<void> _loadCurrentStory() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final story = await _controller.loadStory(
        senderChatId: widget.preview.senderChatId,
        storyId: widget.preview.storyIds[_currentIndex],
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _currentStory = story;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = presentableError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _downloadAndReload(StoryDetail story) async {
    await _controller.downloadStoryMedia(story);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _loadCurrentStory();
  }

  Future<void> _repostCurrent() async {
    var story = _currentStory;
    if (story == null || story.kind == StoryContentKind.unsupported) {
      return;
    }
    if (story.mediaPath == null) {
      await _downloadAndReload(story);
      story = _currentStory;
      if (!mounted || story?.mediaPath == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    final posted = await showGlassSheet<bool>(
      context: context,
      builder: (_) => _RepostSheet(controller: _controller, story: story!),
    );
    if (posted == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Story reposted.')));
    }
  }

  void _goPrevious() {
    setState(() => _currentIndex -= 1);
    _loadCurrentStory();
  }

  void _goNext() {
    setState(() => _currentIndex += 1);
    _loadCurrentStory();
  }
}

class _RepostSheet extends StatefulWidget {
  const _RepostSheet({required this.controller, required this.story});

  final StoriesController controller;
  final StoryDetail story;

  @override
  State<_RepostSheet> createState() => _RepostSheetState();
}

class _RepostSheetState extends State<_RepostSheet> {
  StoryPrivacy _privacy = StoryPrivacy.contacts;
  bool _working = false;
  String? _error;

  Future<void> _submit() async {
    if (_working) {
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    final ok = await widget.controller.repostStory(
      story: widget.story,
      privacy: _privacy,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _working = false;
      _error = widget.controller.postError ?? 'Could not repost this story.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Repost story',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'From ${widget.story.senderTitle}',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<StoryPrivacy>(
              segments: [
                for (final option in StoryPrivacy.values)
                  ButtonSegment(value: option, label: Text(option.label)),
              ],
              selected: {_privacy},
              onSelectionChanged: _working
                  ? null
                  : (selected) => setState(() => _privacy = selected.first),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                presentableError(_error!),
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _working ? null : _submit,
                child: _working
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Repost'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: enabled ? 0.16 : 0.08),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: enabled ? Colors.white : Colors.white.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _DownloadPrompt extends StatelessWidget {
  const _DownloadPrompt({required this.label, required this.onDownload});

  final String label;
  final Future<void> Function() onDownload;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.download_rounded, color: Colors.white, size: 38),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onDownload,
          child: const Text('Download story media'),
        ),
      ],
    );
  }
}

class _StoryVideoPane extends StatefulWidget {
  const _StoryVideoPane({required this.path});

  final String path;

  @override
  State<_StoryVideoPane> createState() => _StoryVideoPaneState();
}

class _StoryVideoPaneState extends State<_StoryVideoPane> {
  VideoPlayerController? _controller;
  int _generation = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant _StoryVideoPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _controller?.dispose();
      _controller = null;
      _failed = false;
      _initialize();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    final generation = ++_generation;
    final controller = VideoPlayerController.file(File(widget.path));
    try {
      await controller.initialize();
      await controller.play();
    } catch (_) {
      controller.dispose();
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() => _failed = true);
      return;
    }
    if (!mounted || generation != _generation) {
      controller.dispose();
      return;
    }
    setState(() {
      _failed = false;
      _controller = controller;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Text(
        'Unable to play this video.',
        style: TextStyle(color: Colors.white),
      );
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const CircularProgressIndicator(color: Colors.white);
    }

    return GestureDetector(
      onTap: () {
        if (controller.value.isPlaying) {
          controller.pause();
        } else {
          controller.play();
        }
        setState(() {});
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
          if (!controller.value.isPlaying)
            const CircleAvatar(
              radius: 28,
              backgroundColor: Colors.black54,
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
        ],
      ),
    );
  }
}
