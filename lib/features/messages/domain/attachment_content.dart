/// Attachment kinds the composer can send from a local file.
enum AttachmentSendKind { image, video, document, music, poll, contact }

/// Builds `inputMessageContent` JSON for file attachments.
///
/// Polls and contacts travel through their own send methods and are
/// rejected here.
Map<String, dynamic> attachmentContentJson({
  required String filePath,
  required AttachmentSendKind kind,
  String? caption,
}) {
  final formattedCaption = caption == null || caption.isEmpty
      ? null
      : {'@type': 'formattedText', 'text': caption};

  switch (kind) {
    case AttachmentSendKind.image:
      return {
        '@type': 'inputMessagePhoto',
        'photo': {'@type': 'inputFileLocal', 'path': filePath},
        'thumbnail': null,
        'added_sticker_file_ids': const [],
        'width': 0,
        'height': 0,
        'caption': formattedCaption,
        'show_caption_above_media': false,
        'self_destruct_type': null,
        'has_spoiler': false,
      };
    case AttachmentSendKind.video:
      return {
        '@type': 'inputMessageVideo',
        'video': {'@type': 'inputFileLocal', 'path': filePath},
        'thumbnail': null,
        'added_sticker_file_ids': const [],
        'duration': 0,
        'width': 0,
        'height': 0,
        'supports_streaming': true,
        'caption': formattedCaption,
        'show_caption_above_media': false,
        'self_destruct_type': null,
        'has_spoiler': false,
      };
    case AttachmentSendKind.document:
      return {
        '@type': 'inputMessageDocument',
        'document': {'@type': 'inputFileLocal', 'path': filePath},
        'thumbnail': null,
        'disable_content_type_detection': false,
        'caption': formattedCaption,
      };
    case AttachmentSendKind.music:
      return {
        '@type': 'inputMessageAudio',
        'audio': {'@type': 'inputFileLocal', 'path': filePath},
        'album_cover_thumbnail': null,
        'duration': 0,
        'title': '',
        'performer': '',
        'caption': formattedCaption,
      };
    case AttachmentSendKind.poll:
      throw StateError('Polls are sent through sendPollMessage.');
    case AttachmentSendKind.contact:
      throw StateError('Contacts are sent through sendContactMessage.');
  }
}

/// Builds `inputMessageContact` JSON for a manually entered contact.
Map<String, dynamic> contactContentJson({
  required String phoneNumber,
  required String firstName,
  String lastName = '',
}) {
  final phone = phoneNumber.trim();
  final first = firstName.trim();
  if (phone.isEmpty) {
    throw StateError('Enter a phone number.');
  }
  if (first.isEmpty) {
    throw StateError('Enter a first name.');
  }
  return {
    '@type': 'inputMessageContact',
    'contact': {
      '@type': 'contact',
      'phone_number': phone,
      'first_name': first,
      'last_name': lastName.trim(),
      'vcard': '',
      'user_id': 0,
    },
  };
}
