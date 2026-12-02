import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/telegram/telegram_app_config.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/stories/application/stories_controller.dart';
import 'package:zenogram/features/stories/data/stories_repository.dart';
import 'package:zenogram/features/stories/domain/story_models.dart';
import 'package:zenogram/features/stories/domain/story_privacy.dart';

void main() {
  StoriesController controllerWith(_FakeStoriesRepository stories) {
    return StoriesController(
      authController: AuthController(
        telegramClient: _UnusedClient(),
        appConfig: const TelegramAppConfig(
          apiId: null,
          apiHash: '',
          useTestDc: false,
        ),
      ),
      chatRepository: _UnusedChats(),
      storiesRepository: stories,
    );
  }

  group('StoriesController.updateArchivedStoryPrivacy', () {
    const story = StoryDetail(
      senderChatId: 11,
      storyId: 22,
      senderTitle: 'Me',
      date: 0,
      kind: StoryContentKind.photo,
      caption: '',
    );

    test('sends the chosen privacy', () async {
      final stories = _FakeStoriesRepository();
      final controller = controllerWith(stories);

      final updated = await controller.updateArchivedStoryPrivacy(
        story,
        StoryPrivacy.closeFriends,
      );

      expect(updated, isTrue);
      expect(stories.privacySets.single.storyId, 22);
      expect(stories.privacySets.single.privacy, StoryPrivacy.closeFriends);
      expect(controller.archiveError, isNull);

      controller.dispose();
    });

    test('reports failures', () async {
      final stories = _FakeStoriesRepository()..failNext = true;
      final controller = controllerWith(stories);

      final updated = await controller.updateArchivedStoryPrivacy(
        story,
        StoryPrivacy.everyone,
      );

      expect(updated, isFalse);
      expect(controller.archiveError, contains('denied'));

      controller.dispose();
    });
  });

  group('StoriesController.editArchivedStoryCaption', () {
    const story = StoryDetail(
      senderChatId: 11,
      storyId: 22,
      senderTitle: 'Me',
      date: 0,
      kind: StoryContentKind.photo,
      caption: 'old',
    );

    test('sends trimmed captions', () async {
      final stories = _FakeStoriesRepository();
      final controller = controllerWith(stories);

      final updated = await controller.editArchivedStoryCaption(
        story,
        '  new caption  ',
      );

      expect(updated, isTrue);
      expect(stories.captionEdits.single.storyId, 22);
      expect(stories.captionEdits.single.caption, 'new caption');
      expect(controller.archiveError, isNull);

      controller.dispose();
    });

    test('reports failures', () async {
      final stories = _FakeStoriesRepository()..failNext = true;
      final controller = controllerWith(stories);

      final updated = await controller.editArchivedStoryCaption(story, 'x');

      expect(updated, isFalse);
      expect(controller.archiveError, contains('denied'));

      controller.dispose();
    });
  });

  group('StoriesController.setArchivedStoryPostedToChatPage', () {
    const story = StoryDetail(
      senderChatId: 11,
      storyId: 22,
      senderTitle: 'Me',
      date: 0,
      kind: StoryContentKind.photo,
      caption: '',
    );

    test('toggles chat page visibility', () async {
      final stories = _FakeStoriesRepository();
      final controller = controllerWith(stories);

      final updated = await controller.setArchivedStoryPostedToChatPage(
        story,
        true,
      );

      expect(updated, isTrue);
      expect(stories.pageToggles.single.storyId, 22);
      expect(stories.pageToggles.single.posted, isTrue);
      expect(controller.archiveError, isNull);

      controller.dispose();
    });

    test('reports failures', () async {
      final stories = _FakeStoriesRepository()..failNext = true;
      final controller = controllerWith(stories);

      final updated = await controller.setArchivedStoryPostedToChatPage(
        story,
        true,
      );

      expect(updated, isFalse);
      expect(controller.archiveError, contains('denied'));

      controller.dispose();
    });
  });
}

class _FakeStoriesRepository implements StoriesRepository {
  final privacySets = <({int storyId, StoryPrivacy privacy})>[];
  final captionEdits = <({int storyId, String caption})>[];
  final pageToggles = <({int storyId, bool posted})>[];
  bool failNext = false;

  @override
  Future<void> setStoryPrivacy({
    required int storyId,
    required StoryPrivacy privacy,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('privacy denied');
    }
    privacySets.add((storyId: storyId, privacy: privacy));
  }

  @override
  Future<void> editStoryCaption({
    required int senderChatId,
    required int storyId,
    required String caption,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('edit denied');
    }
    captionEdits.add((storyId: storyId, caption: caption));
  }

  @override
  Future<void> setStoryPostedToChatPage({
    required int senderChatId,
    required int storyId,
    required bool posted,
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('toggle denied');
    }
    pageToggles.add((storyId: storyId, posted: posted));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedChats implements ChatRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedClient implements TelegramClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
