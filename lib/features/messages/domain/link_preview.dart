import 'package:flutter/foundation.dart';

/// A website preview attached to a text message.
@immutable
class LinkPreviewData {
  const LinkPreviewData({
    required this.url,
    required this.displayUrl,
    required this.siteName,
    required this.title,
    required this.description,
  });

  final String url;
  final String displayUrl;
  final String siteName;
  final String title;
  final String description;

  bool get hasBody =>
      siteName.isNotEmpty || title.isNotEmpty || description.isNotEmpty;
}

/// Extracts the link preview from a TDLib message content object.
///
/// Returns null for non-text content and for previews without a URL.
LinkPreviewData? parseLinkPreview(Map<String, dynamic>? content) {
  if ((content?['@type'] as String?) != 'messageText') {
    return null;
  }
  final preview = content?['link_preview'] as Map<String, dynamic>?;
  if (preview == null) {
    return null;
  }
  final url = (preview['url'] as String?)?.trim() ?? '';
  if (url.isEmpty) {
    return null;
  }
  String textOf(Object? value) => (value as String?)?.trim() ?? '';
  final description =
      (preview['description'] as Map<String, dynamic>?)?['text'];
  return LinkPreviewData(
    url: url,
    displayUrl: textOf(preview['display_url']),
    siteName: textOf(preview['site_name']),
    title: textOf(preview['title']),
    description: textOf(description),
  );
}
