import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/navigation/telegram_link.dart';

void main() {
  group('parseTelegramLink', () {
    test('parses public username links', () {
      final simple = parseTelegramLink('https://t.me/durov');
      expect(simple, isNotNull);
      expect(simple!.isPublic, isTrue);
      expect(simple.username, 'durov');
      expect(simple.messageId, isNull);

      final bare = parseTelegramLink('t.me/durov');
      expect(bare?.username, 'durov');

      final www = parseTelegramLink('https://www.t.me/durov/');
      expect(www?.username, 'durov');
    });

    test('parses public links with a message id', () {
      final link = parseTelegramLink('https://t.me/durov/42');
      expect(link?.username, 'durov');
      expect(link?.messageId, 42);

      final single = parseTelegramLink('https://t.me/durov/42/single');
      expect(single?.messageId, 42);
    });

    test('parses private channel links to full chat ids', () {
      final link = parseTelegramLink('https://t.me/c/1234567890/7');

      expect(link, isNotNull);
      expect(link!.isPublic, isFalse);
      expect(link.chatId, -1001234567890);
      expect(link.messageId, 7);
    });

    test('parses tg resolve links', () {
      final link = parseTelegramLink('tg://resolve?domain=durov&post=9');

      expect(link?.username, 'durov');
      expect(link?.messageId, 9);
    });

    test('parses story links', () {
      final link = parseTelegramLink('https://t.me/durov/s/42');
      expect(link?.isStory, isTrue);
      expect(link?.isPublic, isFalse);
      expect(link?.username, 'durov');
      expect(link?.storyId, 42);

      expect(parseTelegramLink('t.me/durov/s/abc'), isNull);
      expect(parseTelegramLink('t.me/durov/s/'), isNull);
      expect(parseTelegramLink('t.me/durov/s/42/extra'), isNull);
    });

    test('parses invite links', () {
      final plus = parseTelegramLink('https://t.me/+AbCdEfGh');
      expect(plus?.isInvite, isTrue);
      expect(plus?.inviteLink, 'https://t.me/+AbCdEfGh');

      final joinchat = parseTelegramLink('t.me/joinchat/AAAA');
      expect(joinchat?.isInvite, isTrue);
      expect(joinchat?.inviteLink, 'https://t.me/joinchat/AAAA');

      final tg = parseTelegramLink('tg://join?invite=BBBB');
      expect(tg?.isInvite, isTrue);
      expect(tg?.inviteLink, 'https://t.me/joinchat/BBBB');

      expect(parseTelegramLink('tg://join'), isNull);
      expect(parseTelegramLink('https://t.me/joinchat'), isNull);
    });

    test('rejects stories and foreign links', () {
      expect(parseTelegramLink('https://t.me/s/durov'), isNull);
      expect(parseTelegramLink('https://example.com/durov'), isNull);
      expect(parseTelegramLink('https://t.me/'), isNull);
      expect(parseTelegramLink('not a link at all!!'), isNull);
      expect(parseTelegramLink(''), isNull);
    });
  });
}
