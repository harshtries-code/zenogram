import 'dart:async';

import 'package:handy_tdlib/handy_tdlib.dart' as td;
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/calls/domain/call_models.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

abstract class CallsRepository {
  List<DirectCallSession> get currentDirectCalls;
  List<VideoChatSummary> get currentVideoChats;
  Stream<List<DirectCallSession>> watchDirectCalls();
  Stream<List<VideoChatSummary>> watchVideoChats();
  Future<void> refreshVideoChats(Iterable<ChatSummary> chats);
  Future<void> discardCall({
    required int callId,
    required bool isVideo,
  });
  Future<void> createVideoChat({
    required int chatId,
    required String title,
    required bool isRtmpStream,
  });
  Future<VideoChatRtmpCredentials> loadRtmpCredentials(int chatId);
  Future<String> loadInviteLink({
    required int groupCallId,
    required bool canSelfUnmute,
  });
  Future<void> endVideoChat(int groupCallId);
}

class TelegramCallsRepository implements CallsRepository {
  TelegramCallsRepository._({required TdlibBridge bridge}) : _bridge = bridge {
    _updatesSubscription = _bridge.updates.listen(_handleUpdate);
    TelegramServiceLocator.instance.runtime.addListener(_handleRuntimeChanged);
  }

  static CallsRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedCallsRepository.instance();
    }
    return _instance ??= TelegramCallsRepository._(bridge: bridge);
  }

  static TelegramCallsRepository? _instance;

  final TdlibBridge _bridge;
  final StreamController<List<DirectCallSession>> _directCallsController =
      StreamController<List<DirectCallSession>>.broadcast();
  final StreamController<List<VideoChatSummary>> _videoChatsController =
      StreamController<List<VideoChatSummary>>.broadcast();
  final Map<int, DirectCallSession> _directCalls = {};
  final Map<int, VideoChatSummary> _videoChats = {};
  final Map<int, _ChatMeta> _chatMetaById = {};
  final Map<int, int> _chatIdByGroupCallId = {};
  final Map<int, int> _userToPrivateChatId = {};
  StreamSubscription<Map<String, dynamic>>? _updatesSubscription;

  @override
  List<DirectCallSession> get currentDirectCalls {
    final items = _directCalls.values.toList(growable: false)
      ..sort((left, right) => right.callId.compareTo(left.callId));
    return items;
  }

  @override
  List<VideoChatSummary> get currentVideoChats {
    final items = _videoChats.values.toList(growable: false)
      ..sort((left, right) => left.chatTitle.compareTo(right.chatTitle));
    return items;
  }

  @override
  Stream<List<DirectCallSession>> watchDirectCalls() async* {
    yield currentDirectCalls;
    yield* _directCallsController.stream;
  }

  @override
  Stream<List<VideoChatSummary>> watchVideoChats() async* {
    yield currentVideoChats;
    yield* _videoChatsController.stream;
  }

  @override
  Future<void> refreshVideoChats(Iterable<ChatSummary> chats) async {
    final eligibleChats = chats
        .where(
          (chat) =>
              chat.type == TelegramConversationType.group ||
              chat.type == TelegramConversationType.channel,
        )
        .toList(growable: false);

    _cacheChatMeta(eligibleChats);

    final next = <int, VideoChatSummary>{};
    final nextChatIds = <int, int>{};

    for (final chat in eligibleChats) {
      final response = await _bridge.request({
        '@type': 'getChat',
        'chat_id': chat.chatId,
      });
      _throwIfError(response);
      final chatInfo = td.Chat.fromJson(response);
      if (chatInfo.videoChat.groupCallId == 0) {
        continue;
      }

      final groupCallResponse = await _bridge.request({
        '@type': 'getGroupCall',
        'group_call_id': chatInfo.videoChat.groupCallId,
      });
      _throwIfError(groupCallResponse);
      final groupCall = td.GroupCall.fromJson(groupCallResponse);
      next[groupCall.id] = _videoChatSummaryFromTd(
        chatId: chat.chatId,
        chatTitle: chat.title,
        groupCall: groupCall,
      );
      nextChatIds[groupCall.id] = chat.chatId;
    }

    _videoChats
      ..clear()
      ..addAll(next);
    _chatIdByGroupCallId
      ..clear()
      ..addAll(nextChatIds);
    _emitVideoChats();
  }

  @override
  Future<void> discardCall({
    required int callId,
    required bool isVideo,
  }) async {
    final response = await _bridge.request({
      '@type': 'discardCall',
      'call_id': callId,
      'is_disconnected': false,
      'duration': 0,
      'is_video': isVideo,
      'connection_id': 0,
    });
    _throwIfError(response);
  }

  @override
  Future<void> createVideoChat({
    required int chatId,
    required String title,
    required bool isRtmpStream,
  }) async {
    final response = await _bridge.request({
      '@type': 'createVideoChat',
      'chat_id': chatId,
      'title': title.trim(),
      'start_date': 0,
      'is_rtmp_stream': isRtmpStream,
    });
    _throwIfError(response);
  }

  @override
  Future<VideoChatRtmpCredentials> loadRtmpCredentials(int chatId) async {
    final response = await _bridge.request({
      '@type': 'getVideoChatRtmpUrl',
      'chat_id': chatId,
    });
    _throwIfError(response);
    final rtmp = td.RtmpUrl.fromJson(response);
    return VideoChatRtmpCredentials(
      url: rtmp.url,
      streamKey: rtmp.streamKey,
    );
  }

  @override
  Future<String> loadInviteLink({
    required int groupCallId,
    required bool canSelfUnmute,
  }) async {
    final response = await _bridge.request({
      '@type': 'getGroupCallInviteLink',
      'group_call_id': groupCallId,
      'can_self_unmute': canSelfUnmute,
    });
    _throwIfError(response);
    return response['url'] as String? ?? '';
  }

  @override
  Future<void> endVideoChat(int groupCallId) async {
    final response = await _bridge.request({
      '@type': 'endGroupCall',
      'group_call_id': groupCallId,
    });
    _throwIfError(response);
  }

  void _handleUpdate(Map<String, dynamic> update) {
    final type = update['@type'] as String?;
    switch (type) {
      case 'updateCall':
        final call = td.Call.fromJson(update['call']);
        final session = _directCallFromTd(call);
        if (session.isEnded) {
          _directCalls.remove(call.id);
        } else {
          _directCalls[call.id] = session;
        }
        _emitDirectCalls();
        break;
      case 'updateGroupCall':
        final groupCall = td.GroupCall.fromJson(update['group_call']);
        final chatId = _chatIdByGroupCallId[groupCall.id];
        if (chatId == null) {
          return;
        }
        final chatMeta = _chatMetaById[chatId];
        _videoChats[groupCall.id] = _videoChatSummaryFromTd(
          chatId: chatId,
          chatTitle: chatMeta?.title ?? 'Chat',
          groupCall: groupCall,
        );
        _emitVideoChats();
        break;
    }
  }

  DirectCallSession _directCallFromTd(td.Call call) {
    final meta = _chatMetaById[_userToPrivateChatId[call.userId]];
    final state = call.state;
    final stateLabel = switch (state.currentObjectId) {
      'callStatePending' =>
        call.isOutgoing ? 'Ringing' : 'Incoming call',
      'callStateExchangingKeys' => 'Connecting',
      'callStateReady' => 'Media bridge required',
      'callStateHangingUp' => 'Ending',
      'callStateDiscarded' => 'Ended',
      'callStateError' => 'Call error',
      _ => 'Call update',
    };

    return DirectCallSession(
      callId: call.id,
      userId: call.userId,
      title: meta?.title ?? 'User ${call.userId}',
      isOutgoing: call.isOutgoing,
      isVideo: call.isVideo,
      stateLabel: stateLabel,
      canAccept: false,
      isEnded: state.currentObjectId == 'callStateDiscarded' ||
          state.currentObjectId == 'callStateError',
      requiresMediaBridge: true,
      debugInfo: state.currentObjectId == 'callStateReady'
          ? 'TDLib provided call media parameters, but the tgcalls media bridge is not attached in this build.'
          : null,
    );
  }

  VideoChatSummary _videoChatSummaryFromTd({
    required int chatId,
    required String chatTitle,
    required td.GroupCall groupCall,
  }) {
    final title = groupCall.title.isEmpty ? chatTitle : groupCall.title;
    final statusLabel = groupCall.isActive
        ? (groupCall.isRtmpStream ? 'Live stream active' : 'Video chat active')
        : (groupCall.scheduledStartDate > 0 ? 'Scheduled' : 'Ended');

    return VideoChatSummary(
      chatId: chatId,
      chatTitle: chatTitle,
      groupCallId: groupCall.id,
      title: title,
      participantCount: groupCall.participantCount,
      isActive: groupCall.isActive,
      isRtmpStream: groupCall.isRtmpStream,
      isJoined: groupCall.isJoined,
      canBeManaged: groupCall.canBeManaged,
      statusLabel: statusLabel,
    );
  }

  void _cacheChatMeta(Iterable<ChatSummary> chats) {
    for (final chat in chats) {
      _chatMetaById[chat.chatId] = _ChatMeta(title: chat.title);
      if (chat.peerUserId != null) {
        _userToPrivateChatId[chat.peerUserId!] = chat.chatId;
      }
    }
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }

  void _emitDirectCalls() {
    _directCallsController.add(currentDirectCalls);
  }

  void _emitVideoChats() {
    _videoChatsController.add(currentVideoChats);
  }

  void dispose() {
    TelegramServiceLocator.instance.runtime.removeListener(_handleRuntimeChanged);
    _updatesSubscription?.cancel();
    _directCallsController.close();
    _videoChatsController.close();
  }

  void _handleRuntimeChanged() {
    _directCalls.clear();
    _videoChats.clear();
    _chatMetaById.clear();
    _chatIdByGroupCallId.clear();
    _userToPrivateChatId.clear();
    _emitDirectCalls();
    _emitVideoChats();
  }
}

