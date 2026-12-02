import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/settings/app_settings.dart';

void main() {
  group('AppSettings chat wallpaper', () {
    test('defaults to no wallpaper', () {
      expect(AppSettings.defaults().chatWallpaperPath, isNull);
    });

    test('copyWith sets, preserves, and clears', () {
      const base = AppSettings(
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

      final set = base.copyWith(chatWallpaperPath: '/tmp/wall.jpg');
      expect(set.chatWallpaperPath, '/tmp/wall.jpg');

      final preserved = set.copyWith(showSecondsInTimestamps: true);
      expect(preserved.chatWallpaperPath, '/tmp/wall.jpg');

      final cleared = set.copyWith(clearWallpaper: true);
      expect(cleared.chatWallpaperPath, isNull);
    });
  });
}
