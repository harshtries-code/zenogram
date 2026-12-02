import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/playback/application/voice_playback_controller.dart';
import 'package:zenogram/features/playback/data/audio_player_port.dart';

class FakeAudioPort implements AudioPlayerPort {
  final positionSubject = StreamController<Duration>.broadcast();
  final playingSubject = StreamController<bool>.broadcast();
  final completedSubject = StreamController<void>.broadcast();

  String? source;
  int plays = 0;
  int pauses = 0;
  int stops = 0;
  bool disposed = false;

  @override
  Stream<Duration> get positionStream => positionSubject.stream;

  @override
  Stream<bool> get playingStream => playingSubject.stream;

  @override
  Stream<void> get completedStream => completedSubject.stream;

  @override
  Future<void> setSource(String filePath) async {
    source = filePath;
  }

  void _emitPlaying(bool playing) {
    // A disposed player's sinks go quiet instead of throwing, mirroring
    // the UI layer containing real port errors after teardown.
    if (!playingSubject.isClosed) {
      playingSubject.add(playing);
    }
  }

  @override
  Future<void> play() async {
    plays += 1;
    _emitPlaying(true);
  }

  @override
  Future<void> pause() async {
    pauses += 1;
    _emitPlaying(false);
  }

  @override
  Future<void> stop() async {
    stops += 1;
    _emitPlaying(false);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await positionSubject.close();
    await playingSubject.close();
    await completedSubject.close();
  }
}

class GatedAudioPort extends FakeAudioPort {
  final gate = Completer<void>();

  @override
  Future<void> setSource(String filePath) async {
    await gate.future;
    await super.setSource(filePath);
  }
}

Future<void> pumpEventQueue() => Future<void>.delayed(Duration.zero);

void main() {
  group('VoicePlaybackController', () {
    test('toggles play and pause for the same message', () async {
      final port = FakeAudioPort();
      final controller = VoicePlaybackController(port: port);

      await controller.toggle(
        messageId: 7,
        filePath: '/tmp/voice.oga',
        duration: const Duration(seconds: 10),
      );
      await pumpEventQueue();
      expect(port.source, '/tmp/voice.oga');
      expect(controller.playingMessageId, 7);
      expect(controller.isPlayingMessage(7), isTrue);

      await controller.toggle(
        messageId: 7,
        filePath: '/tmp/voice.oga',
        duration: const Duration(seconds: 10),
      );
      await pumpEventQueue();
      expect(port.pauses, 1);
      expect(controller.isPlayingMessage(7), isFalse);

      controller.dispose();
    });

    test('switching messages stops the previous one', () async {
      final port = FakeAudioPort();
      final controller = VoicePlaybackController(port: port);

      await controller.toggle(
        messageId: 7,
        filePath: '/tmp/a.oga',
        duration: const Duration(seconds: 10),
      );
      await controller.toggle(
        messageId: 9,
        filePath: '/tmp/b.oga',
        duration: const Duration(seconds: 5),
      );
      await pumpEventQueue();

      expect(port.stops, 1);
      expect(port.source, '/tmp/b.oga');
      expect(controller.playingMessageId, 9);
      expect(controller.progressFor(7), 0);

      controller.dispose();
    });

    test('in-flight playback survives dispose without notifying', () async {
      final port = GatedAudioPort();
      final controller = VoicePlaybackController(port: port);
      var notifications = 0;
      controller.addListener(() => notifications += 1);

      final pending = controller.toggle(
        messageId: 7,
        filePath: '/tmp/a.oga',
        duration: const Duration(seconds: 5),
      );
      await pumpEventQueue();
      controller.dispose();
      final frozen = notifications;
      port.gate.complete();
      await expectLater(pending, completes);
      await pumpEventQueue();

      expect(notifications, frozen);
    });

    test('tracks progress and resets on completion', () async {
      final port = FakeAudioPort();
      final controller = VoicePlaybackController(port: port);

      await controller.toggle(
        messageId: 7,
        filePath: '/tmp/a.oga',
        duration: const Duration(seconds: 10),
      );
      port.positionSubject.add(const Duration(seconds: 5));
      await pumpEventQueue();
      expect(controller.progressFor(7), 0.5);

      port.completedSubject.add(null);
      await pumpEventQueue();
      expect(controller.playingMessageId, isNull);
      expect(controller.progressFor(7), 0);

      controller.dispose();
    });
  });
}