class UnsupportedCallsRepository implements CallsRepository {
  UnsupportedCallsRepository._();

  factory UnsupportedCallsRepository.instance() {
    return _instance ??= UnsupportedCallsRepository._();
  }

  static UnsupportedCallsRepository? _instance;

  @override
  List<DirectCallSession> get currentDirectCalls => const [];

  @override
  List<VideoChatSummary> get currentVideoChats => const [];

  @override
  Future<void> createVideoChat({
    required int chatId,
    required String title,
    required bool isRtmpStream,
  }) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Future<void> discardCall({
    required int callId,
    required bool isVideo,
  }) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Future<VideoChatRtmpCredentials> loadRtmpCredentials(int chatId) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Future<String> loadInviteLink({
    required int groupCallId,
    required bool canSelfUnmute,
  }) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Future<void> endVideoChat(int groupCallId) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Future<void> refreshVideoChats(Iterable<ChatSummary> chats) async {
    throw UnsupportedError('Calls are not available on this platform.');
  }

  @override
  Stream<List<DirectCallSession>> watchDirectCalls() => const Stream.empty();

  @override
  Stream<List<VideoChatSummary>> watchVideoChats() => const Stream.empty();
}

class _ChatMeta {
  const _ChatMeta({
    required this.title,
  });

  final String title;
}
