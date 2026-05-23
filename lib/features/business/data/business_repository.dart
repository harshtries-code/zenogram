import 'package:handy_tdlib/handy_tdlib.dart' as td;
import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/business/domain/business_models.dart';

abstract class BusinessRepository {
  Future<BusinessOverview> loadOverview();
  Future<BusinessChatLinkSummary> createChatLink({
    required String title,
    required String draftText,
  });
  Future<void> deleteChatLink(String link);
}

class TelegramBusinessRepository implements BusinessRepository {
  TelegramBusinessRepository._(this._bridge);

  static BusinessRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedBusinessRepository.instance();
    }
    return _instance ??= TelegramBusinessRepository._(bridge);
  }

  static TelegramBusinessRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<BusinessOverview> loadOverview() async {
    final featuresResponse = await _bridge.request({
      '@type': 'getBusinessFeatures',
      'source': null,
    });
    _throwIfError(featuresResponse);
    final features = td.BusinessFeatures.fromJson(featuresResponse).features
        .map(_featureItemFromTd)
        .toList(growable: false);

    final linksResponse = await _bridge.request({
      '@type': 'getBusinessChatLinks',
    });
    _throwIfError(linksResponse);
    final chatLinks = (linksResponse['links'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((raw) => _chatLinkFromTd(td.BusinessChatLink.fromJson(raw)))
        .toList(growable: false);

    BusinessConnectedBotSummary? connectedBot;
    final botResponse = await _bridge.request({
      '@type': 'getBusinessConnectedBot',
    });
    if (!_is404(botResponse)) {
      _throwIfError(botResponse);
      connectedBot = _connectedBotFromTd(td.BusinessConnectedBot.fromJson(botResponse));
    }

    return BusinessOverview(
      features: features,
      chatLinks: chatLinks,
      connectedBot: connectedBot,
    );
  }

  @override
  Future<BusinessChatLinkSummary> createChatLink({
    required String title,
    required String draftText,
  }) async {
    final response = await _bridge.request({
      '@type': 'createBusinessChatLink',
      'link_info': {
        '@type': 'inputBusinessChatLink',
        'title': title.trim(),
        'text': {
          '@type': 'formattedText',
          'text': draftText.trim(),
        },
      },
    });
    _throwIfError(response);
    return _chatLinkFromTd(td.BusinessChatLink.fromJson(response));
  }

  @override
  Future<void> deleteChatLink(String link) async {
    final response = await _bridge.request({
      '@type': 'deleteBusinessChatLink',
      'link': link,
    });
    _throwIfError(response);
  }

  BusinessFeatureItem _featureItemFromTd(td.BusinessFeature feature) {
    final objectId = feature.currentObjectId;
    return BusinessFeatureItem(
      id: objectId,
      title: switch (objectId) {
        'businessFeatureLocation' => 'Location',
        'businessFeatureOpeningHours' => 'Opening Hours',
        'businessFeatureQuickReplies' => 'Quick Replies',
        'businessFeatureGreetingMessage' => 'Greeting Message',
        'businessFeatureAwayMessage' => 'Away Message',
        'businessFeatureAccountLinks' => 'Account Links',
        'businessFeatureStartPage' => 'Start Page',
        'businessFeatureBots' => 'Business Bot',
        'businessFeatureEmojiStatus' => 'Emoji Status',
        'businessFeatureChatFolderTags' => 'Folder Tags',
        'businessFeatureUpgradedStories' => 'Upgraded Stories',
        _ => objectId,
      },
    );
  }

  BusinessChatLinkSummary _chatLinkFromTd(td.BusinessChatLink link) {
    return BusinessChatLinkSummary(
      link: link.link,
      title: link.title,
      draftText: link.text.text,
      viewCount: link.viewCount,
    );
  }

  BusinessConnectedBotSummary _connectedBotFromTd(td.BusinessConnectedBot bot) {
    return BusinessConnectedBotSummary(
      botUserId: bot.botUserId,
      canReply: bot.canReply,
      recipientsLabel: _recipientsLabel(bot.recipients),
    );
  }

  String _recipientsLabel(td.BusinessRecipients recipients) {
    final parts = <String>[];
    if (recipients.selectExistingChats) {
      parts.add('existing chats');
    }
    if (recipients.selectNewChats) {
      parts.add('new chats');
    }
    if (recipients.selectContacts) {
      parts.add('contacts');
    }
    if (recipients.selectNonContacts) {
      parts.add('non-contacts');
    }
    if (recipients.chatIds.isNotEmpty) {
      parts.add('${recipients.chatIds.length} selected chats');
    }
    if (parts.isEmpty) {
      return 'Custom audience';
    }
    final label = parts.join(', ');
    return recipients.excludeSelected ? 'Everyone except $label' : label;
  }

  bool _is404(Map<String, dynamic> response) {
    return response['@type'] == 'error' && response['code'] == 404;
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedBusinessRepository implements BusinessRepository {
  UnsupportedBusinessRepository._();

  factory UnsupportedBusinessRepository.instance() {
    return _instance ??= UnsupportedBusinessRepository._();
  }

  static UnsupportedBusinessRepository? _instance;

  @override
  Future<BusinessChatLinkSummary> createChatLink({
    required String title,
    required String draftText,
  }) async {
    throw UnsupportedError('Business features are not available here.');
  }

  @override
  Future<void> deleteChatLink(String link) async {
    throw UnsupportedError('Business features are not available here.');
  }

  @override
  Future<BusinessOverview> loadOverview() async {
    throw UnsupportedError('Business features are not available here.');
  }
}
