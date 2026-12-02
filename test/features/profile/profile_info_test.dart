import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/profile/domain/profile_info.dart';

void main() {
  group('parseProfile', () {
    test('combines user, full info, and photos', () {
      final profile = parseProfile(
        user: {
          'id': 42,
          'first_name': 'Ada',
          'last_name': 'Lovelace',
          'usernames': {
            'active_usernames': ['ada'],
          },
        },
        fullInfo: {'bio': 'First programmer.'},
        photos: {
          'photos': [
            {
              'id': 7,
              'sizes': [
                {
                  'photo': {
                    'id': 9,
                    'local': {
                      'is_downloading_completed': true,
                      'path': '/tmp/photo.jpg',
                    },
                  },
                },
              ],
            },
          ],
        },
      );

      expect(profile, isNotNull);
      expect(profile!.userId, 42);
      expect(profile.displayName, 'Ada Lovelace');
      expect(profile.initials, 'AL');
      expect(profile.username, 'ada');
      expect(profile.bio, 'First programmer.');
      expect(profile.photoFileId, 9);
      expect(profile.photoPath, '/tmp/photo.jpg');
      expect(profile.photoId, 7);
    });

    test('falls back to legacy username and empty photo', () {
      final profile = parseProfile(
        user: {'id': 1, 'first_name': 'Bo', 'username': 'bo_old'},
        fullInfo: {},
        photos: {'photos': []},
      );

      expect(profile, isNotNull);
      expect(profile!.username, 'bo_old');
      expect(profile.photoPath, isNull);
      expect(profile.bio, '');
    });

    test('returns null without a user', () {
      expect(parseProfile(user: null, fullInfo: {}, photos: {}), isNull);
      expect(
        parseProfile(user: {'first_name': 'x'}, fullInfo: {}, photos: {}),
        isNull,
      );
    });

    test('initials fall back gracefully', () {
      final profile = parseProfile(user: {'id': 1}, fullInfo: {}, photos: {});

      expect(profile!.displayName, 'Telegram User');
      expect(profile.initials, '?');
    });

    test('parseBirthdate reads dates and labels', () {
      expect(parseBirthdate(null), isNull);
      expect(parseBirthdate({}), isNull);
      expect(parseBirthdate({'day': 5, 'month': 13}), isNull);

      final dated = parseBirthdate({'day': 12, 'month': 5, 'year': 1990})!;
      expect(dated.label, '12 May 1990');

      final yearless = parseBirthdate({'day': 1, 'month': 1, 'year': 0})!;
      expect(yearless.label, '1 Jan');
    });

    test('parseProfile carries the birthdate', () {
      final profile = parseProfile(
        user: {'id': 1},
        fullInfo: {
          'birthdate': {'day': 12, 'month': 5, 'year': 1990},
        },
        photos: {},
      )!;
      expect(profile.birthdate?.label, '12 May 1990');
    });

    test('shareLink builds t.me URLs', () {
      final withName = parseProfile(
        user: {
          'id': 1,
          'usernames': {
            'active_usernames': ['durov'],
          },
        },
        fullInfo: {},
        photos: {},
      )!;
      expect(withName.shareLink, 'https://t.me/durov');

      final withoutName = parseProfile(
        user: {'id': 1},
        fullInfo: {},
        photos: {},
      )!;
      expect(withoutName.shareLink, isNull);
    });
  });
}
