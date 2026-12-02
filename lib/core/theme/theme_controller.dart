import 'package:flutter/material.dart';
import 'package:zenogram/core/performance/device_capability.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';

class ZenogramThemeController extends ChangeNotifier {
  ZenogramThemeController._() {
    _settingsController.addListener(notifyListeners);
  }

  static final ZenogramThemeController instance = ZenogramThemeController._();

  final AppSettingsController _settingsController =
      AppSettingsController.instance;

  ThemeMode get themeMode => _settingsController.settings.themeMode;
  ZenogramThemePreset get preset => _settingsController.settings.themePreset;
  EffectsLevel get effectsLevel => _settingsController.settings.effectsLevel;

  DeviceCapabilityProfile capabilityProfile(BuildContext context) {
    return DeviceCapabilityProfile.fromContext(
      context,
      effectsLevel: _settingsController.settings.effectsLevel,
    );
  }

  void setThemeMode(ThemeMode mode) {
    _settingsController.setThemeMode(mode);
  }

  void toggleThemeMode() {
    _settingsController.toggleThemeMode();
  }

  void setPreset(ZenogramThemePreset preset) {
    _settingsController.setThemePreset(preset);
  }

  void cyclePreset() {
    _settingsController.cycleThemePreset();
  }
}
