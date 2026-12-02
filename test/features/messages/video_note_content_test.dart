import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/video_note_content.dart';

void main() {
  group('parseVideoNote', () {
    test('extracts file id, completed path, and duration', () {
      final content = parseVideoNote({
        'video_note': {
          'duration': 12,
          'length': 384,
          'video': {
            'id': 55,
            'local': {
              'is_downloading_completed': true,
              'path': '/tmp/note.mp4',
            },
          },
        },
      });

      expect(content.fileId, 55);
      expect(content.localPath, '/tmp/note.mp4');
      expect(content.durationSeconds, 12);
    });

    test('omits the path until the download completes', () {
      final content = parseVideoNote({
        'video_note': {
          'duration': 7,
          'video': {
            'id': 56,
            'local': {
              'is_downloading_completed': false,
              'path': '/tmp/partial.mp4',
            },
          },
        },
      });

      expect(content.fileId, 56);
      expect(content.localPath, isNull);
      expect(content.durationSeconds, 7);
    });

    test('tolerates missing blocks', () {
      final empty = parseVideoNote(null);
      expect(empty.fileId, isNull);
      expect(empty.localPath, isNull);
      expect(empty.durationSeconds, isNull);

      final bare = parseVideoNote(<String, dynamic>{
        'video_note': <String, dynamic>{},
      });
      expect(bare.fileId, isNull);
      expect(bare.localPath, isNull);
    });
  });
}
