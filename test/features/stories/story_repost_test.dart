import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_repost.dart';

void main() {
  const photo = StoryDetail(
    senderChatId: 11,
    storyId: 22,
    senderTitle: 'Ada',
    date: 0,
    kind: StoryContentKind.photo,
    caption: '',
    mediaFileId: 1,
    mediaPath: '/tmp/story.jpg',
  );

  const video = StoryDetail(
    senderChatId: 11,
    storyId: 23,
    senderTitle: 'Ada',
    date: 0,
    kind: StoryContentKind.video,
    caption: '',
    mediaFileId: 2,
    mediaPath: '/tmp/story.mp4',
    videoDurationSeconds: 9,
  );

  group('StoryRepostDraft.fromStory', () {
    test('builds photo content with attribution', () {
      final draft = StoryRepostDraft.fromStory(photo);
      expect(draft.content['@type'], 'inputStoryContentPhoto');
      expect(
        (draft.content['photo'] as Map<String, dynamic>)['path'],
        '/tmp/story.jpg',
      );
      expect(draft.fromStory['@type'], 'storyFullId');
      expect(draft.fromStory['sender_chat_id'], 11);
      expect(draft.fromStory['story_id'], 22);
    });

    test('builds video content with duration', () {
      final draft = StoryRepostDraft.fromStory(video);
      expect(draft.content['@type'], 'inputStoryContentVideo');
      expect(draft.content['duration'], 9);
    });

    test('rejects unrepostable stories', () {
      expect(
        () => StoryRepostDraft.fromStory(
          const StoryDetail(
            senderChatId: 11,
            storyId: 22,
            senderTitle: 'Ada',
            date: 0,
            kind: StoryContentKind.unsupported,
            caption: '',
          ),
        ),
        throwsStateError,
      );
      expect(
        () => StoryRepostDraft.fromStory(
          const StoryDetail(
            senderChatId: 11,
            storyId: 22,
            senderTitle: 'Ada',
            date: 0,
            kind: StoryContentKind.photo,
            caption: '',
          ),
        ),
        throwsStateError,
      );
      expect(
        () => StoryRepostDraft.fromStory(
          const StoryDetail(
            senderChatId: 11,
            storyId: 23,
            senderTitle: 'Ada',
            date: 0,
            kind: StoryContentKind.video,
            caption: '',
            mediaPath: '/tmp/story.mp4',
          ),
        ),
        throwsStateError,
      );
    });
  });
}
