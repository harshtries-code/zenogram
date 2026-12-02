import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/messages/domain/attachment_content.dart';

void main() {
  group('attachmentContentJson', () {
    test('builds music content with caption', () {
      final content = attachmentContentJson(
        filePath: '/tmp/song.mp3',
        kind: AttachmentSendKind.music,
        caption: 'favourite',
      );
      expect(content['@type'], 'inputMessageAudio');
      expect(
        (content['audio'] as Map<String, dynamic>)['path'],
        '/tmp/song.mp3',
      );
      expect(
        ((content['caption'] as Map<String, dynamic>)['text']),
        'favourite',
      );
    });

    test('keeps existing kinds intact', () {
      expect(
        attachmentContentJson(
          filePath: '/tmp/a.jpg',
          kind: AttachmentSendKind.image,
        )['@type'],
        'inputMessagePhoto',
      );
      expect(
        attachmentContentJson(
          filePath: '/tmp/a.mp4',
          kind: AttachmentSendKind.video,
        )['@type'],
        'inputMessageVideo',
      );
      expect(
        attachmentContentJson(
          filePath: '/tmp/a.pdf',
          kind: AttachmentSendKind.document,
        )['@type'],
        'inputMessageDocument',
      );
    });

    test('rejects poll and contact kinds', () {
      expect(
        () => attachmentContentJson(
          filePath: '/tmp/a',
          kind: AttachmentSendKind.poll,
        ),
        throwsStateError,
      );
      expect(
        () => attachmentContentJson(
          filePath: '/tmp/a',
          kind: AttachmentSendKind.contact,
        ),
        throwsStateError,
      );
    });
  });

  group('contactContentJson', () {
    test('builds contact content with trimmed fields', () {
      final content = contactContentJson(
        phoneNumber: '  +15550100 ',
        firstName: '  Ada ',
        lastName: ' Lovelace ',
      );
      expect(content['@type'], 'inputMessageContact');
      final contact = content['contact'] as Map<String, dynamic>;
      expect(contact['phone_number'], '+15550100');
      expect(contact['first_name'], 'Ada');
      expect(contact['last_name'], 'Lovelace');
      expect(contact['user_id'], 0);
    });

    test('requires phone and first name', () {
      expect(
        () => contactContentJson(phoneNumber: '', firstName: 'Ada'),
        throwsStateError,
      );
      expect(
        () => contactContentJson(phoneNumber: '+1', firstName: '  '),
        throwsStateError,
      );
    });
  });
}
