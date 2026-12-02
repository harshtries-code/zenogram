import 'package:flutter/material.dart';

enum ZenogramThemePreset {
  telegramSky(label: 'Telegram Sky'),
  ivoryNoir(label: 'Ivory Noir'),
  washiVermilion(label: 'Washi Vermilion');

  const ZenogramThemePreset({required this.label});

  final String label;
}

enum TransferMode {
  balanced(label: 'Balanced'),
  turbo(label: 'Turbo');

  const TransferMode({required this.label});

  final String label;
}

enum EffectsLevel {
  auto(label: 'Auto'),
  reduced(label: 'Reduced'),
  full(label: 'Full');

  const EffectsLevel({required this.label});

  final String label;
}

@immutable
class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.themePreset,
    required this.transferMode,
    required this.effectsLevel,
    required this.chatNotificationsEnabled,
    required this.storageNotificationsEnabled,
    required this.transferProgressNotificationsEnabled,
    required this.batteryOptimizationHelperEnabled,
    required this.showSecondsInTimestamps,
    this.chatWallpaperPath,
  });

  factory AppSettings.defaults() {
    return const AppSettings(
      themeMode: ThemeMode.system,
      themePreset: ZenogramThemePreset.telegramSky,
      transferMode: TransferMode.balanced,
      effectsLevel: EffectsLevel.auto,
      chatNotificationsEnabled: true,
      storageNotificationsEnabled: true,
      transferProgressNotificationsEnabled: true,
      batteryOptimizationHelperEnabled: true,
      showSecondsInTimestamps: false,
    );
  }

  final ThemeMode themeMode;
  final ZenogramThemePreset themePreset;
  final TransferMode transferMode;
  final EffectsLevel effectsLevel;
  final bool chatNotificationsEnabled;
  final bool storageNotificationsEnabled;
  final bool transferProgressNotificationsEnabled;
  final bool batteryOptimizationHelperEnabled;
  final bool showSecondsInTimestamps;

  /// Local image shown behind chat threads; null for the plain theme.
  final String? chatWallpaperPath;

  AppSettings copyWith({
    ThemeMode? themeMode,
    ZenogramThemePreset? themePreset,
    TransferMode? transferMode,
    EffectsLevel? effectsLevel,
    bool? chatNotificationsEnabled,
    bool? storageNotificationsEnabled,
    bool? transferProgressNotificationsEnabled,
    bool? batteryOptimizationHelperEnabled,
    bool? showSecondsInTimestamps,
    String? chatWallpaperPath,
    bool clearWallpaper = false,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      themePreset: themePreset ?? this.themePreset,
      transferMode: transferMode ?? this.transferMode,
      effectsLevel: effectsLevel ?? this.effectsLevel,
      chatNotificationsEnabled:
          chatNotificationsEnabled ?? this.chatNotificationsEnabled,
      storageNotificationsEnabled:
          storageNotificationsEnabled ?? this.storageNotificationsEnabled,
      transferProgressNotificationsEnabled:
          transferProgressNotificationsEnabled ??
          this.transferProgressNotificationsEnabled,
      batteryOptimizationHelperEnabled:
          batteryOptimizationHelperEnabled ??
          this.batteryOptimizationHelperEnabled,
      showSecondsInTimestamps:
          showSecondsInTimestamps ?? this.showSecondsInTimestamps,
      chatWallpaperPath: clearWallpaper
          ? null
          : chatWallpaperPath ?? this.chatWallpaperPath,
    );
  }
}
