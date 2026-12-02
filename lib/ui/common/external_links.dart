import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in an external app when its scheme is safe.
///
/// Unknown schemes and launch failures surface a snackbar instead of
/// throwing, so this is safe to call from any tap handler.
Future<void> openExternalLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null ||
      (uri.scheme != 'http' &&
          uri.scheme != 'https' &&
          uri.scheme != 'tg' &&
          uri.scheme != 'tel')) {
    _complain(context, 'This link cannot be opened.');
    return;
  }
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      _complain(context, 'No app can open this link.');
    }
  } catch (_) {
    if (context.mounted) {
      _complain(context, 'This link cannot be opened.');
    }
  }
}

void _complain(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
