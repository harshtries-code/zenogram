import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/features/privacy/domain/privacy_setting.dart';

abstract class PrivacyRepository {
  Future<List<PrivacySettingState>> loadAll();
  Future<void> setVisibility({
    required PrivacySettingKey key,
    required PrivacyVisibility visibility,
  });
  Future<List<BlockedUser>> loadBlockedUsers();
  Future<void> unblockUser(int userId);
}
