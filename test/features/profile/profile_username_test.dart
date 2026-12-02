import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/features/profile/application/profile_controller.dart';
import 'package:zenogram/features/profile/data/profile_repository.dart';
import 'package:zenogram/features/profile/domain/profile_info.dart';

void main() {
  group('ProfileController.saveUsername', () {
    test('saves and reloads the profile', () async {
      final repository = _FakeProfileRepository();
      final controller = ProfileController(repository: repository);

      final saved = await controller.saveUsername('  newname  ');

      expect(saved, isTrue);
      expect(repository.usernames, ['newname']);
      expect(controller.profile?.username, 'newname');
      expect(controller.lastError, isNull);

      controller.dispose();
    });

    test('reports failures', () async {
      final repository = _FakeProfileRepository()..failNext = true;
      final controller = ProfileController(repository: repository);

      final saved = await controller.saveUsername('taken');

      expect(saved, isFalse);
      expect(controller.lastError, contains('taken'));

      controller.dispose();
    });
  });
}

class _FakeProfileRepository implements ProfileRepository {
  var username = 'oldname';
  final usernames = <String>[];
  bool failNext = false;

  @override
  Future<ProfileInfo?> load() async {
    return ProfileInfo(
      userId: 1,
      firstName: 'Ada',
      lastName: '',
      username: username,
      bio: '',
      photoFileId: null,
      photoPath: null,
      photoId: null,
    );
  }

  @override
  Future<void> saveName(String firstName, String lastName) async {}

  @override
  Future<void> saveBio(String bio) async {}

  @override
  Future<void> saveBirthdate(ProfileBirthdate? birthdate) async {}

  @override
  Future<void> saveUsername(String username) async {
    if (failNext) {
      failNext = false;
      throw StateError('username taken');
    }
    this.username = username;
    usernames.add(username);
  }

  @override
  Future<void> uploadPhoto(String path) async {}

  @override
  Future<void> removePhoto(int photoId) async {}
}
