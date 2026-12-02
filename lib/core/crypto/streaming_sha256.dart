import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Collects the single [Digest] produced by a chunked hash conversion.
class DigestCollector implements ChunkedConversionSink<Digest> {
  Digest? value;

  @override
  void add(Digest chunk) {
    value = chunk;
  }

  void addSlice(Digest chunk, int start, int end, bool isLast) {
    value = chunk;
  }

  @override
  void close() {}
}

/// Streams [file] through SHA-256 without loading it into memory and
/// returns the lowercase hex digest.
Future<String> sha256HexOfFile(File file) async {
  final collector = DigestCollector();
  final sink = sha256.startChunkedConversion(collector);
  await for (final block in file.openRead()) {
    sink.add(block);
  }
  sink.close();
  final digest = collector.value;
  if (digest == null) {
    throw StateError('Hashing produced no digest for ${file.path}.');
  }
  return digest.toString();
}
