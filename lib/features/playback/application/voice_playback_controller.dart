import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zenogram/features/playback/data/audio_player_port.dart';

/// Plays one voice/audio message at a time and exposes its progress.
class VoicePlaybackController extends ChangeNotifier {
  VoicePlaybackController({required AudioPlayerPort port}) : _port = port {
    _positionSubscription = _port.positionStream.listen((position) {
      _position = position;
      notifyListeners();
    });
    _playingSubscription = _port.playingStream.listen((playing) {
      _playing = playing;
      notifyListeners();
    });
    _completedSubscription = _port.completedStream.listen((_) {
      _playingMessageId = null;
      _position = Duration.zero;
      notifyListeners();
    });
  }

  final AudioPlayerPort _port;
  late final StreamSubscription<Duration> _positionSubscription;
  late final StreamSubscription<bool> _playingSubscription;
  late final StreamSubscription<void> _completedSubscription;

  int? _playingMessageId;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _disposed = false;

  int? get playingMessageId => _playingMessageId;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _playing;

  double progressFor(int messageId) {
    if (_playingMessageId != messageId || _duration.inMilliseconds <= 0) {
      return 0;
    }
    return (_position.inMilliseconds / _duration.inMilliseconds).clamp(0, 1);
  }

  bool isPlayingMessage(int messageId) {
    return _playing && _playingMessageId == messageId;
  }

  Future<void> toggle({
    required int messageId,
    required String filePath,
    required Duration duration,
  }) async {
    if (_playingMessageId == messageId) {
      if (_playing) {
        await _port.pause();
      } else {
        await _port.play();
      }
      return;
    }

    if (_playingMessageId != null) {
      await _port.stop();
    }
    await _port.setSource(filePath);
    _playingMessageId = messageId;
    _duration = duration;
    _position = Duration.zero;
    notifyListeners();
    await _port.play();
  }

  Future<void> stop() async {
    _playingMessageId = null;
    _position = Duration.zero;
    notifyListeners();
    try {
      await _port.stop();
    } catch (_) {
      // Already stopped or torn down (account switch); state above is
      // the source of truth and is already reset.
    }
  }

  @override
  void notifyListeners() {
    // In-flight port callbacks outlive screen pops; dropping their
    // notifications beats crashing on a disposed controller.
    if (_disposed) {
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _positionSubscription.cancel();
    _playingSubscription.cancel();
    _completedSubscription.cancel();
    unawaited(_port.dispose().then((_) {}, onError: (_) {}));
    super.dispose();
  }
}
