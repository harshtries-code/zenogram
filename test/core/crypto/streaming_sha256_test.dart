import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/crypto/streaming_sha256.dart';

void main() {
  group('streaming_sha256', () {
    test('DigestCollector captures the conversion digest', () {
      final collector = DigestCollector();
      final sink = sha256.startChunkedConversion(collector);
      sink.add(utf8.encode('hello '));
      sink.add(utf8.encode('world'));
      sink.close();

      expect(
        collector.value.toString(),
        sha256.convert(utf8.encode('hello world')).toString(),
      );
    });

    test('sha256HexOfFile matches one-shot hashing', () async {
      final directory = await Directory.systemTemp.createTemp(
        'zenogram_hash_test',
      );
      try {
        final file = File('${directory.path}/sample.bin');
        final bytes = List<int>.generate(300000, (index) => index % 251);
        await file.writeAsBytes(bytes);

        expect(await sha256HexOfFile(file), sha256.convert(bytes).toString());
      } finally {
        await directory.delete(recursive: true);
      }
    });

    test('sha256HexOfFile detects modified bytes', () async {
      final directory = await Directory.systemTemp.createTemp(
        'zenogram_hash_test',
      );
      try {
        final file = File('${directory.path}/sample.bin');
        await file.writeAsBytes([1, 2, 3, 4]);

        final before = await sha256HexOfFile(file);
        await file.writeAsBytes([1, 2, 3, 5]);
        final after = await sha256HexOfFile(file);

        expect(before, isNot(equals(after)));
      } finally {
        await directory.delete(recursive: true);
      }
    });
  });
}
