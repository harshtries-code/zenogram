import 'package:flutter/foundation.dart';
import 'package:zenogram/features/profile/data/profile_repository.dart';
import 'package:zenogram/features/profile/data/telegram_profile_repository.dart';
import 'package:zenogram/features/profile/domain/profile_info.dart';

class ProfileController extends ChangeNotifier {
  ProfileController({required ProfileRepository repository})
    : _repository = repository;

  factory ProfileController.instance() {
    return _instance ??= ProfileController(
      repository: TelegramProfileRepository.instance(),
    );
  }

  static ProfileController? _instance;

  final ProfileRepository _repository;

  ProfileInfo? _profile;
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  ProfileInfo? get profile => _profile;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _profile = await _repository.load();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> saveName(String firstName, String lastName) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.saveName(firstName.trim(), lastName.trim());
      _profile = await _repository.load();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> saveBio(String bio) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.saveBio(bio.trim());
      _profile = await _repository.load();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> saveBirthdate(ProfileBirthdate? birthdate) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.saveBirthdate(birthdate);
      _profile = await _repository.load();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> saveUsername(String username) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.saveUsername(username.trim());
      _profile = await _repository.load();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> uploadPhoto(String path) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.uploadPhoto(path);
      _profile = await _repository.load();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> removePhoto() async {
    final photoId = _profile?.photoId;
    if (_busy || photoId == null) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.removePhoto(photoId);
      _profile = await _repository.load();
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
