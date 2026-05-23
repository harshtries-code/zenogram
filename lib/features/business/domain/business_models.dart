import 'package:flutter/foundation.dart';

@immutable
class BusinessFeatureItem {
  const BusinessFeatureItem({
    required this.id,
    required this.title,
  });

  final String id;
  final String title;
}

@immutable
class BusinessConnectedBotSummary {
  const BusinessConnectedBotSummary({
    required this.botUserId,
    required this.canReply,
    required this.recipientsLabel,
  });

  final int botUserId;
  final bool canReply;
  final String recipientsLabel;
}

@immutable
class BusinessChatLinkSummary {
  const BusinessChatLinkSummary({
    required this.link,
    required this.title,
    required this.draftText,
    required this.viewCount,
  });

  final String link;
  final String title;
  final String draftText;
  final int viewCount;
}

@immutable
class BusinessOverview {
  const BusinessOverview({
    required this.features,
    required this.chatLinks,
    this.connectedBot,
  });

  final List<BusinessFeatureItem> features;
  final List<BusinessChatLinkSummary> chatLinks;
  final BusinessConnectedBotSummary? connectedBot;
}
