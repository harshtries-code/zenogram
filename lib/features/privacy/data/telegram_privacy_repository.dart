import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/privacy/data/privacy_repository.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/features/privacy/domain/privacy_setting.dart';

class TelegramPrivacyRepository implements PrivacyRepository {
  TelegramPrivacyRepository._({required TdlibBridge bridge}) : _bridge = bridge;

  static PrivacyRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedPrivacyRepository.instance();
    }
    return _instance ??= TelegramPrivacyRepository._(bridge: bridge);
  }

  static TelegramPrivacyRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<List<PrivacySettingState>> loadAll() async {
    final responses = await Future.wait([
      for (final key in PrivacySettingKey.values)
        _bridge.request({
          '@type': 'getUserPrivacySettingRules',
          'setting': key.toJson(),
        }),
    ]);
    final states = <PrivacySettingState>[];
    for (var index = 0; index < PrivacySettingKey.values.length; index++) {
      final response = responses[index];
      _throwIfError(response);
      states.add(
        PrivacySettingState(
          key: PrivacySettingKey.values[index],
          visibility: parseVisibility(response),
        ),
      );
    }
    return states;
  }

  @override
  Future<void> setVisibility({
    required PrivacySettingKey key,
    required PrivacyVisibility visibility,
  }) async {
    final response = await _bridge.request({
      '@type': 'setUserPrivacySettingRules',
      'setting': key.toJson(),
      'rules': {
        '@type': 'userPrivacySettingRules',
        'rules': visibility.toRulesJson(),
      },
    });
    _throwIfError(response);
  }

  @override
  Future<List<BlockedUser>> loadBlockedUsers() async {
    final ids = <int>[];
    var offset = 0;
    for (var page = 0; page < 10; page++) {
      final response = await _bridge.request({
        '@type': 'getBlockedMessageSenders',
        'offset': offset,
        'limit': 100,
      });
      _throwIfError(response);
      final total = response['total_count'] as int? ?? 0;
      final senders = response['senders'] as List<dynamic>? ?? const [];
      ids.addAll(parseBlockedUserIds(response));
      offset += senders.length;
      if (offset >= total || senders.isEmpty) {
        break;
      }
    }
    final users = <BlockedUser>[];
    for (final userId in ids) {
      final user = await _bridge.request({
        '@type': 'getUser',
        'user_id': userId,
      });
      if (user['@type'] == 'error') {
        continue;
      }
      users.add(
        BlockedUser(userId: userId, displayName: displayNameForUser(user)),
      );
    }
    return users;
  }

  @override
  Future<void> unblockUser(int userId) async {
    final response = await _bridge.request({
      '@type': 'setMessageSenderBlockList',
      'sender_id': {'@type': 'messageSenderUser', 'user_id': userId},
      'block_list': null,
    });
    _throwIfError(response);
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedPrivacyRepository implements PrivacyRepository {
  UnsupportedPrivacyRepository._();

  static UnsupportedPrivacyRepository? _instance;

  static UnsupportedPrivacyRepository instance() {
    return _instance ??= UnsupportedPrivacyRepository._();
  }

  @override
  Future<List<PrivacySettingState>> loadAll() async {
    throw UnsupportedError('Privacy settings are not available here.');
  }

  @override
  Future<void> setVisibility({
    required PrivacySettingKey key,
    required PrivacyVisibility visibility,
  }) async {
    throw UnsupportedError('Privacy settings are not available here.');
  }

  @override
  Future<List<BlockedUser>> loadBlockedUsers() async {
    throw UnsupportedError('Privacy settings are not available here.');
  }

  @override
  Future<void> unblockUser(int userId) async {
    throw UnsupportedError('Privacy settings are not available here.');
  }
}
