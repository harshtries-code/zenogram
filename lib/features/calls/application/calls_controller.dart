import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/calls/data/calls_repository.dart';
import 'package:zenogram/features/calls/domain/call_models.dart';
import 'package:zenogram/features/chats/data/chat_repository.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

enum CallsStatus {
  bootstrapping,
  signedOut,
  unsupported,
  loading,
  ready,
  error,
}

class CallsController extends ChangeNotifier {
  CallsController({
    required AuthController authController,
    required ChatRepository chatRepository,
    required CallsRepository callsRepository,
  })  : _authController = authController,
        _chatRepository = chatRepository,
        _callsRepository = callsRepository;

  factory CallsController.instance() {
    return _instance ??= CallsController(
      authController: AuthController.instance(),
      chatRepository: TelegramChatRepository.instance(),
      callsRepository: TelegramCallsRepository.instance(),
    );
  }

  static CallsController? _instance;

  final AuthController _authController;
  final ChatRepository _chatRepository;
  final CallsRepository _callsRepository;

  StreamSubscription<List<DirectCallSession>>? _directCallsSubscription;
  StreamSubscription<List<VideoChatSummary>>? _videoChatsSubscription;
  StreamSubscription<List<ChatSummary>>? _chatsSubscription;
  List<DirectCallSession> _directCalls = const [];
  List<VideoChatSummary> _videoChats = const [];
  List<ChatSummary> _allChats = const [];
  CallsStatus _status = CallsStatus.bootstrapping;
  String? _errorMessage;
  bool _busy = false;
  bool _initialized = false;

  CallsStatus get status => _status;
  List<DirectCallSession> get directCalls => _directCalls;
  List<VideoChatSummary> get videoChats => _videoChats;
  List<ChatSummary> get eligibleChats => _allChats
      .where(
        (chat) =>
            chat.type == TelegramConversationType.group ||
            chat.type == TelegramConversationType.channel,
      )
      .toList(growable: false);
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _allChats = _chatRepository.currentChats;
    _directCalls = _callsRepository.currentDirectCalls;
    _videoChats = _callsRepository.currentVideoChats;
    _authController.addListener(_handleAuthChanged);
    _directCallsSubscription = _callsRepository.watchDirectCalls().listen(
      (calls) {
        _directCalls = calls;
        notifyListeners();
      },
    );
    _videoChatsSubscription = _callsRepository.watchVideoChats().listen(
      (videoChats) {
        _videoChats = videoChats;
        notifyListeners();
      },
    );
    _chatsSubscription = _chatRepository.watchChats().listen(
      (chats) {
        _allChats = chats;
        if (_authController.stage == ZenogramAuthStage.authenticated) {
          unawaited(refresh());
        } else {
          notifyListeners();
        }
      },
    );
    _initialized = true;
    await refresh();
  }

  Future<void> refresh() async {
    switch (_authController.stage) {
      case ZenogramAuthStage.configurationMissing:
      case ZenogramAuthStage.unsupportedPlatform:
        _status = CallsStatus.unsupported;
        notifyListeners();
        return;
      case ZenogramAuthStage.bootstrapping:
        _status = CallsStatus.bootstrapping;
        notifyListeners();
        return;
      case ZenogramAuthStage.loggedOut:
      case ZenogramAuthStage.awaitingPhoneNumber:
      case ZenogramAuthStage.awaitingCode:
      case ZenogramAuthStage.awaitingPassword:
        _status = CallsStatus.signedOut;
        _videoChats = const [];
        _directCalls = const [];
        notifyListeners();
        return;
      case ZenogramAuthStage.authenticated:
        _status = CallsStatus.loading;
        _errorMessage = null;
        notifyListeners();
        try {
          await _callsRepository.refreshVideoChats(_allChats);
          _videoChats = _callsRepository.currentVideoChats;
          _directCalls = _callsRepository.currentDirectCalls;
          _status = CallsStatus.ready;
        } catch (error) {
          _errorMessage = error.toString();
          _status = CallsStatus.error;
        }
        notifyListeners();
        return;
    }
  }

  Future<void> discardCall(DirectCallSession call) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _callsRepository.discardCall(
        callId: call.callId,
        isVideo: call.isVideo,
      );
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> createVideoChat({
    required int chatId,
    required String title,
    required bool isRtmpStream,
  }) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _callsRepository.createVideoChat(
        chatId: chatId,
        title: title,
        isRtmpStream: isRtmpStream,
      );
      await refresh();
    } catch (error) {
      _errorMessage = error.toString();
      notifyListeners();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<VideoChatRtmpCredentials> loadRtmpCredentials(int chatId) {
    return _callsRepository.loadRtmpCredentials(chatId);
  }

  Future<String> loadInviteLink({
    required int groupCallId,
    required bool canSelfUnmute,
  }) {
    return _callsRepository.loadInviteLink(
      groupCallId: groupCallId,
      canSelfUnmute: canSelfUnmute,
    );
  }

  Future<void> endVideoChat(VideoChatSummary summary) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _callsRepository.endVideoChat(summary.groupCallId);
      await refresh();
    } catch (error) {
      _errorMessage = error.toString();
      notifyListeners();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authController.removeListener(_handleAuthChanged);
    _directCallsSubscription?.cancel();
    _videoChatsSubscription?.cancel();
    _chatsSubscription?.cancel();
    super.dispose();
  }

  void _handleAuthChanged() {
    unawaited(refresh());
  }
}
