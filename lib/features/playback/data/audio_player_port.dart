import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Minimal audio abstraction so playback logic is unit-testable.
abstract class AudioPlayerPort {
  Stream<Duration> get positionStream;
  Stream<bool> get playingStream;
  Stream<void> get completedStream;

  Future<void> setSource(String filePath);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> dispose();
}

class JustAudioPort implements AudioPlayerPort {
  JustAudioPort([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<bool> get playingStream =>
      _player.playerStateStream.map((state) => state.playing).distinct();

  @override
  Stream<void> get completedStream => _player.playerStateStream
      .where((state) => state.processingState == ProcessingState.completed)
      .map((_) {});

  @override
  Future<void> setSource(String filePath) => _player.setFilePath(filePath);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
