import 'dart:async';

import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/profile/data/profile_repository.dart';
import 'package:zenogram/features/profile/domain/profile_info.dart';

class TelegramProfileRepository implements ProfileRepository {
  TelegramProfileRepository._({required TdlibBridge bridge}) : _bridge = bridge;

  static ProfileRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedProfileRepository.instance();
    }
    return _instance ??= TelegramProfileRepository._(bridge: bridge);
  }

  static TelegramProfileRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<ProfileInfo?> load() async {
    final user = await _bridge.request({'@type': 'getMe'});
    _throwIfError(user);
    final userId = user['id'] as int?;
    if (userId == null) {
      return null;
    }
    final fullInfo = await _bridge.request({
      '@type': 'getUserFullInfo',
      'user_id': userId,
    });
    _throwIfError(fullInfo);
    final photos = await _bridge.request({
      '@type': 'getUserProfilePhotos',
      'user_id': userId,
      'offset': 0,
      'limit': 1,
    });
    _throwIfError(photos);
    ProfileInfo? profile = parseProfile(
      user: user,
      fullInfo: fullInfo,
      photos: photos,
    );
    final fileId = profile?.photoFileId;
    if (profile != null && profile.photoPath == null && fileId != null) {
      final path = await _downloadPhoto(fileId);
      if (path != null) {
        profile = ProfileInfo(
          userId: profile.userId,
          firstName: profile.firstName,
          lastName: profile.lastName,
          username: profile.username,
          bio: profile.bio,
          photoFileId: profile.photoFileId,
          photoPath: path,
          photoId: profile.photoId,
        );
      }
    }
    return profile;
  }

  @override
  Future<void> saveName(String firstName, String lastName) async {
    final response = await _bridge.request({
      '@type': 'setName',
      'first_name': firstName,
      'last_name': lastName,
    });
    _throwIfError(response);
  }

  @override
  Future<void> saveBio(String bio) async {
    final response = await _bridge.request({'@type': 'setBio', 'bio': bio});
    _throwIfError(response);
  }

  @override
  Future<void> saveUsername(String username) async {
    final response = await _bridge.request({
      '@type': 'setUsername',
      'username': username,
    });
    _throwIfError(response);
  }

  @override
  Future<void> saveBirthdate(ProfileBirthdate? birthdate) async {
    final response = await _bridge.request({
      '@type': 'setBirthdate',
      'birthdate': birthdate == null
          ? null
          : {
              '@type': 'birthdate',
              'day': birthdate.day,
              'month': birthdate.month,
              'year': birthdate.year,
            },
    });
    _throwIfError(response);
  }

  @override
  Future<void> uploadPhoto(String path) async {
    final response = await _bridge.request({
      '@type': 'setProfilePhoto',
      'photo': {
        '@type': 'inputChatPhotoStatic',
        'photo': {'@type': 'inputFileLocal', 'path': path},
      },
      'is_public': false,
    });
    _throwIfError(response);
  }

  @override
  Future<void> removePhoto(int photoId) async {
    final response = await _bridge.request({
      '@type': 'deleteProfilePhoto',
      'profile_photo_id': photoId,
    });
    _throwIfError(response);
  }

  Future<String?> _downloadPhoto(int fileId) async {
    _bridge.send({
      '@type': 'downloadFile',
      'file_id': fileId,
      'priority': 16,
      'synchronous': false,
    });
    final completer = Completer<String?>();
    late final StreamSubscription<Map<String, dynamic>> subscription;
    subscription = _bridge.updates.listen((update) {
      if (update['@type'] != 'updateFile') {
        return;
      }
      final file = update['file'] as Map<String, dynamic>?;
      if (file == null || file['id'] != fileId) {
        return;
      }
      final local = file['local'] as Map<String, dynamic>?;
      if (local?['is_downloading_completed'] != true) {
        return;
      }
      final path = local?['path'] as String?;
      if (path == null || path.isEmpty) {
        return;
      }
      if (!completer.isCompleted) {
        completer.complete(path);
      }
      subscription.cancel();
    });
    try {
      return await completer.future.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      return null;
    } finally {
      await subscription.cancel();
    }
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedProfileRepository implements ProfileRepository {
  UnsupportedProfileRepository._();

  static UnsupportedProfileRepository? _instance;

  static UnsupportedProfileRepository instance() {
    return _instance ??= UnsupportedProfileRepository._();
  }

  @override
  Future<ProfileInfo?> load() async {
    throw UnsupportedError('Profile is not available here.');
  }

  @override
  Future<void> saveName(String firstName, String lastName) async {
    throw UnsupportedError('Profile editing is not available here.');
  }

  @override
  Future<void> saveBio(String bio) async {
    throw UnsupportedError('Profile editing is not available here.');
  }

  @override
  Future<void> saveUsername(String username) async {
    throw UnsupportedError('Profile editing is not available here.');
  }

  @override
  Future<void> saveBirthdate(ProfileBirthdate? birthdate) async {
    throw UnsupportedError('Profile editing is not available here.');
  }

  @override
  Future<void> uploadPhoto(String path) async {
    throw UnsupportedError('Profile editing is not available here.');
  }

  @override
  Future<void> removePhoto(int photoId) async {
    throw UnsupportedError('Profile editing is not available here.');
  }
}
