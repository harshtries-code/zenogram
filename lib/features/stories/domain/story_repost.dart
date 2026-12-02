import 'package:flutter/foundation.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';

/// A validated repost payload: the original story's media plus its
/// `from_story_full_id` attribution for `sendStory`.
@immutable
class StoryRepostDraft {
  const StoryRepostDraft._({required this.content, required this.fromStory});

  /// Builds the draft, throwing a [StateError] with a user-readable
  /// message when the story cannot be reposted as-is.
  factory StoryRepostDraft.fromStory(StoryDetail story) {
    final mediaPath = story.mediaPath;
    if (story.kind == StoryContentKind.unsupported) {
      throw StateError('This story type cannot be reposted.');
    }
    if (mediaPath == null || mediaPath.isEmpty) {
      throw StateError('Download the story media before reposting it.');
    }
    if (story.kind == StoryContentKind.video &&
        story.videoDurationSeconds <= 0) {
      throw StateError('This video has an unknown length.');
    }
    return StoryRepostDraft._(
      content: story.kind == StoryContentKind.video
          ? {
              '@type': 'inputStoryContentVideo',
              'video': {'@type': 'inputFileLocal', 'path': mediaPath},
              'added_sticker_file_ids': const [],
              'duration': story.videoDurationSeconds,
              'cover_frame_timestamp': 0.0,
              'is_animation': false,
            }
          : {
              '@type': 'inputStoryContentPhoto',
              'photo': {'@type': 'inputFileLocal', 'path': mediaPath},
              'added_sticker_file_ids': const [],
            },
      fromStory: {
        '@type': 'storyFullId',
        'sender_chat_id': story.senderChatId,
        'story_id': story.storyId,
      },
    );
  }

  final Map<String, dynamic> content;
  final Map<String, dynamic> fromStory;
}
