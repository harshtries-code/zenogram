import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenogram/core/settings/app_settings.dart';

class AppSettingsStore {
  AppSettingsStore._();

  static final AppSettingsStore instance = AppSettingsStore._();

  static const _themeModeKey = 'app.theme_mode';
  static const _themePresetKey = 'app.theme_preset';
  static const _transferModeKey = 'app.transfer_mode';
  static const _effectsLevelKey = 'app.effects_level';
  static const _chatNotificationsKey = 'notifications.chat.enabled';
  static const _storageNotificationsKey = 'notifications.storage.enabled';
  static const _transferProgressNotificationsKey =
      'notifications.transfer_progress.enabled';
  static const _batteryOptimizationHelperKey =
      'performance.battery_optimization_helper.enabled';
  static const _showSecondsKey = 'appearance.timestamps.show_seconds';
  static const _wallpaperKey = 'appearance.chat.wallpaper_path';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final defaults = AppSettings.defaults();

    return AppSettings(
      themeMode: _themeModeFromName(
        prefs.getString(_themeModeKey),
        defaults.themeMode,
      ),
      themePreset: _enumFromName(
        prefs.getString(_themePresetKey),
        ZenogramThemePreset.values,
        defaults.themePreset,
      ),
      transferMode: _enumFromName(
        prefs.getString(_transferModeKey),
        TransferMode.values,
        defaults.transferMode,
      ),
      effectsLevel: _enumFromName(
        prefs.getString(_effectsLevelKey),
        EffectsLevel.values,
        defaults.effectsLevel,
      ),
      chatNotificationsEnabled:
          prefs.getBool(_chatNotificationsKey) ??
          defaults.chatNotificationsEnabled,
      storageNotificationsEnabled:
          prefs.getBool(_storageNotificationsKey) ??
          defaults.storageNotificationsEnabled,
      transferProgressNotificationsEnabled:
          prefs.getBool(_transferProgressNotificationsKey) ??
          defaults.transferProgressNotificationsEnabled,
      batteryOptimizationHelperEnabled:
          prefs.getBool(_batteryOptimizationHelperKey) ??
          defaults.batteryOptimizationHelperEnabled,
      showSecondsInTimestamps:
          prefs.getBool(_showSecondsKey) ?? defaults.showSecondsInTimestamps,
      chatWallpaperPath:
          prefs.getString(_wallpaperKey) ?? defaults.chatWallpaperPath,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_themeModeKey, settings.themeMode.name);
    await prefs.setString(_themePresetKey, settings.themePreset.name);
    await prefs.setString(_transferModeKey, settings.transferMode.name);
    await prefs.setString(_effectsLevelKey, settings.effectsLevel.name);
    await prefs.setBool(
      _chatNotificationsKey,
      settings.chatNotificationsEnabled,
    );
    await prefs.setBool(
      _storageNotificationsKey,
      settings.storageNotificationsEnabled,
    );
    await prefs.setBool(
      _transferProgressNotificationsKey,
      settings.transferProgressNotificationsEnabled,
    );
    await prefs.setBool(
      _batteryOptimizationHelperKey,
      settings.batteryOptimizationHelperEnabled,
    );
    await prefs.setBool(_showSecondsKey, settings.showSecondsInTimestamps);
    final wallpaper = settings.chatWallpaperPath;
    if (wallpaper == null) {
      await prefs.remove(_wallpaperKey);
    } else {
      await prefs.setString(_wallpaperKey, wallpaper);
    }
  }

  T _enumFromName<T extends Enum>(
    String? rawValue,
    List<T> values,
    T fallback,
  ) {
    if (rawValue == null) {
      return fallback;
    }

    for (final value in values) {
      if (value.name == rawValue) {
        return value;
      }
    }

    return fallback;
  }

  ThemeMode _themeModeFromName(String? rawValue, ThemeMode fallback) {
    for (final mode in ThemeMode.values) {
      if (mode.name == rawValue) {
        return mode;
      }
    }

    return fallback;
  }
}
