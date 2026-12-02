import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';

class MediaViewerScreen extends StatefulWidget {
  const MediaViewerScreen({super.key, required this.message});

  final ChatMessage message;

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen> {
  VideoPlayerController? _videoController;
  Future<void>? _initializeVideo;

  bool get _isVideo => widget.message.hasVideo || widget.message.hasVideoNote;

  @override
  void initState() {
    super.initState();
    if (_isVideo && widget.message.mediaLocalPath != null) {
      _videoController = VideoPlayerController.file(
        File(widget.message.mediaLocalPath!),
      );
      _initializeVideo = _videoController!.initialize();
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaPath = widget.message.mediaLocalPath;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: FrostedAppBar(
        tint: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.message.mediaFileName ?? 'Media',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: mediaPath == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This media is still downloading. Reopen it when the file is ready.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ),
            )
          : _isVideo
          ? _VideoSurface(
              controller: _videoController,
              initializeVideo: _initializeVideo,
            )
          : Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Image.file(File(mediaPath), fit: BoxFit.contain),
              ),
            ),
    );
  }
}

class _VideoSurface extends StatefulWidget {
  const _VideoSurface({
    required this.controller,
    required this.initializeVideo,
  });

  final VideoPlayerController? controller;
  final Future<void>? initializeVideo;

  @override
  State<_VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<_VideoSurface> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final initializeVideo = widget.initializeVideo;
    if (controller == null || initializeVideo == null) {
      return const Center(
        child: Text(
          'Video is unavailable.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return FutureBuilder<void>(
      future: initializeVideo,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'This video could not be played.',
              style: TextStyle(color: Colors.white70),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AspectRatio(
                aspectRatio: controller.value.aspectRatio == 0
                    ? 16 / 9
                    : controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    if (controller.value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }
                  });
                },
                icon: Icon(
                  controller.value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
                label: Text(controller.value.isPlaying ? 'Pause' : 'Play'),
              ),
            ],
          ),
        );
      },
    );
  }
}
