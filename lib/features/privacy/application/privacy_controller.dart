import 'package:flutter/foundation.dart';
import 'package:zenogram/features/privacy/data/privacy_repository.dart';
import 'package:zenogram/features/privacy/data/telegram_privacy_repository.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/features/privacy/domain/privacy_setting.dart';

class PrivacyController extends ChangeNotifier {
  PrivacyController._({required PrivacyRepository repository})
    : _repository = repository;

  factory PrivacyController.instance() {
    return _instance ??= PrivacyController._(
      repository: TelegramPrivacyRepository.instance(),
    );
  }

  static PrivacyController? _instance;

  final PrivacyRepository _repository;

  List<PrivacySettingState> _states = const [];
  List<BlockedUser> _blockedUsers = const [];
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  List<PrivacySettingState> get states => _states;
  List<BlockedUser> get blockedUsers => _blockedUsers;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _states = await _repository.loadAll();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> setVisibility({
    required PrivacySettingKey key,
    required PrivacyVisibility visibility,
  }) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.setVisibility(key: key, visibility: visibility);
      _states = await _repository.loadAll();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshBlockedUsers() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _blockedUsers = await _repository.loadBlockedUsers();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> unblockUser(int userId) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.unblockUser(userId);
      _blockedUsers = _blockedUsers
          .where((user) => user.userId != userId)
          .toList(growable: false);
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
