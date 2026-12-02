import 'package:zenogram/features/profile/domain/profile_info.dart';

/// Reads and updates the active account's profile.
abstract class ProfileRepository {
  Future<ProfileInfo?> load();

  Future<void> saveName(String firstName, String lastName);

  Future<void> saveBio(String bio);

  Future<void> saveUsername(String username);

  /// Sets the birthdate; a null [birthdate] removes it.
  Future<void> saveBirthdate(ProfileBirthdate? birthdate);

  Future<void> uploadPhoto(String path);

  Future<void> removePhoto(int photoId);
}
