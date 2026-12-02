import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/chats/domain/chat_invite.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';

/// Result of resolving an invite link: either a preview or an error message.
class InvitePreviewResult {
  const InvitePreviewResult.preview(this.preview) : error = null;
  const InvitePreviewResult.error(this.error) : preview = null;

  final ChatInvitePreview? preview;
  final String? error;
}

abstract class ChatInviteRepository {
  Future<InvitePreviewResult> previewInviteLink(String inviteLink);
  Future<ChatSummary?> joinChatByInviteLink(String inviteLink);
}

class TelegramChatInviteRepository implements ChatInviteRepository {
  TelegramChatInviteRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static ChatInviteRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedChatInviteRepository.instance();
    }
    return _instance ??= TelegramChatInviteRepository._(bridge: bridge);
  }

  static TelegramChatInviteRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<InvitePreviewResult> previewInviteLink(String inviteLink) async {
    final response = await _bridge.request({
      '@type': 'checkChatInviteLink',
      'invite_link': inviteLink,
    });
    if (response['@type'] == 'error') {
      return InvitePreviewResult.error(
        response['message'] as String? ?? 'This invite link is invalid.',
      );
    }
    final preview = parseInviteInfo(response);
    if (preview == null) {
      return const InvitePreviewResult.error('This invite link is invalid.');
    }
    return InvitePreviewResult.preview(preview);
  }

  @override
  Future<ChatSummary?> joinChatByInviteLink(String inviteLink) async {
    final response = await _bridge.request({
      '@type': 'joinChatByInviteLink',
      'invite_link': inviteLink,
    });
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
    return inviteSummaryFromChat(response);
  }
}

class UnsupportedChatInviteRepository implements ChatInviteRepository {
  UnsupportedChatInviteRepository._();

  static UnsupportedChatInviteRepository? _instance;

  static UnsupportedChatInviteRepository instance() {
    return _instance ??= UnsupportedChatInviteRepository._();
  }

  @override
  Future<InvitePreviewResult> previewInviteLink(String inviteLink) async {
    return const InvitePreviewResult.error('Invite links need Telegram.');
  }

  @override
  Future<ChatSummary?> joinChatByInviteLink(String inviteLink) async {
    throw UnsupportedError('Invite links are not available here.');
  }
}
