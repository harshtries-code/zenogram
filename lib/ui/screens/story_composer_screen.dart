import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';

class StoryComposerScreen extends StatefulWidget {
  const StoryComposerScreen({super.key});

  @override
  State<StoryComposerScreen> createState() => _StoryComposerScreenState();
}

class _StoryComposerScreenState extends State<StoryComposerScreen> {
  final StoriesController _controller = StoriesController.instance();
  final TextEditingController _captionController = TextEditingController();

  String? _filePath;
  bool _isVideo = false;
  int _videoDurationSeconds = 0;
  StoryPrivacy _privacy = StoryPrivacy.contacts;
  VideoPlayerController? _previewController;
  bool _probing = false;

  @override
  void dispose() {
    _captionController.dispose();
    _previewController?.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.media,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null) {
      return;
    }
    await _previewController?.dispose();
    _previewController = null;
    final isVideo = _looksLikeVideo(path);
    setState(() {
      _filePath = path;
      _isVideo = isVideo;
      _videoDurationSeconds = 0;
      _probing = isVideo;
    });
    if (!isVideo) {
      return;
    }
    try {
      final controller = VideoPlayerController.file(File(path));
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _previewController = controller;
        _videoDurationSeconds = controller.value.duration.inSeconds;
        _probing = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _probing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This video could not be read.')),
      );
    }
  }

  bool _looksLikeVideo(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.3gp') ||
        lower.endsWith('.avi');
  }

  Future<void> _post() async {
    final filePath = _filePath;
    if (filePath == null || _probing) {
      return;
    }
    final posted = await _controller.postStory(
      filePath: filePath,
      isVideo: _isVideo,
      videoDurationSeconds: _videoDurationSeconds,
      caption: _captionController.text,
      privacy: _privacy,
    );
    if (!mounted) {
      return;
    }
    if (posted) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          presentableError(_controller.postError ?? 'Something went wrong.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final posting = _controller.isPosting;
        final filePath = _filePath;
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: FrostedAppBar(
            title: const Text('New story'),
            actions: [
              TextButton(
                onPressed: filePath == null || posting || _probing
                    ? null
                    : _post,
                child: Text(posting ? 'Posting…' : 'Post'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _PreviewCard(
                ext: ext,
                filePath: filePath,
                isVideo: _isVideo,
                probing: _probing,
                previewController: _previewController,
                onPick: posting ? null : _pickMedia,
                onTogglePlayback: _togglePlayback,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _captionController,
                maxLength: 200,
                maxLines: 3,
                enabled: !posting,
                decoration: const InputDecoration(
                  labelText: 'Caption (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Who can see this',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ext.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<StoryPrivacy>(
                segments: [
                  for (final option in StoryPrivacy.values)
                    ButtonSegment(value: option, label: Text(option.label)),
                ],
                selected: {_privacy},
                onSelectionChanged: posting
                    ? null
                    : (selected) => setState(() => _privacy = selected.single),
              ),
              if (posting) ...[
                const SizedBox(height: 16),
                Center(
                  child: CircularProgressIndicator(color: ext.accentPrimary),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _togglePlayback() {
    final controller = _previewController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    setState(() {
      if (controller.value.isPlaying) {
        controller.pause();
      } else {
        controller.play();
      }
    });
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.ext,
    required this.filePath,
    required this.isVideo,
    required this.probing,
    required this.previewController,
    required this.onPick,
    required this.onTogglePlayback,
  });

  final ZThemeExtension ext;
  final String? filePath;
  final bool isVideo;
  final bool probing;
  final VideoPlayerController? previewController;
  final VoidCallback? onPick;
  final VoidCallback onTogglePlayback;

  @override
  Widget build(BuildContext context) {
    final path = filePath;
    return Container(
      height: 320,
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: path == null
          ? InkWell(
              onTap: onPick,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate_rounded,
                    size: 44,
                    color: ext.accentPrimary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Choose a photo or video',
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                if (!isVideo)
                  Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Text(
                        'Preview unavailable',
                        style: TextStyle(color: ext.textSecondary),
                      ),
                    ),
                  )
                else if (previewController != null &&
                    previewController!.value.isInitialized)
                  GestureDetector(
                    onTap: onTogglePlayback,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: previewController!.value.size.width,
                            height: previewController!.value.size.height,
                            child: VideoPlayer(previewController!),
                          ),
                        ),
                        if (!previewController!.value.isPlaying)
                          const Center(
                            child: Icon(
                              Icons.play_circle_fill_rounded,
                              size: 56,
                              color: Colors.white70,
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  Center(
                    child: probing
                        ? CircularProgressIndicator(color: ext.accentPrimary)
                        : Icon(
                            Icons.videocam_off_rounded,
                            size: 44,
                            color: ext.textSecondary,
                          ),
                  ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FilledButton.tonalIcon(
                    onPressed: onPick,
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: const Text('Change'),
                  ),
                ),
              ],
            ),
    );
  }
}
