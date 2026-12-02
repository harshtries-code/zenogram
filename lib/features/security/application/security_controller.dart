import 'package:flutter/foundation.dart';
import 'package:zenogram/features/security/data/security_repository.dart';
import 'package:zenogram/features/security/data/telegram_security_repository.dart';
import 'package:zenogram/features/security/domain/password_state_info.dart';

class SecurityController extends ChangeNotifier {
  SecurityController._({required SecurityRepository repository})
    : _repository = repository;

  factory SecurityController.instance() {
    return _instance ??= SecurityController._(
      repository: TelegramSecurityRepository.instance(),
    );
  }

  static SecurityController? _instance;

  final SecurityRepository _repository;

  PasswordStateInfo? _state;
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  PasswordStateInfo? get state => _state;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _state = await _repository.loadPasswordState();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> savePassword({
    required String oldPassword,
    required String newPassword,
    required String hint,
  }) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.setPassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
        hint: hint,
      );
      _state = await _repository.loadPasswordState();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> removePassword(String oldPassword) {
    return savePassword(oldPassword: oldPassword, newPassword: '', hint: '');
  }

  Future<bool> startRecoveryEmail({
    required String password,
    required String email,
  }) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.setRecoveryEmailAddress(
        password: password,
        email: email.trim(),
      );
      _state = await _repository.loadPasswordState();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> confirmRecoveryEmail(String code) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.checkRecoveryEmailCode(code.trim());
      _state = await _repository.loadPasswordState();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> resendRecoveryEmailCode() async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.resendRecoveryEmailCode();
      _state = await _repository.loadPasswordState();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> cancelRecoveryEmail() async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.cancelRecoveryEmailVerification();
      _state = await _repository.loadPasswordState();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }
}
