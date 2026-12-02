import 'package:flutter/material.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/settings/app_settings_store.dart';

class AppSettingsController extends ChangeNotifier {
  AppSettingsController._();

  static final AppSettingsController instance = AppSettingsController._();

  final AppSettingsStore _store = AppSettingsStore.instance;

  AppSettings _settings = AppSettings.defaults();
  bool _initialized = false;

  AppSettings get settings => _settings;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _settings = await _store.load();
    _initialized = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _save(_settings.copyWith(themeMode: mode));

  Future<void> toggleThemeMode() {
    final nextMode = switch (_settings.themeMode) {
      ThemeMode.system || ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
    };

    return setThemeMode(nextMode);
  }

  Future<void> setThemePreset(ZenogramThemePreset preset) =>
      _save(_settings.copyWith(themePreset: preset));

  Future<void> cycleThemePreset() {
    final values = ZenogramThemePreset.values;
    final nextIndex = (_settings.themePreset.index + 1) % values.length;
    return setThemePreset(values[nextIndex]);
  }

  Future<void> setTransferMode(TransferMode mode) =>
      _save(_settings.copyWith(transferMode: mode));

  Future<void> setEffectsLevel(EffectsLevel level) =>
      _save(_settings.copyWith(effectsLevel: level));

  Future<void> setChatNotificationsEnabled(bool enabled) =>
      _save(_settings.copyWith(chatNotificationsEnabled: enabled));

  Future<void> setStorageNotificationsEnabled(bool enabled) =>
      _save(_settings.copyWith(storageNotificationsEnabled: enabled));

  Future<void> setTransferProgressNotificationsEnabled(bool enabled) =>
      _save(_settings.copyWith(transferProgressNotificationsEnabled: enabled));

  Future<void> setBatteryOptimizationHelperEnabled(bool enabled) =>
      _save(_settings.copyWith(batteryOptimizationHelperEnabled: enabled));

  Future<void> setShowSecondsInTimestamps(bool enabled) =>
      _save(_settings.copyWith(showSecondsInTimestamps: enabled));

  Future<void> setChatWallpaper(String path) =>
      _save(_settings.copyWith(chatWallpaperPath: path));

  Future<void> clearChatWallpaper() =>
      _save(_settings.copyWith(clearWallpaper: true));

  Future<void> _save(AppSettings nextSettings) async {
    if (nextSettings == _settings) {
      return;
    }

    _settings = nextSettings;
    notifyListeners();
    await _store.save(_settings);
  }
}
