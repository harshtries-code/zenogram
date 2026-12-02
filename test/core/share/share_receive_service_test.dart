import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/share/share_receive_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseSharedFiles', () {
    test('parses well-formed entries', () {
      final files = parseSharedFiles([
        {'path': '/cache/a.jpg', 'name': 'a.jpg'},
        {'path': '/cache/b.mp4', 'name': 'b.mp4'},
      ]);

      expect(files.length, 2);
      expect(files.first.path, '/cache/a.jpg');
      expect(files.last.name, 'b.mp4');
    });

    test('skips malformed rows and payloads', () {
      expect(parseSharedFiles(null), isEmpty);
      expect(parseSharedFiles('nope'), isEmpty);
      expect(
        parseSharedFiles([
          {'path': '', 'name': 'empty.jpg'},
          {'path': '/cache/x.jpg'},
          {'name': 'noname'},
          'not-a-map',
          42,
        ]),
        isEmpty,
      );
    });
  });

  group('ShareReceiveService', () {
    const channel = MethodChannel('zenogram/share-test');

    test('drains the channel payload', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'getSharedFiles');
            return [
              {'path': '/cache/a.jpg', 'name': 'a.jpg'},
            ];
          });

      final service = ShareReceiveService(channel: channel);
      final files = await service.drainSharedFiles();

      expect(files.length, 1);
      expect(files.single.name, 'a.jpg');
    });

    test('returns empty when the plugin is missing', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);

      final service = ShareReceiveService(
        channel: const MethodChannel('zenogram/share-missing'),
      );
      expect(await service.drainSharedFiles(), isEmpty);
    });
  });
}
