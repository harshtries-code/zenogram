import 'package:zenogram/features/security/domain/password_state_info.dart';

abstract class SecurityRepository {
  Future<PasswordStateInfo> loadPasswordState();
  Future<void> setPassword({
    required String oldPassword,
    required String newPassword,
    required String hint,
  });
  Future<void> setRecoveryEmailAddress({
    required String password,
    required String email,
  });
  Future<void> checkRecoveryEmailCode(String code);
  Future<void> resendRecoveryEmailCode();
  Future<void> cancelRecoveryEmailVerification();
}
