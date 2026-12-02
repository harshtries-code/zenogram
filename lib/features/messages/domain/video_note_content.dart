import 'package:flutter/foundation.dart';

/// The downloadable payload of a round video message.
@immutable
class VideoNoteContent {
  const VideoNoteContent({this.fileId, this.localPath, this.durationSeconds});

  final int? fileId;
  final String? localPath;
  final int? durationSeconds;
}

/// Extracts the video file from a `messageVideoNote` content block.
VideoNoteContent parseVideoNote(Map<String, dynamic>? content) {
  final note = content?['video_note'] as Map<String, dynamic>?;
  final file = note?['video'] as Map<String, dynamic>?;
  return VideoNoteContent(
    fileId: file?['id'] as int?,
    localPath: _completedPath(file),
    durationSeconds: note?['duration'] as int?,
  );
}

String? _completedPath(Map<String, dynamic>? file) {
  final local = file?['local'] as Map<String, dynamic>?;
  final completed = local?['is_downloading_completed'] as bool? ?? false;
  final path = local?['path'] as String?;
  if (!completed || path == null || path.isEmpty) {
    return null;
  }
  return path;
}
