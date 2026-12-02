import 'package:zenogram/core/telegram/tdlib_bridge.dart';
import 'package:zenogram/core/telegram/telegram_service_locator.dart';
import 'package:zenogram/features/security/data/security_repository.dart';
import 'package:zenogram/features/security/domain/password_state_info.dart';

class TelegramSecurityRepository implements SecurityRepository {
  TelegramSecurityRepository._({required TdlibBridge bridge})
    : _bridge = bridge;

  static SecurityRepository instance() {
    final bridge = TelegramServiceLocator.instance.tdlibBridge;
    if (bridge == null) {
      return UnsupportedSecurityRepository.instance();
    }
    return _instance ??= TelegramSecurityRepository._(bridge: bridge);
  }

  static TelegramSecurityRepository? _instance;

  final TdlibBridge _bridge;

  @override
  Future<PasswordStateInfo> loadPasswordState() async {
    final response = await _bridge.request({'@type': 'getPasswordState'});
    _throwIfError(response);
    final state = parsePasswordState(response);
    if (state == null) {
      throw StateError('Could not read two-step verification state.');
    }
    return state;
  }

  @override
  Future<void> setPassword({
    required String oldPassword,
    required String newPassword,
    required String hint,
  }) async {
    final response = await _bridge.request({
      '@type': 'setPassword',
      'old_password': oldPassword,
      'new_password': newPassword,
      'new_hint': hint,
      'set_recovery_email_address': false,
      'new_recovery_email_address': '',
    });
    _throwIfError(response);
  }

  @override
  Future<void> setRecoveryEmailAddress({
    required String password,
    required String email,
  }) async {
    final response = await _bridge.request({
      '@type': 'setRecoveryEmailAddress',
      'password': password,
      'new_recovery_email_address': email,
    });
    _throwIfError(response);
  }

  @override
  Future<void> checkRecoveryEmailCode(String code) async {
    final response = await _bridge.request({
      '@type': 'checkRecoveryEmailAddressCode',
      'code': code,
    });
    _throwIfError(response);
  }

  @override
  Future<void> resendRecoveryEmailCode() async {
    final response = await _bridge.request({
      '@type': 'resendRecoveryEmailAddressCode',
    });
    _throwIfError(response);
  }

  @override
  Future<void> cancelRecoveryEmailVerification() async {
    final response = await _bridge.request({
      '@type': 'cancelRecoveryEmailAddressVerification',
    });
    _throwIfError(response);
  }

  void _throwIfError(Map<String, dynamic> response) {
    if (response['@type'] == 'error') {
      throw StateError(response['message'] as String? ?? 'TDLib error');
    }
  }
}

class UnsupportedSecurityRepository implements SecurityRepository {
  UnsupportedSecurityRepository._();

  static UnsupportedSecurityRepository? _instance;

  static UnsupportedSecurityRepository instance() {
    return _instance ??= UnsupportedSecurityRepository._();
  }

  @override
  Future<PasswordStateInfo> loadPasswordState() async {
    throw UnsupportedError('Security settings are not available here.');
  }

  @override
  Future<void> setPassword({
    required String oldPassword,
    required String newPassword,
    required String hint,
  }) async {
    throw UnsupportedError('Security settings are not available here.');
  }

  @override
  Future<void> setRecoveryEmailAddress({
    required String password,
    required String email,
  }) async {
    throw UnsupportedError('Security settings are not available here.');
  }

  @override
  Future<void> checkRecoveryEmailCode(String code) async {
    throw UnsupportedError('Security settings are not available here.');
  }

  @override
  Future<void> resendRecoveryEmailCode() async {
    throw UnsupportedError('Security settings are not available here.');
  }

  @override
  Future<void> cancelRecoveryEmailVerification() async {
    throw UnsupportedError('Security settings are not available here.');
  }
}
