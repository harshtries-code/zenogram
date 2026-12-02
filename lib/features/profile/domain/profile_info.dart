import 'package:flutter/foundation.dart';

/// The active account's public profile.
@immutable
class ProfileInfo {
  const ProfileInfo({
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.bio,
    this.photoFileId,
    this.photoPath,
    this.photoId,
    this.birthdate,
  });

  final int userId;
  final String firstName;
  final String lastName;
  final String username;
  final String bio;
  final int? photoFileId;
  final String? photoPath;
  final int? photoId;
  final ProfileBirthdate? birthdate;

  String get displayName {
    final full = '$firstName $lastName'.trim();
    return full.isEmpty ? 'Telegram User' : full;
  }

  /// Public `t.me` link, or null without a username.
  String? get shareLink => username.isEmpty ? null : 'https://t.me/$username';

  String get initials {
    final parts = '$firstName $lastName'
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return parts.isEmpty ? '?' : parts;
  }
}

/// A user's birthdate. A zero [year] means the year is hidden.
@immutable
class ProfileBirthdate {
  const ProfileBirthdate({
    required this.day,
    required this.month,
    required this.year,
  });

  final int day;
  final int month;
  final int year;

  /// `12 May` or `12 May 1990` when the year is known.
  String get label {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthLabel = month >= 1 && month <= 12 ? months[month] : '?';
    if (year <= 0) {
      return '$day $monthLabel';
    }
    return '$day $monthLabel $year';
  }
}

/// Parses a `birthdate` object from `getUserFullInfo`.
ProfileBirthdate? parseBirthdate(Map<String, dynamic>? raw) {
  if (raw == null) {
    return null;
  }
  final day = raw['day'] as int?;
  final month = raw['month'] as int?;
  if (day == null || month == null || day < 1 || month < 1 || month > 12) {
    return null;
  }
  return ProfileBirthdate(
    day: day,
    month: month,
    year: raw['year'] as int? ?? 0,
  );
}

/// Combines `getMe`, `getUserFullInfo`, and `getUserProfilePhotos`
/// responses into one profile snapshot.
ProfileInfo? parseProfile({
  required Map<String, dynamic>? user,
  required Map<String, dynamic>? fullInfo,
  required Map<String, dynamic>? photos,
}) {
  final userId = user?['id'] as int?;
  if (user == null || userId == null) {
    return null;
  }
  final usernames = user['usernames'] as Map<String, dynamic>?;
  final active = usernames?['active_usernames'] as List<dynamic>?;
  final username =
      (active != null && active.isNotEmpty
          ? active.first as String?
          : user['username'] as String?) ??
      '';

  int? photoFileId;
  String? photoPath;
  int? photoId;
  final photoList = photos?['photos'] as List<dynamic>?;
  final firstPhoto = photoList == null || photoList.isEmpty
      ? null
      : photoList.first as Map<String, dynamic>?;
  if (firstPhoto != null) {
    photoId = firstPhoto['id'] as int?;
    final sizes = firstPhoto['sizes'] as List<dynamic>?;
    final biggest = sizes == null || sizes.isEmpty
        ? null
        : sizes.last as Map<String, dynamic>?;
    final file = biggest?['photo'] as Map<String, dynamic>?;
    final local = file?['local'] as Map<String, dynamic>?;
    photoFileId = file?['id'] as int?;
    if (local?['is_downloading_completed'] == true) {
      final path = local?['path'] as String?;
      if (path != null && path.isNotEmpty) {
        photoPath = path;
      }
    }
  }

  return ProfileInfo(
    userId: userId,
    firstName: (user['first_name'] as String?)?.trim() ?? '',
    lastName: (user['last_name'] as String?)?.trim() ?? '',
    username: username.trim(),
    bio: (fullInfo?['bio'] as String?) ?? '',
    photoFileId: photoFileId,
    photoPath: photoPath,
    photoId: photoId,
    birthdate: parseBirthdate(fullInfo?['birthdate'] as Map<String, dynamic>?),
  );
}
