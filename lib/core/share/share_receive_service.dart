import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One file staged by the Android share receiver.
@immutable
class SharedFile {
  const SharedFile({required this.path, required this.name});

  final String path;
  final String name;
}

/// Drains files shared from other apps into the vault.
///
/// The Android activity stages every share into its cache directory and
/// exposes the batch over the `zenogram/share` channel; each drain
/// consumes the pending batch exactly once.
class ShareReceiveService {
  ShareReceiveService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('zenogram/share');

  final MethodChannel _channel;

  Future<List<SharedFile>> drainSharedFiles() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('getSharedFiles');
      return parseSharedFiles(raw);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }
}

/// Parses the channel payload into share entries, skipping malformed rows.
List<SharedFile> parseSharedFiles(Object? raw) {
  if (raw is! List) {
    return const [];
  }
  final files = <SharedFile>[];
  for (final entry in raw) {
    if (entry is! Map) {
      continue;
    }
    final path = entry['path'] as String?;
    final name = entry['name'] as String?;
    if (path == null || path.isEmpty || name == null || name.isEmpty) {
      continue;
    }
    files.add(SharedFile(path: path, name: name));
  }
  return files;
}
